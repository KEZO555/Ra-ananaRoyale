// The room server on this computer, for tests: node server/tests/local.mjs <port> [delay ms one way] [jitter ms]
// Runs the real worker.js with a small stand-in for what Cloudflare gives it. Keeps the order of messages, as TCP does.
import http from "node:http"; import { createHash } from "node:crypto";
const [port, delay = 0, jitter = 0] = process.argv.slice(2).map(Number);
const later = new WeakMap();
function wait(ws, f) { const at = Math.max((later.get(ws) || 0) + 0.01, performance.now() + delay + Math.random() * jitter); later.set(ws, at); delay || jitter ? setTimeout(f, at - performance.now()) : f(); }
class Sock {      // the server's end
  constructor() { this.readyState = 1; this.tags = []; this.held = []; this.out = (o, b) => this.held.push([o, b]); }
  accept() {}
  send(m) { if (this.readyState !== 1) throw new Error("closed"); const s = typeof m === "string"; const b = Buffer.from(s ? m : new Uint8Array(m)); wait(this, () => this.out(s ? 1 : 2, b)); }
  close(code = 1000, why = "") { if (this.readyState > 1) return; this.readyState = 2; const b = Buffer.alloc(2 + Buffer.byteLength(why)); b.writeUInt16BE(code); b.write(why, 2); wait(this, () => { this.out(8, b); setTimeout(() => this.net?.end(), 50); }); }
}
globalThis.WebSocketPair = class { constructor() { this[0] = {}; this[1] = new Sock(); this[0].peer = this[1]; } };
globalThis.WebSocketRequestResponsePair = class { constructor(a, b) { this.a = a; this.b = b; } };
const R = globalThis.Response;
globalThis.Response = class extends R { constructor(b, i = {}) { super(b, i.status === 101 ? { status: 200 } : i); this.code = i.status || 200; this.webSocket = i.webSocket; } get status() { return this.code; } };
const Q = globalThis.Request;
globalThis.Request = class extends Q { constructor(u) { super(u); } };
const mod = await import("../worker.js");
const rooms = new Map();
const env = { ROOMS: { idFromName: (n) => n, get(n) { if (!rooms.has(n)) { const s = { socks: [], getWebSockets(t) { return this.socks.filter((w) => w.readyState < 3 && (!t || w.tags.includes(t))); }, getTags: (w) => w.tags, setWebSocketAutoResponse(p) { this.auto = p; }, acceptWebSocket(w, t) { w.tags = t; w.state = this; this.socks.push(w); } }; const r = new mod.Room(s); s.room = r; rooms.set(n, r); } return { fetch: (q) => rooms.get(n).fetch(q) }; } } };
const count = { in: 0, bytes: 0 };
const srv = http.createServer(async (q, r) => { const a = await mod.default.fetch(new Request("http://x" + q.url), env); r.writeHead(a.status); r.end(await a.text()); });
srv.on("upgrade", async (q, net) => {
  net.on("error", () => {});
  // fetch() hides Upgrade and Origin, so the worker gets a plain object with the same reading functions
  const h = { get: (n) => q.headers[n.toLowerCase()] ?? null };
  const a = await mod.default.fetch({ url: "http://x" + q.url, headers: h }, env);
  if (a.status !== 101) { net.end(`HTTP/1.1 ${a.status} no\r\nContent-Length: 0\r\nConnection: close\r\n\r\n`); return; }
  const ws = a.webSocket.peer; ws.net = net; net.setNoDelay(true);
  net.write("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + createHash("sha1").update(q.headers["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64") + "\r\n\r\n");
  ws.out = (o, b) => { if (net.destroyed) return; const n = b.length; const head = n < 126 ? Buffer.from([128 | o, n]) : n < 65536 ? Buffer.from([128 | o, 126, n >> 8, n & 255]) : Buffer.concat([Buffer.from([128 | o, 127, 0, 0, 0, 0]), (() => { const x = Buffer.alloc(4); x.writeUInt32BE(n); return x; })()]); net.write(Buffer.concat([head, b])); };
  for (const [o, b] of ws.held) ws.out(o, b); ws.held = [];
  let buf = Buffer.alloc(0), part = []; let kind = 0, over = false;
  const end = () => { if (over) return; over = true; const was = ws.readyState; ws.readyState = 3; if (ws.state) { if (was === 1) ws.state.room.webSocketClose(ws, 1006, "", false); } };
  net.on("close", end);
  net.on("data", (d) => {
    buf = Buffer.concat([buf, d]);
    for (;;) {
      if (buf.length < 6) return; let n = buf[1] & 127, p = 2;
      if (n === 126) { if (buf.length < 8) return; n = buf.readUInt16BE(2); p = 4; } else if (n === 127) { if (buf.length < 14) return; n = buf.readUInt32BE(6); p = 10; }
      if (buf.length < p + 4 + n) return;
      const mask = buf.subarray(p, p + 4), body = Buffer.from(buf.subarray(p + 4, p + 4 + n)); for (let i = 0; i < n; i++) body[i] ^= mask[i & 3];
      const fin = buf[0] & 128, op = buf[0] & 15; buf = buf.subarray(p + 4 + n);
      if (op === 8) { end(); net.end(); return; }
      if (op === 9) { ws.out(10, body); continue; } if (op === 10) continue;
      if (op) kind = op; part.push(body); if (!fin) continue;
      const all = Buffer.concat(part); part = [];
      if (!ws.state) continue;
      if (kind === 1 && all.toString() === ws.state.auto?.a) { ws.out(1, Buffer.from(ws.state.auto.b)); continue; }
      count.in++; count.bytes += all.length;
      if (ws.readyState === 1) ws.state.room.webSocketMessage(ws, kind === 1 ? all.toString() : all.buffer.slice(all.byteOffset, all.byteOffset + all.length));
    }
  });
});
srv.listen(port, "127.0.0.1", () => console.log("rooms on", port, "delay", delay, "+", jitter));
setInterval(() => { if (count.in) console.log("messages", count.in, "KB", Math.round(count.bytes / 1024)); }, 10000);
