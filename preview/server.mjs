import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const PORT = Number(process.env.PORT || 3000);

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".png": "image/png",
  ".json": "application/json; charset=utf-8",
  ".love": "application/octet-stream",
  ".zip": "application/zip",
};

function sendFile(res, filePath, downloadName = null) {
  if (!fs.existsSync(filePath) || !fs.statSync(filePath).isFile()) {
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not found");
    return;
  }
  const ext = path.extname(filePath).toLowerCase();
  const headers = {
    "Content-Type": MIME[ext] || "application/octet-stream",
    "Cache-Control": "no-cache",
  };
  if (downloadName) {
    headers["Content-Disposition"] = `attachment; filename="${downloadName}"`;
  }
  res.writeHead(200, headers);
  fs.createReadStream(filePath).pipe(res);
}

const server = http.createServer((req, res) => {
  const urlPath = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`).pathname;

  if (urlPath === "/" || urlPath === "/index.html") {
    return sendFile(res, path.join(__dirname, "index.html"));
  }
  if (urlPath === "/app.js") {
    return sendFile(res, path.join(__dirname, "app.js"));
  }
  if (urlPath.startsWith("/src/art/")) {
    const safeName = path.basename(urlPath);
    return sendFile(res, path.join(ROOT, "src", "art", safeName));
  }
  if (urlPath === "/download/openrange.love") {
    return sendFile(res, path.join(ROOT, "dist", "openrange.love"), "openrange.love");
  }
  if (urlPath === "/download/openrange.zip") {
    return sendFile(res, path.join(ROOT, "dist", "openrange.zip"), "openrange.zip");
  }
  if (urlPath === "/api/status") {
    const lovePath = path.join(ROOT, "dist", "openrange.love");
    const zipPath = path.join(ROOT, "dist", "openrange.zip");
    const payload = {
      ok: true,
      loveSize: fs.existsSync(lovePath) ? fs.statSync(lovePath).size : 0,
      zipSize: fs.existsSync(zipPath) ? fs.statSync(zipPath).size : 0,
    };
    res.writeHead(200, { "Content-Type": "application/json; charset=utf-8" });
    res.end(JSON.stringify(payload));
    return;
  }

  res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
  res.end("Not found");
});

// Local only. Set HOST=0.0.0.0 to show the preview to other devices on your network.
const HOST = process.env.HOST || "127.0.0.1";
server.listen(PORT, HOST, () => {
  console.log(`Open Range graphics preview server listening on http://${HOST}:${PORT}`);
});
