class_name Net
extends RefCounted
## Two players, on one network or from two homes. One opens a room: that computer runs the bots, the circle and who falls (the host).
## The other (the guest) walks, shoots and heals by itself, draws the bots from what the host sends and reports its hits.
## Loot is not shared: both see the same things lying around, and each takes its own copy. Cars and scooters are shared.
## A person has the same number on both computers: 0 to 97 bots, GUEST, HOST; -1 nobody.
const VERSION := 1             # to be raised with every change of what is sent
const PORT := 24650            # the game; one above it answers "who has a room open"
const GUEST := Game.NB - 1
const HOST := Game.NB
const MODES := ["", "plane", "fall", "chute", "drop", "car", "zip"]
const ASK := "RRNET?"
## where the room server is (wss://...), see server/README.md. Empty: only on one network. RR_RELAY for tests
const RELAY := ""
var G: Game
var peer = null                # ENetMultiplayerPeer on one network, Relay from home
var server := false            # a room is open here
var link := 0                  # the other computer, 0: nobody
var on := false                # two play in the match that is running
var host := false
var guest := false
var mate: Puppet
var other := ""                # the other one's name
var say := ""                  # one line for the menu
var found := {}                # rooms on this network: number -> [name, address, playing, last heard]
var rev := 0                   # raised when the menu has to be drawn again
var ask: PacketPeerUDP         # looks for rooms
var bell: PacketPeerUDP        # answers those who look
var ask_t := 0.0
var try_t := 0.0
var me_t := 0.0
var snap_t := 0.0
var zone_t := 0.0
var turn := 0
var room := hash([OS.get_process_id(), Time.get_unix_time_from_system()])
var made := 0                  # numbers for grenades and vehicles
static func port() -> int: return int(OS.get_environment("RR_PORT")) if OS.has_environment("RR_PORT") else PORT
static func neat(s: String) -> String:
	var o := ""
	for c in s.strip_edges(): if c.unicode_at(0) >= 32 and o.length() < 12: o += c
	return o if o != "" else "שחקן"
func sig() -> int: return hash([VERSION, G.W.nodes.size(), G.W.spots.size(), Guns.KINDS])
static func relay() -> String: return OS.get_environment("RR_RELAY") if OS.has_environment("RR_RELAY") else RELAY
## a room code: six digits, also with spaces or a dash
static func is_code(s: String) -> String: var c := s.replace(" ", "").replace("-", ""); return c if c.length() == 6 and c.is_valid_int() and not c[0] in "+-" else ""
func far() -> Relay: return peer as Relay if peer is Relay else null
func note(s: String) -> void: say = s; rev += 1

# ---------- rooms
func addresses() -> Array:
	var o := []
	for a in IP.get_local_addresses():
		var p := a.split(".")
		if p.size() == 4 and (p[0] == "10" or a.begins_with("192.168.") or (p[0] == "172" and int(p[1]) >= 16 and int(p[1]) < 32)): o.append(a)
	return o
func open_room() -> bool:
	leave(); peer = ENetMultiplayerPeer.new()
	if peer.create_server(port(), 1) != OK: peer = null; note("אי אפשר לפתוח משחק. אולי כבר פתוח משחק אחר במחשב הזה"); return false
	server = true; bell = PacketPeerUDP.new()
	if bell.bind(port() + 1) != OK: bell = null
	wire(); note("מחכים לחבר"); return true
## a room for a friend in another home
func open_far() -> bool:
	leave()
	if relay() == "": note("השרת לחיבור מהבית עוד לא הוגדר"); return false
	var r := Relay.new()
	if r.start(relay()) != OK: note("אין חיבור לשרת. יש אינטרנט?"); return false
	peer = r; server = true; try_t = 12; wire(); note("פותחים חדר"); return true
func join(address: String) -> bool:
	if is_code(address): return join_far(is_code(address))
	leave(); peer = ENetMultiplayerPeer.new()
	if not address.is_valid_ip_address() or peer.create_client(address, port()) != OK: peer = null; note("הכתובת לא נכונה"); return false
	try_t = 7; wire(); note("מתחברים"); return true
func join_far(c: String) -> bool:
	leave()
	if relay() == "": note("השרת לחיבור מהבית עוד לא הוגדר"); return false
	var r := Relay.new()
	if r.start(relay(), c) != OK: note("אין חיבור לשרת. יש אינטרנט?"); return false
	peer = r; try_t = 12; wire(); note("מתחברים לחדר"); return true
func wire() -> void:
	peer.peer_connected.connect(func(i: int): met.call_deferred(i))
	peer.peer_disconnected.connect(func(i: int): if i == link or not server: lost.call_deferred())
func met(i: int) -> void:
	if peer is ENetMultiplayerPeer and peer.get_peer(i): peer.get_peer(i).set_timeout(32, 8000, 15000)
	if peer and not server: put(i, "hello", [sig(), Config.name])
func leave() -> void:
	if peer: peer.close()
	peer = null; server = false; link = 0; try_t = 0; other = ""; say = ""; over(); rev += 1
	if bell: bell.close(); bell = null
func over() -> void: on = false; host = false; guest = false; mate = null
## the other one is gone
func lost() -> void:
	if peer == null: return
	var n := other; var was := on
	if server:
		link = 0; other = ""
		if was and mate:
			var m := mate; over()
			if m.alive and G.state in ["play", "pause"]: G.kill(m, null, false, false); G.big("%s כבר לא במשחק" % n)
		else: over()
		note("%s כבר לא כאן. מחכים לחבר" % n if n != "" else "מחכים לחבר")
	else:
		var tried := link == 0; leave(); note("החיבור לא הצליח" if tried else "החיבור נותק")
		if was and G.state in ["play", "pause", "lobby"]: G.quit_match(); G.menu.open("net")

## looks for rooms while the page is open
func search(v: bool) -> void:
	if v == (ask != null): return
	if not v: ask.close(); ask = null; return
	ask = PacketPeerUDP.new(); ask.set_broadcast_enabled(true); ask.bind(0); ask_t = 0; found.clear()
func poll(dt: float) -> void:
	if ask:
		ask_t -= dt
		if ask_t < 0:
			ask_t = 1; var to := ["255.255.255.255", "127.0.0.1"]
			for a in addresses(): to.append(a.substr(0, a.rfind(".")) + ".255")
			for a in to: ask.set_dest_address(a, port() + 1); ask.put_packet(ASK.to_utf8_buffer())
			for k in found.keys(): if G.wall - found[k][3] > 4: found.erase(k); rev += 1
		while ask.get_available_packet_count() > 0:
			var b := ask.get_packet(); var v = bytes_to_var(b) if b.size() < 300 else null; var ip := ask.get_packet_ip()
			if not v is Array or v.size() != 5 or v[0] != ASK or not (v[1] is int and v[2] is int and v[3] is String and v[4] is bool): continue
			if v[2] == room: continue
			var e := [neat(v[3]), ip, v[4], G.wall, v[1] == sig()]
			if not found.has(v[2]) or found[v[2]][0] != e[0] or found[v[2]][2] != e[2]: rev += 1
			elif found[v[2]][1] != "127.0.0.1": e[1] = found[v[2]][1]
			found[v[2]] = e
	if bell:
		while bell.get_available_packet_count() > 0:
			var b := bell.get_packet()
			if b.get_string_from_utf8() != ASK or link: continue
			bell.set_dest_address(bell.get_packet_ip(), bell.get_packet_port()); bell.put_packet(var_to_bytes([ASK, sig(), room, Config.name, G.state in ["play", "pause", "lobby"]]))
	if peer == null: return
	peer.poll()
	var F := far()
	if F:
		if server and F.code != "" and try_t > 0: try_t = 0; note("החדר פתוח. מחכים לחבר")
		if F.state == MultiplayerPeer.CONNECTION_DISCONNECTED:
			var open := F.code != "" and server; var was := link != 0; var w := F.why; var tried := try_t > 0
			if server: if was: lost()
			if server or not was: leave(); note({Relay.NO_ROOM: "אין חדר פתוח עם הקוד הזה", Relay.FULL: "כבר יש שניים בחדר הזה"}.get(w, "החיבור לשרת נותק. צריך לפתוח חדר חדש" if open else "אין חיבור לשרת. יש אינטרנט?" if tried else "החיבור נותק"))
			return
	if try_t > 0 and link == 0:
		try_t -= dt
		if F and try_t <= 0: leave(); note("השרת לא עונה. כדאי לנסות שוב"); return
		if try_t <= 0 or peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED: leave(); note("לא נמצא משחק בכתובת הזאת"); return
	while peer and peer.get_available_packet_count() > 0:
		var from: int = peer.get_packet_peer(); var b: PackedByteArray = peer.get_packet()
		if b.size() < 2: continue
		if b[0] == 1: if guest: read(b); continue
		var m = bytes_to_var(b.slice(1))
		if not m is Array or m.size() != 2 or not m[0] is String or not m[1] is Array: continue
		if link == 0 and not m[0] in ["hello", "welcome", "no"]: continue
		if m[0] == "hello": m[1].push_front(from)
		if has_method("r_" + m[0]) and get_method_argument_count("r_" + m[0]) == m[1].size(): callv("r_" + m[0], m[1])

# ---------- sending
func put(to: int, what: String, a: Array, sure := true) -> void:
	if peer == null: return
	var b := PackedByteArray([0]); b.append_array(var_to_bytes([what, a])); raw(to, b, sure)
func raw(to: int, b: PackedByteArray, sure: bool) -> void:
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return
	peer.set_target_peer(to); peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sure else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED; peer.put_packet(b)
## to the other player, while two play
func send(what: String, a := [], sure := true) -> void: if on and link: put(link, what, a, sure)

func id(p: Person) -> int: return -1 if p == null else (HOST if host else GUEST) if p == G.P else (GUEST if host else HOST) if p == mate else p.num if p is Bot else -1
func who(i: int) -> Person:
	if i == (HOST if host else GUEST): return G.P
	if i == (GUEST if host else HOST): return mate
	return G.bots[i] if i >= 0 and i < G.bots.size() else null
func close_to(p: Vector3, r: float) -> bool: return on and mate != null and mate.pos.distance_to(p) < r
func number() -> String: made += 1; return ("h" if host else "g") + str(made)

# ---------- getting to know each other
func r_hello(from: int, s: int, n: String) -> void:
	if not server or link: return
	if s != sig(): put(from, "no", ["הגרסאות שונות. צריך את אותה גרסה של המשחק בשני המחשבים"]); return
	link = from; other = neat(n); put(from, "welcome", [Config.name, G.state in ["play", "pause", "lobby"]]); note("%s מחובר" % other); G.sfx.play("pick")
func r_welcome(n: String, busy: bool) -> void:
	if server: return
	link = 1; other = neat(n); try_t = 0; note("מחוברים. המשחק של %s כבר רץ, מצטרפים בסיבוב הבא" % other if busy else "מחוברים. מחכים להתחלה אצל %s" % other)
func r_no(why: String) -> void: if not server: leave(); note(why.left(120))

# ---------- a match
## before the lobby: is this one played by two
func begin() -> void:
	over()
	if link and not server: leave()
	on = link != 0; host = on
func start() -> void: send("start", [{seed = G.seed_, sky = G.weather.kind, zone = G.zone, pl = G.pl, squad = G.squad, wait = G.wait}])
func r_start(d: Dictionary) -> void:
	if server: return
	over(); on = true; guest = true; G.lobby_with(d)
func r_fly() -> void: if guest and G.state == "lobby": G.fly(true)

func update(dt: float) -> void:
	if not on or mate == null: return
	me_t -= dt; snap_t -= dt; zone_t -= dt
	if me_t < 0: me_t = .033; me()
	if not host: return
	if snap_t < 0: snap_t = .05; snap()
	if zone_t < 0: zone_t = .5; zone(false)

func me() -> void:
	var P := G.P; var r := [] if P.ride.is_empty() else [float(P.ride.yaw), float(P.ride.lean), float(P.ride.v)]
	var f := (1 if P.crouch else 0) | (2 if P.down else 0) | (4 if G.vm.ads > .4 or G.t - P.loud < .8 else 0) | (8 if G.weather.torch.visible else 0) | (16 if P.zip else 0) | (32 if P.slide > 0 else 0)
	send("me", [G.plane.position if P.mode == "plane" else P.pos, P.vel if P.climb.is_empty() else Vector3.ZERO, P.yaw, P.pitch, MODES.find(P.mode), f, Guns.KINDS.find(P.slot().k), P.hp, P.armor, 1 - P.rl / Guns.GUNS[P.slot().k].rel if P.rl > 0 else 0.0, r], false)
	if host and mate.down: send("bleed", [mate.hp, mate.help, G.t - mate.aid_t < .3, G.bots.any(func(b): return b.help_to == mate and b.up())], false)
func r_me(p: Vector3, v: Vector3, y: float, pt: float, m: int, f: int, k: int, h: float, a: float, rl: float, r: Array) -> void: if on and mate and mate.alive and k >= 0 and k < Guns.KINDS.size(): mate.state(p, v, y, pt, MODES[posmod(m, MODES.size())], f, Guns.KINDS[k], h, a, rl, r)
func r_bleed(h: float, q: float, now: bool, come: bool) -> void:
	if not guest or not G.P.down: return
	G.P.hp = h; G.P.help = q; if now: G.P.aid_t = G.t
	mate.help_to = G.P if come else null      # only for the words on the screen

## the bots near the guest twenty times a second, the others twice
func snap() -> void:
	turn += 1; var b := StreamPeerBuffer.new(); b.put_u8(1); var n := 0
	for i in G.bots.size() - 1:
		var o := G.bots[i]
		if not o.alive or (turn + i) % (1 if o.pos.distance_squared_to(mate.pos) < 90000 or o.friend(mate) else 10): continue
		b.put_u8(i); b.put_u8(MODES.find(o.mode) | (8 if o.crouch else 0) | (16 if o.aim_ else 0) | (32 if G.t - o.spot_t < .6 else 0) | (64 if o.s.chute.visible else 0) | (128 if o.zip else 0))
		b.put_float(o.pos.x); b.put_float(o.pos.y); b.put_float(o.pos.z); b.put_8(clampi(roundi(o.vel.x * 6), -127, 127)); b.put_8(clampi(roundi(o.vel.z * 6), -127, 127)); b.put_u8(posmod(roundi(o.yaw / TAU * 256), 256)); b.put_8(clampi(roundi(o.pitch * 80), -127, 127)); b.put_u8(Guns.KINDS.find(o.k)); b.put_u8(clampi(ceili(o.hp), 0, 255)); b.put_u8(clampi(roundi(255 * (1 - o.rl / o.gun.rel)), 0, 255) if o.rl > 0 else 0); n += 1
		if n == 50: raw(link, b.data_array, false); b = StreamPeerBuffer.new(); b.put_u8(1); n = 0
	if n: raw(link, b.data_array, false)
func read(a: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new(); b.data_array = a; b.seek(1)
	while b.get_available_bytes() >= 21:
		var i := b.get_u8(); var f := b.get_u8(); var p := Vector3(b.get_float(), b.get_float(), b.get_float()); var v := Vector3(b.get_8() / 6.0, 0, b.get_8() / 6.0); var y := b.get_u8() * TAU / 256; var pt := b.get_8() / 80.0; var k := b.get_u8(); var h := b.get_u8(); var rl := b.get_u8() / 255.0
		if i < G.bots.size() - 1 and k < Guns.KINDS.size() and G.bots[i] is Puppet and G.bots[i].alive: (G.bots[i] as Puppet).bot_state(p, v, y, pt, MODES[f % 8 % MODES.size()], f, Guns.KINDS[k], h, rl)

func zone(sure: bool) -> void: if host: send("zone", [G.zone], sure)
func r_zone(z: Dictionary) -> void:
	if not guest: return
	var go: bool = G.zone.phase == "wait" and z.get("phase") == "move"; G.zone.merge(z, true)
	if go: G.alarm()
func r_supply(p: Vector3) -> void: if guest: G.supply_at(p)

# ---------- shots, hits, falling
## what flew from the other player's weapon
func r_shot(mz: Vector3, to: Array, k: int, quiet: bool) -> void: if mate and mate.alive and k >= 0 and k < Guns.KINDS.size(): mate.shot(mz, to, Guns.KINDS[k], quiet)
func r_bshot(i: int, mz: Vector3, q: Vector3, d: float, hit: bool, t: int) -> void:
	var b := who(i); var T := who(t)
	if guest and b is Puppet and T: b.loud = G.t; b.s.kick = 1; b.show_shot(mz, q, d, hit, T)
## true: the other computer takes care of it
func passed(a: Person, d: float, by: Person, gas: bool, head: bool) -> bool:
	if not on: return false
	if guest:
		if a == G.P: return G.P.down
		a.last_hit = G.t; send("hit", [id(a), d, id(by), head]); return true
	if a != mate or a.down: return false
	a.last_hit = G.t; a.by = by; send("hurt", [d, id(by), gas, head]); return true
func r_hit(a: int, d: float, by: int, head: bool) -> void: var x := who(a); if host and x: G.damage(x, d, who(by), false, head)
func r_hurt(d: float, by: int, gas: bool, head: bool) -> void: if guest: G.damage(G.P, d, who(by), gas, head)
## the guest has no health left: the host decides whether it is wounded or out
func r_zero(by: int, gas: bool, head: bool) -> void: if host and mate.alive and not mate.down: mate.hp = 0; G.drop_down(mate, who(by), gas, head)
func r_down(a: int, by: int) -> void: var x := who(a); if guest and x and x.alive: G.knock(x, who(by))
func r_kill(a: int, by: int, gas: bool, head: bool) -> void: var x := who(a); if guest and x and x.alive: G.kill(x, who(by), gas, head)
func r_up(a: int) -> void: var x := who(a); if guest and x: G.up_again(x)
func r_aid(a: int, s: float) -> void: var x := who(a); if host and x and x.alive and x.down: G.aid(x, minf(s, .3))
func r_giveup() -> void: if host and mate.alive and mate.down: G.kill(mate, mate.downer, false, false)
func r_back(a: int, p: Vector3) -> void: var x := who(a); if host and x and not x.alive: G.bring(x, p)
func r_again(a: int, p: Vector3) -> void:
	var x := who(a)
	if not guest or x == null or x.alive: return
	G.left += 1
	if x == G.P: G.back(p)
	else: (x as Bot).again(p)
func r_company() -> void: if host: G.company(mate)
func r_order() -> void: if host: G.order()
func r_words(s: String) -> void: G.big(s.left(40), 1.4)

# ---------- grenades: the thrower's computer knows where and when they go off
func r_lob(n: String, k: String, p: Vector3, v: Vector3, life: float, by: int, dm: float, shell: bool) -> void: if on and k in Gear.THROW: G.lob(k, p, v, life + 3, who(by), dm, shell, n)
func r_boom(n: String, k: String, p: Vector3, by: int, dm: float) -> void:
	if not on: return
	for e in G.nades.duplicate(): if e.get("id") == n: e.m.queue_free(); G.nades.erase(e)
	G.explode({m = Node3D.new(), p = p, by = who(by), d = dm, shell = false, k = k, ghost = true})

# ---------- cars and scooters
func vehicle(v: String) -> Game.Loot:
	for l in G.loot: if l.vid == v: return l
	return null
func r_mount(v: String, kind: String, n: int, p: Vector3) -> void:
	if not on or not kind in ["car", "ride"]: return
	if v.begins_with("n"): var k := int(v.substr(1)); G.ride_n.erase(k); G.ride_used[k] = true
	var l := vehicle(v)
	if l == null: l = G.add_loot(kind, p, {n = n}); l.vid = v
	mate.sit(l)
func r_unmount(v: String, p: Vector3, y: float, h: float) -> void: if on and mate.veh: mate.veh.vid = v; mate.get_off(p, y, h)
func r_put(v: String, kind: String, n: int, p: Vector3, y: float) -> void: if on and kind in ["car", "ride"] and vehicle(v) == null: G.add_loot(kind, p, {n = n, yaw = y}).vid = v
func r_blow(v: String) -> void: var l := vehicle(v); if on and l: G.take_loot(l)
