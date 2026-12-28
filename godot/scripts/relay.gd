class_name Relay
extends RefCounted
## The way between two homes: both computers call the room server (server/worker.js) and it passes everything on.
## Has the few functions of ENetMultiplayerPeer that Net uses, so Net does not care which of the two it holds.
## Packets of one moment travel in one message: [length, bytes] again and again. A packet of nine bytes that starts with 9 or 10 is ours: 9 = are you there, 10 = yes.
signal peer_connected(id: int)
signal peer_disconnected(id: int)
const GAP := .033              # seconds between messages: thirty a second at most
const NO_ROOM := 4404          # what the server closes with
const FULL := 4409
const QUIET := 15.0            # nothing heard for so long: gone
var ws := WebSocketPeer.new()
var server := false
var code := ""                 # the room, known when the server has answered
var why := 0                   # the number the server closed with
var other := 0                 # the one on the other side: 1 the host, 2 the guest
var state := MultiplayerPeer.CONNECTION_CONNECTING
var transfer_mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var delay := 0.0               # there and back, in milliseconds
var sent := 0
var box: Array[PackedByteArray] = []
var out := PackedByteArray()
var last := Time.get_ticks_msec()
var flush_t := 0.0
var ask_t := 0.0
var quiet := 0.0               # since the server was heard, and since the other one was
var mute := 0.0
func pop_sent() -> int: var n := sent; sent = 0; return n
func start(url: String, room := "") -> int:
	server = room == ""; code = room; ws.inbound_buffer_size = 1 << 20; ws.outbound_buffer_size = 1 << 20; ws.max_queued_packets = 4096
	return ws.connect_to_url(url.trim_suffix("/") + ("/open" if server else "/join/" + room))
func get_connection_status() -> int: return state
func get_available_packet_count() -> int: return box.size()
func get_packet_peer() -> int: return 1 if not server else 2
func get_packet() -> PackedByteArray: return box.pop_front()
func set_target_peer(_id: int) -> void: pass
func put_packet(b: PackedByteArray) -> void:
	if other == 0: return
	if transfer_mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE and ws.get_current_outbound_buffered_amount() + out.size() > 24000: return      # a slow line: old places are worth nothing
	var n := out.size(); out.resize(n + 4); out.encode_u32(n, b.size()); out.append_array(b)
	if out.size() > 32000: flush()
func flush() -> void:
	flush_t = GAP
	if out.is_empty(): return
	sent += out.size(); ws.send(out, WebSocketPeer.WRITE_MODE_BINARY); out = PackedByteArray()
func close() -> void:
	if state == MultiplayerPeer.CONNECTION_CONNECTED: flush()
	other = 0; ws.close(1000); ws.poll(); state = MultiplayerPeer.CONNECTION_DISCONNECTED
func meet() -> void: other = 2 if server else 1; mute = 0; ask_t = 0; delay = 0; ws.set_no_delay(true); peer_connected.emit(other)
func part() -> void:
	if other == 0: return
	var i := other; other = 0; out = PackedByteArray(); peer_disconnected.emit(i)
func own(k: int, at: int) -> void: var b := PackedByteArray(); b.resize(9); b[0] = k; b.encode_s64(1, at); put_packet(b)
func poll() -> void:
	if state == MultiplayerPeer.CONNECTION_DISCONNECTED: return
	var now := Time.get_ticks_msec(); var dt := minf((now - last) / 1000.0, .25); last = now; ws.poll()
	while ws.get_available_packet_count() > 0:
		var b := ws.get_packet(); quiet = 0
		if ws.was_string_packet():
			var s := b.get_string_from_utf8()
			if s == "+": state = MultiplayerPeer.CONNECTION_CONNECTED; meet()
			elif s == "-": part()
			elif server and s.length() == 6 and s.is_valid_int(): code = s; state = MultiplayerPeer.CONNECTION_CONNECTED
			continue
		mute = 0; var at := 0
		while at + 4 <= b.size():
			var n := b.decode_u32(at); at += 4
			if n == 0 or at + n > b.size(): break
			var p := b.slice(at, at + n); at += n
			if n == 9 and p[0] == 9: own(10, p.decode_s64(1))
			elif n == 9 and p[0] == 10: var d := float(now - p.decode_s64(1)); delay = d if delay == 0 else lerpf(delay, d, .3)
			else: box.append(p)
	if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED: why = ws.get_close_code(); state = MultiplayerPeer.CONNECTION_DISCONNECTED; part(); return
	if state != MultiplayerPeer.CONNECTION_CONNECTED: return
	quiet += dt; mute += dt; ask_t -= dt; flush_t -= dt
	if ask_t < 0:
		ask_t = 2 if other else 10
		if other: own(9, now)
		ws.send_text("p")      # the server answers by itself; keeps an empty room open
	if server and other and mute > QUIET: part()
	if quiet > 25 or (not server and mute > QUIET): ws.close(1000); state = MultiplayerPeer.CONNECTION_DISCONNECTED; part(); return
	if flush_t <= 0: flush()
