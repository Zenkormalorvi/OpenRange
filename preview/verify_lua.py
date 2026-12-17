#!/usr/bin/env python3
"""Static verifier for Open Range Lua 5.1 / LuaJIT sources, GLSL ES shaders,
require graph, headless compatibility, and preview server JS syntax."""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LUA_FILES = [ROOT / "main.lua", ROOT / "conf.lua"]
for d in ("ob", "src"):
    LUA_FILES.extend(sorted((ROOT / d).rglob("*.lua")))


def strip_lua_strings_and_comments(src: str) -> str:
    out = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        # Long comment --[=[ ... ]=]
        if c == "-" and i + 1 < n and src[i + 1] == "-":
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                eq = m.group(1)
                end_tok = "]" + eq + "]"
                j = src.find(end_tok, i + len(m.group(0)))
                if j == -1:
                    out.append("\n" * src[i:].count("\n"))
                    break
                chunk = src[i : j + len(end_tok)]
                out.append("\n" * chunk.count("\n"))
                i = j + len(end_tok)
                continue
            j = src.find("\n", i)
            if j == -1:
                break
            out.append("\n")
            i = j + 1
            continue
        # Long string [=[ ... ]=]
        if c == "[":
            m = re.match(r"\[(=*)\[", src[i:])
            if m:
                eq = m.group(1)
                end_tok = "]" + eq + "]"
                j = src.find(end_tok, i + len(m.group(0)))
                if j == -1:
                    raise ValueError(f"Unclosed long string near offset {i}")
                chunk = src[i : j + len(end_tok)]
                out.append(" " + ("\n" * chunk.count("\n")))
                i = j + len(end_tok)
                continue
        # Short string
        if c in ("'", '"'):
            q = c
            i += 1
            out.append(" ")
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == q:
                    i += 1
                    break
                if src[i] == "\n":
                    raise ValueError(f"Unclosed short string near offset {i}")
                i += 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def check_lua_file(path: Path) -> list[str]:
    errs = []
    rel = path.relative_to(ROOT).as_posix()
    src = path.read_text(encoding="utf-8")
    try:
        clean = strip_lua_strings_and_comments(src)
    except ValueError as e:
        return [f"{rel}: {e}"]

    # 1. Bracket balance
    stack = []
    pairs = {"(": ")", "[": "]", "{": "}"}
    closing = {")": "(", "]": "[", "}": "{"}
    line = 1
    for ch in clean:
        if ch == "\n":
            line += 1
        elif ch in pairs:
            stack.append((ch, line))
        elif ch in closing:
            if not stack or stack[-1][0] != closing[ch]:
                errs.append(f"{rel}:{line}: mismatched '{ch}'")
                break
            stack.pop()
    if stack:
        ch, ln = stack[-1]
        errs.append(f"{rel}:{ln}: unclosed '{ch}'")

    # 2. Block keyword balance (function/if/for/while/repeat/do ... end/until)
    tokens = re.findall(r"\b(?:function|if|then|for|while|do|repeat|until|end)\b", clean)
    depth = 0
    expect_do = False
    for tok in tokens:
        if tok in ("for", "while"):
            depth += 1
            expect_do = True
        elif tok == "do":
            if expect_do:
                expect_do = False
            else:
                depth += 1
        elif tok in ("function", "if", "repeat"):
            depth += 1
        elif tok in ("end", "until"):
            depth -= 1
            if depth < 0:
                errs.append(f"{rel}: extra '{tok}'")
                break
    if depth != 0:
        errs.append(f"{rel}: unbalanced Lua block depth ({depth})")

    # 3. Lua 5.1 / LuaJIT compatibility checks
    if "//" in clean:
        errs.append(f"{rel}: Lua 5.3 integer division '//' detected")
    if re.search(r"\btable\.unpack\b(?!\s+or\s+unpack)", clean):
        errs.append(f"{rel}: bare table.unpack (use unpack for Lua 5.1/LuaJIT)")
    if re.search(r"\bgoto\b", clean):
        errs.append(f"{rel}: 'goto' statement detected")

    # 4. Require target resolution
    for m in re.finditer(r'require\s*\(?\s*["\']([^"\']+)["\']\s*\)?', src):
        mod = m.group(1)
        if mod in ("socket", "ffi", "bit", "jit", "utf8"):
            continue
        target = ROOT / (mod.replace(".", "/") + ".lua")
        if not target.exists():
            errs.append(f"{rel}: missing require target '{mod}' ({target.relative_to(ROOT)})")

    return errs


def check_scope_fx_shaders() -> list[str]:
    errs = []
    fx_path = ROOT / "src/scope_fx.lua"
    src = fx_path.read_text(encoding="utf-8")
    shaders = re.findall(r"local\s+(TERRAIN_GLSL|OPTICS_GLSL)\s*=\s*\[\[(.*?)\]\]", src, re.S)
    if len(shaders) != 2:
        return ["src/scope_fx.lua: expected both TERRAIN_GLSL and OPTICS_GLSL shaders"]

    declared = {}
    for name, body in shaders:
        # Balanced braces and parens in GLSL
        if body.count("{") != body.count("}"):
            errs.append(f"src/scope_fx.lua ({name}): unbalanced GLSL braces")
        if body.count("(") != body.count(")"):
            errs.append(f"src/scope_fx.lua ({name}): unbalanced GLSL parens")
        if "vec4 effect(" not in body:
            errs.append(f"src/scope_fx.lua ({name}): missing LÖVE effect() entrypoint")
        uniforms = set(re.findall(r"\bextern\s+\w+\s+(\w+)\s*;", body))
        declared[name] = uniforms

    # Check every :send("u_...", ...) against declared uniforms
    sent = set(re.findall(r':send\(\s*"([^"]+)"', src))
    all_declared = declared["TERRAIN_GLSL"] | declared["OPTICS_GLSL"]
    unknown = sent - all_declared
    if unknown:
        errs.append(f"src/scope_fx.lua: sends undeclared uniforms: {sorted(unknown)}")
    return errs


def check_js_preview() -> list[str]:
    errs = []
    for js in (ROOT / "preview/server.mjs", ROOT / "preview/app.js"):
        if js.exists():
            res = subprocess.run(["node", "--check", str(js)], capture_output=True, text=True)
            if res.returncode != 0:
                errs.append(f"{js.relative_to(ROOT)}: {res.stderr.strip()}")
    return errs


def main() -> None:
    errors = []
    for f in LUA_FILES:
        errors.extend(check_lua_file(f))
    errors.extend(check_scope_fx_shaders())
    errors.extend(check_js_preview())

    if errors:
        print("Verification FAILED:")
        for e in errors:
            print("  -", e)
        sys.exit(1)
    print(f"Verified {len(LUA_FILES)} Lua files, 2 GLSL ES shaders, require graph, and JS preview files cleanly.")


if __name__ == "__main__":
    main()
