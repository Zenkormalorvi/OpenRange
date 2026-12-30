-- src/scope_fx.lua: GPU-accelerated terrain splatting, pre-baked polar
-- height/shadow cache, and single-pass riflescope optics + refractive mirage.
-- Designed for 60 FPS on RG35XX Pro (Allwinner H700 / Mali-G31 MP2, 640x480)
-- with clean automatic fallback for headless tests and GLES2 drivers.
local G = love.graphics
local sin, cos, floor, max, min = math.sin, math.cos, math.floor, math.max, math.min

local FX = {}

---------------------------------------------------------------------------
-- 1. Pre-baked Polar Terrain Height & Cast Sun-Shadow Cache
---------------------------------------------------------------------------
-- Baking height + directional ridge shadow once per world eliminates ~1,650
-- per-frame Lua world:ground() evaluations during gameplay (~10x faster on
-- ARM Cortex-A53) and adds true cast hillside shadows for free.

local AZ_HALF = 0.36       -- +-0.36 rad (+-20.6 deg) covers all playable lanes
local AZ_COLS = 160        -- 0.0045 rad spacing (finer than terrain wavelengths)
local AZ_INV = AZ_COLS / (2 * AZ_HALF)

local terrain_caches = setmetatable({}, { __mode = "k" })

local function build_polar(world, bands)
  local nb = #bands
  local ratio = bands[2] / bands[1]
  local stride = AZ_COLS + 1
  local H, SH = {}, {}
  local sx, sz = world.sun.sx, world.sun.sz
  -- Sun elevation tangent for soft horizon-angle shadow casting.
  local sun_tan = max(0.14, world.sun.el * 0.85)
  local cz, az_s = {}, {}
  for c = 0, AZ_COLS do
    local az = -AZ_HALF + c / AZ_INV
    cz[c], az_s[c] = cos(az), sin(az)
  end
  for r = 0, nb do
    local d = (r == 0) and (bands[1] / ratio) or bands[r]
    local base = r * stride
    for c = 0, AZ_COLS do
      local x, z = d * cz[c], d * az_s[c]
      local h = world:ground(x, z)
      H[base + c] = h
      -- 4-tap cast terrain shadow marching toward the sun.
      local occl = 0
      local step1 = world:ground(x + sx * 42, z + sz * 42) - (h + 42 * sun_tan)
      if step1 > occl then occl = step1 end
      local step2 = world:ground(x + sx * 115, z + sz * 115) - (h + 115 * sun_tan)
      if step2 > occl then occl = step2 end
      local step3 = world:ground(x + sx * 250, z + sz * 250) - (h + 250 * sun_tan)
      if step3 > occl then occl = step3 end
      local step4 = world:ground(x + sx * 480, z + sz * 480) - (h + 480 * sun_tan)
      if step4 > occl then occl = step4 end
      local sh = 1.0 - min(0.42, max(0, occl / 26) * 0.42)
      SH[base + c] = sh
    end
  end
  return { H = H, SH = SH, stride = stride, nb = nb, bands = bands }
end

function FX.terrain_cache(world, bands)
  local entry = terrain_caches[world]
  if not entry then
    entry = {}
    terrain_caches[world] = entry
  end
  local key = #bands
  if not entry[key] then
    entry[key] = build_polar(world, bands)
  end
  return entry[key]
end

-- Bilinear lookup on a specific band row r (0..nb) and azimuth az.
-- Falls back to exact world:ground() if azimuth exceeds the baked cone.
function FX.sample_band(cache, world, r, d, az, ca, sa)
  local fc = (az + AZ_HALF) * AZ_INV
  if fc >= 0 and fc < AZ_COLS then
    local c = floor(fc)
    local t = fc - c
    local idx = r * cache.stride + c
    local H, SH = cache.H, cache.SH
    local h = H[idx] + (H[idx + 1] - H[idx]) * t
    local sh = SH[idx] + (SH[idx + 1] - SH[idx]) * t
    return h, sh
  end
  return world:ground(d * ca, d * sa), 1.0
end

---------------------------------------------------------------------------
-- 2. Upgraded GPU Terrain Shader (Dual-Scale World Splatting + Cloud Shadows)
---------------------------------------------------------------------------

local terrain_shader_cache

local TERRAIN_GLSL = [[
extern vec3 u_haze;
extern float u_desert_scale;
extern vec3 u_shadow_tint;
extern vec3 u_rock_col;
extern vec2 u_cloud_off;
extern float u_cloud_amt;
extern float u_detail;
extern float u_strata;
extern float u_warm;
extern float u_fog_amt;

vec4 effect(vec4 light, Image tile, vec2 uv, vec2 pixel) {
  vec3 macro = Texel(tile, uv).rgb;
  // Low-frequency rotated/offset macro tap breaks up long-range hillside tiling.
  vec3 far_macro = Texel(tile, uv * 0.37 + vec2(0.19, 0.53)).rgb;
  vec3 base_col = mix(macro, far_macro, 0.22);

  vec2 muv = uv * 4.15 + vec2(0.37, 0.71);
  vec3 micro = Texel(tile, muv).rgb;
  float h0 = dot(micro, vec3(0.30, 0.59, 0.11));
  float h = clamp(light.a, 0.0, 1.0);
  float near_w = 1.0 - h * 0.65;

  // Balanced tangent micro-normals calibrated for real photographic 512x512 terrain tiles.
  float hx = dot(Texel(tile, muv + vec2(0.0065, 0.0)).rgb, vec3(0.30, 0.59, 0.11));
  float hy = dot(Texel(tile, muv + vec2(0.0, 0.0065)).rgb, vec3(0.30, 0.59, 0.11));
  vec3 nrm = normalize(vec3((h0 - hx) * 1.9, (h0 - hy) * 1.9, 1.0));
  float rake = clamp(dot(nrm, normalize(vec3(-0.52, 0.48, 0.70))), 0.78, 1.18);
  // Subtle natural mineral/dry-grass specular glint (explicit squaring avoids GLES2 pow(0,y) NaN).
  float sp = max(0.0, dot(nrm, normalize(vec3(-0.34, 0.42, 0.84))));
  float sp2 = sp * sp;
  float sp4 = sp2 * sp2;
  float sheen = (sp4 * sp4) * 0.09 * near_w;

  // Haze-attenuated photographic albedo modulation (100% fp16/mediump safe; uses real photo grit).
  vec3 albedo = base_col * mix(1.0, 0.86 + 0.28 * h0, u_detail * near_w);

  // Tri-material natural splatting: base turf/soil + steep-slope shale/sandstone scree + gravel wash.
  float lum_in = clamp(dot(light.rgb, vec3(0.30, 0.59, 0.11)), 0.0, 1.25);
  float rock_mask = smoothstep(0.68, 0.38, lum_in) * (0.34 + 0.38 * u_strata);
  float scree_pat = smoothstep(0.42, 0.78, h0) * 0.20;
  if (u_strata > 0.01) {
    vec2 suv = fract(uv * 0.5) * 6.283185;
    float band = 0.90 + 0.10 * sin(suv.x * 4.0 + suv.y * 2.0 + h0 * 4.8);
    albedo = mix(albedo, u_rock_col * (0.82 + 0.32 * h0), clamp(rock_mask + scree_pat * 0.5, 0.0, 0.85)) * band;
  } else {
    // Subtle sun-baked gravel/dirt patches on dry ridges & hollows.
    float gravel = smoothstep(0.62, 0.88, dot(base_col, vec3(0.33))) * 0.18;
    albedo = mix(albedo, u_rock_col * (0.86 + 0.28 * h0), clamp(rock_mask * 0.68 + gravel, 0.0, 0.72));
  }

  // Drifting cumulus cloud shadows across the valley floor (0 extra texture fetches).
  vec2 cp = uv * 0.052 + u_cloud_off;
  float cw = sin(cp.x * 6.2831 + sin(cp.y * 3.9)) * cos(cp.y * 5.21 + cos(cp.x * 2.8));
  float cloud = smoothstep(0.12, 0.76, cw) * u_cloud_amt;
  vec3 lit_rgb = light.rgb * (1.0 - cloud * 0.26) * mix(1.0, rake, u_detail * 0.70 * near_w);

  // Natural skylight ambient fill inside cast valley shadows + warm dry-grass crest sheen.
  float lum = clamp(dot(lit_rgb, vec3(0.30, 0.59, 0.11)), 0.0, 1.0);
  vec3 shaded = albedo * lit_rgb + albedo * u_shadow_tint * (1.0 - lum) * 0.28;
  shaded += vec3(1.0, 0.93, 0.78) * sheen * lum * (1.0 - cloud);

  // Atmospheric Rayleigh haze + low-altitude valley ground-fog pooling in shaded hollows.
  float hcurve = h * h * (3.0 - 2.0 * h);
  float hollow_fog = (1.0 - lum) * smoothstep(0.12, 0.62, h) * (1.0 - smoothstep(0.75, 1.0, h)) * u_fog_amt;
  vec3 horizon = mix(u_haze, u_haze * vec3(1.14, 0.97, 0.84), clamp(u_warm, 0.0, 1.0) * h);
  vec3 col = mix(shaded, horizon, clamp(mix(h, hcurve, 0.45) + hollow_fog * 0.42, 0.0, 0.96));
  // Fade the distant Mojave slope into the painted foothills beyond the
  // playable range. UVs are world coordinates divided by the tile size.
  float opacity = 1.0 - smoothstep(3500.0, 4350.0, length(uv) * u_desert_scale);
  return vec4(col, opacity);
}
]]

function FX.terrain_shader()
  if terrain_shader_cache ~= nil then return terrain_shader_cache end
  if not G.newShader then terrain_shader_cache = false; return false end
  local ok, sh = pcall(G.newShader, TERRAIN_GLSL)
  terrain_shader_cache = ok and sh or false
  return terrain_shader_cache
end

---------------------------------------------------------------------------
-- 3. Single-Pass Riflescope Optics, Refractive Mirage & Filmic Tone-Map
---------------------------------------------------------------------------
-- Renders the scope interior to a square canvas (432x432, High detail only)
-- and composites it in ONE fragment shader pass:
--   * True refractive heat mirage driven by zone crosswind & lean angle
--   * Subtle peripheral chromatic aberration (0 at center), no distortion
--   * Natural DSLR ACES-filmic tone curve (prevents highlight clip, deepens shadow)
--   * Dynamic eye-box shadow & anti-aliased machined scope bezel

local optics_shader_cache
local lens_canvas, lens_size

local OPTICS_GLSL = [[
extern vec2 u_mirage_dir;
extern vec2 u_mirage_scroll;
extern float u_mirage_str;
extern float u_mirage_calm;
extern float u_time;
extern vec2 u_eye;
extern vec3 u_grade;
extern float u_coating;
extern float u_edge_blur;

vec3 aces_filmic(vec3 x) {
  return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 pixel) {
  vec2 p = uv * 2.0 - 1.0;
  float r2 = dot(p, p);
  if (r2 > 1.015) {
    return vec4(0.0, 0.0, 0.0, 1.0);
  }
  float r = sqrt(r2);

  // No barrel distortion: the reticle is drawn on top afterwards, so the
  // scene must stay 1:1 with it all the way to the edge for holds to work.
  vec2 cuv = uv;

  // Refractive heat mirage: multi-octave scrolling thermal waves along wind lean.
  if (u_mirage_str > 0.001) {
    vec2 perp = vec2(-u_mirage_dir.y, u_mirage_dir.x);
    vec2 mp = cuv * 22.0 + u_mirage_scroll;
    float along = dot(mp, u_mirage_dir);
    float across = dot(mp, perp);
    float w1 = sin(across * 2.9 + sin(along * 0.85 + u_time * 3.1) * 1.6 + u_time * (3.6 + 2.4 * u_mirage_calm));
    float w2 = cos(across * 5.7 - along * 1.15 - u_time * (5.4 + 2.0 * u_mirage_calm));
    float wave = (w1 * 0.65 + w2 * 0.35) * u_mirage_str * (1.0 - 0.35 * r2);
    cuv += perp * (wave * 0.0046) + u_mirage_dir * (wave * 0.0014 * u_mirage_calm);
  }

  // Chromatic aberration at the outer 30% of the objective lens.
  float ca = max(0.0, r - 0.58) * 0.0068;
  vec2 dir = (r > 0.001) ? (p / r) : vec2(0.0);
  vec3 col;
  if (ca > 0.0003) {
    col.r = Texel(tex, clamp(cuv + dir * ca, 0.002, 0.998)).r;
    col.g = Texel(tex, clamp(cuv, 0.002, 0.998)).g;
    col.b = Texel(tex, clamp(cuv - dir * ca, 0.002, 0.998)).b;
  } else {
    col = Texel(tex, clamp(cuv, 0.002, 0.998)).rgb;
  }

  // Gentle peripheral optical softness (simulated objective lens edge falloff).
  if (u_edge_blur > 0.001 && r > 0.72) {
    float b = smoothstep(0.72, 0.99, r) * u_edge_blur * 0.0042;
    vec3 blur = (
      Texel(tex, clamp(cuv + vec2(b, b), 0.002, 0.998)).rgb +
      Texel(tex, clamp(cuv + vec2(-b, b), 0.002, 0.998)).rgb +
      Texel(tex, clamp(cuv + vec2(b, -b), 0.002, 0.998)).rgb +
      Texel(tex, clamp(cuv + vec2(-b, -b), 0.002, 0.998)).rgb
    ) * 0.25;
    col = mix(col, blur, smoothstep(0.72, 0.99, r) * 0.52);
  }

  // Grounded DSLR filmic natural tone curve + weather color balance.
  col *= u_grade;
  vec3 film = aces_filmic(col * 1.06);
  col = mix(col, film, 0.42);

  // Subtle emerald-blue anti-reflective multi-coated lens glint near the rim.
  float rim = smoothstep(0.78, 0.96, r) * (1.0 - smoothstep(0.96, 1.0, r));
  col += vec3(0.04, 0.11, 0.12) * rim * u_coating;

  // Dynamic eye-box optical shadow (shifts subtly with sway & recoil).
  vec2 ep = p - u_eye;
  float er = length(ep);
  float vig = 1.0 - smoothstep(0.70, 1.02, er) * 0.62;
  col *= vig;

  // Razor-sharp anti-aliased optical aperture & subtle metallic bezel ring.
  float mask = 1.0 - smoothstep(0.986, 1.002, r);
  float bezel = smoothstep(0.980, 0.990, r) * (1.0 - smoothstep(0.992, 1.005, r));
  col = col * mask + vec3(0.14, 0.16, 0.18) * bezel * 0.75;
  return vec4(col, 1.0);
}
]]

local function optics_shader()
  if optics_shader_cache ~= nil then return optics_shader_cache end
  if not (G.newShader and G.newCanvas and G.setCanvas) then
    optics_shader_cache = false
    return false
  end
  local ok, sh = pcall(G.newShader, OPTICS_GLSL)
  optics_shader_cache = ok and sh or false
  return optics_shader_cache
end

local function ensure_canvas(target_size)
  if lens_canvas and lens_size == target_size then return lens_canvas end
  if lens_canvas and lens_canvas.release then pcall(lens_canvas.release, lens_canvas) end
  local ok, c = pcall(G.newCanvas, target_size, target_size)
  if ok and c then
    c:setFilter("linear", "linear")
    lens_canvas, lens_size = c, target_size
    return c
  end
  lens_canvas, lens_size = false, nil
  return false
end

local saved_canvas
local active_lens = false

function FX.begin_lens(cx, cy, r, low)
  -- Low detail is what Auto falls back to on slow frames: skip the extra
  -- canvas pass entirely rather than drawing it smaller and stretching it.
  if low then return false end
  local sh = optics_shader()
  if not sh then return false end
  local target = r * 2
  local canvas = ensure_canvas(target)
  if not canvas then return false end
  saved_canvas = G.getCanvas and G.getCanvas() or nil
  local ok = pcall(G.setCanvas, canvas)
  if not ok then return false end
  G.push()
  G.origin()
  G.clear(0, 0, 0, 1)
  local sc = target / (r * 2)
  G.scale(sc, sc)
  G.translate(-(cx - r), -(cy - r))
  active_lens = true
  return true
end

function FX.end_lens(cx, cy, r, opts)
  if not active_lens then return false end
  active_lens = false
  G.pop()
  G.setCanvas(saved_canvas)
  saved_canvas = nil

  local x0, y0, diam = cx - r, cy - r, r * 2
  -- Clean black surround outside the square lens region (4 rects instead of 48 polys).
  G.setColor(0, 0, 0, 1)
  if y0 > 0 then G.rectangle("fill", 0, 0, 640, y0) end
  if y0 + diam < 480 then G.rectangle("fill", 0, y0 + diam, 640, 480 - (y0 + diam)) end
  if x0 > 0 then G.rectangle("fill", 0, y0, x0, diam) end
  if x0 + diam < 640 then G.rectangle("fill", x0 + diam, y0, 640 - (x0 + diam), diam) end

  local sh = optics_shader()
  if sh and lens_canvas then
    local o = opts or {}
    sh:send("u_mirage_dir", o.mirage_dir or { 0, -1 })
    sh:send("u_mirage_scroll", o.mirage_scroll or { 0, 0 })
    sh:send("u_mirage_str", o.mirage_str or 0)
    sh:send("u_mirage_calm", o.mirage_calm or 0)
    sh:send("u_time", o.time or 0)
    sh:send("u_eye", o.eye or { 0, 0 })
    sh:send("u_grade", o.grade or { 1, 1, 1 })
    sh:send("u_coating", o.coating or 0.65)
    sh:send("u_edge_blur", o.edge_blur or 0.7)
    G.setColor(1, 1, 1, 1)
    G.setShader(sh)
    local sc = diam / lens_size
    local ok = pcall(G.draw, lens_canvas, x0, y0, 0, sc, sc)
    G.setShader()
    if ok then return true end
  end
  return false
end

function FX.active() return active_lens end

return FX
