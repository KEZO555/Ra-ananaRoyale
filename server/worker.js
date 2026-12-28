// Raanana Royale: joins two computers with a room code. Runs on Cloudflare (Worker + one Durable Object for each room).
// It only passes messages on: it keeps nothing, and does not read what is inside.
//   /open        the host. Hears its code first (six digits), then "+" when the friend comes and "-" when the friend goes
//   /join/123456 the guest. Hears "+" when inside
// Everything else is binary and goes to the other side as it is. "p" is answered with "q" without waking the room.
const NO_ROOM = 4404, FULL = 4409, HOST_LEFT = 4410, LIMIT = 65536, RATE = 300;

const digits = () => String(100000 + crypto.getRandomValues(new Uint32Array(1))[0] % 900000);

export default {
  async fetch(req, env) {
    const path = new URL(req.url).pathname;
    if (path === "/") return new Response("Raanana Royale: room server\n");
    if ((req.headers.get("Upgrade") || "").toLowerCase() !== "websocket") return new Response("not found\n", { status: 404 });
    if (req.headers.get("Origin")) return new Response("only for the game\n", { status: 403 });   // no web pages
    const room = (code) => env.ROOMS.get(env.ROOMS.idFromName(code), { locationHint: "me" });
    if (path === "/open") {
      for (let i = 0; i < 6; i++) {
        const code = digits();
        const r = await room(code).fetch(new Request("https://room/host/" + code, req));
        if (r.status !== 409) return r;
      }
      return new Response("busy\n", { status: 503 });
    }
    const m = /^\/join\/(\d{6})$/.exec(path);
    if (m) return room(m[1]).fetch(new Request("https://room/guest/" + m[1], req));
    return new Response("not found\n", { status: 404 });
  },
};

export class Room {
  constructor(state) {
    this.state = state;
    this.count = new Map();
    state.setWebSocketAutoResponse(new WebSocketRequestResponsePair("p", "q"));
  }
  find(role) { return this.state.getWebSockets(role).find((w) => w.readyState === 1); }
  async fetch(req) {
    const [, role, code] = new URL(req.url).pathname.split("/");
    const host = this.find("host");
    if (role === "host" && host) return new Response("taken\n", { status: 409 });
    const [client, server] = Object.values(new WebSocketPair());
    const no = role === "host" ? 0 : !host ? NO_ROOM : this.find("guest") ? FULL : 0;
    if (no) {
      server.accept(); server.close(no, no === FULL ? "full" : "no room");
    } else {
      this.state.acceptWebSocket(server, [role]);
      if (role === "host") server.send(code);
      else { server.send("+"); host.send("+"); }
    }
    return new Response(null, { status: 101, webSocket: client });
  }
  role(ws) { return this.state.getTags(ws)[0]; }
  webSocketMessage(ws, m) {
    if (typeof m === "string") return;
    const now = Date.now(); let c = this.count.get(ws);
    if (!c || now - c.t > 1000) this.count.set(ws, c = { t: now, n: 0 });
    if (m.byteLength > LIMIT || ++c.n > RATE) { this.gone(ws); ws.close(1008, "too much"); return; }
    const to = this.find(this.role(ws) === "host" ? "guest" : "host");
    if (to) to.send(m);
  }
  gone(ws) {
    this.count.delete(ws);
    if (this.role(ws) === "host") {
      for (const g of this.state.getWebSockets("guest")) try { g.close(HOST_LEFT, "host left"); } catch {}
    } else {
      const other = this.state.getWebSockets("guest").some((w) => w !== ws && w.readyState === 1);
      const h = this.find("host"); if (h && !other) h.send("-");
    }
  }
  webSocketClose(ws) { this.gone(ws); try { ws.close(1000); } catch {} }
  webSocketError(ws) { this.gone(ws); }
}
