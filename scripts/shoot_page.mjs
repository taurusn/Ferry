// Full-page screenshots of a local HTML page at given widths, with Playwright's chrome-headless-shell.
// Usage: node scripts/shoot_page.mjs <page.html> <out-dir> [width ...]   (default widths: 1176 390)
// Writes <out-dir>/full-<width>.png and slices of 2600 px (<out-dir>/<width>-NN.png) for reading.
// Uses only Node 22's built-in WebSocket and the DevTools protocol; nothing is installed.
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync, existsSync, readdirSync, rmSync, mkdirSync } from "node:fs";
import { tmpdir, homedir } from "node:os";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [page, outDir, ...w] = process.argv.slice(2);
if (!page || !outDir) { console.error("usage: node shoot_page.mjs <page.html> <out-dir> [width ...]"); process.exit(2); }
const widths = (w.length ? w : ["1176", "390"]).map(Number);
const cache = join(homedir(), "Library/Caches/ms-playwright");
const shellDir = readdirSync(cache).filter((d) => d.startsWith("chromium_headless_shell-")).sort().pop();
const shell = join(cache, shellDir, "chrome-headless-shell-mac-arm64/chrome-headless-shell");
mkdirSync(outDir, { recursive: true });
const profile = mkdtempSync(join(tmpdir(), "shoot-"));
const chrome = spawn(shell, ["--remote-debugging-port=0", `--user-data-dir=${profile}`, "--hide-scrollbars",
  "--force-device-scale-factor=1", "--no-first-run", "about:blank"], { stdio: "ignore" });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let port;
for (let i = 0; i < 100 && !port; i++) {
  const f = join(profile, "DevToolsActivePort");
  if (existsSync(f)) port = readFileSync(f, "utf8").split("\n")[0];
  else await sleep(100);
}
if (!port) { chrome.kill(); throw new Error("chrome-headless-shell did not start"); }
const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
await new Promise((r) => ws.addEventListener("open", r, { once: true }));
let id = 0;
const waiting = new Map();
const events = [];
ws.addEventListener("message", (e) => {
  const m = JSON.parse(e.data);
  if (m.id && waiting.has(m.id)) { const { ok, no } = waiting.get(m.id); waiting.delete(m.id); m.error ? no(new Error(JSON.stringify(m.error))) : ok(m.result); }
  else if (m.method) events.push(m);
});
const send = (method, params = {}) => new Promise((ok, no) => { const n = ++id; waiting.set(n, { ok, no }); ws.send(JSON.stringify({ id: n, method, params })); });

await send("Page.enable");
await send("Runtime.enable");
const url = pathToFileURL(resolve(page)).href;
const report = [];
for (const width of widths) {
  await send("Emulation.setDeviceMetricsOverride", { width, height: 900, deviceScaleFactor: 1, mobile: width < 500 });
  events.length = 0;
  await send("Page.navigate", { url });
  for (let i = 0; i < 100 && !events.some((e) => e.method === "Page.loadEventFired"); i++) await sleep(100);
  await send("Runtime.evaluate", { expression: "document.fonts.ready.then(() => true)", awaitPromise: true });
  await sleep(600);
  const { result } = await send("Runtime.evaluate", { expression: "JSON.stringify([document.documentElement.scrollHeight, document.documentElement.scrollWidth])", returnByValue: true });
  const [height, scrollWidth] = JSON.parse(result.value);
  const errors = events.filter((e) => e.method === "Runtime.exceptionThrown").length;
  const shot = await send("Page.captureScreenshot", { format: "png", captureBeyondViewport: true, clip: { x: 0, y: 0, width, height, scale: 1 } });
  const full = join(outDir, `full-${width}.png`);
  writeFileSync(full, Buffer.from(shot.data, "base64"));
  // Slices come from the browser's own clip (sips --cropOffset proved unreliable, 2026-11-10).
  let slices = 0;
  for (let y = 0; y < height; y += 2600, slices++) {
    const h = Math.min(2600, height - y);
    const part = await send("Page.captureScreenshot", { format: "png", captureBeyondViewport: true, clip: { x: 0, y, width, height: h, scale: 1 } });
    writeFileSync(join(outDir, `${width}-${String(slices).padStart(2, "0")}.png`), Buffer.from(part.data, "base64"));
  }
  report.push(`${width} px: page ${height} px tall, scroll width ${scrollWidth}${scrollWidth > width ? " (HORIZONTAL SCROLL)" : ""}, ${errors} script errors, ${slices} slices`);
}
ws.close();
chrome.kill();
await sleep(200);
rmSync(profile, { recursive: true, force: true });
console.log(report.join("\n"));
