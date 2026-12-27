# not a test: keeps the places of data/loot-candidates.json (tools/loot_spots.py) that a walker can reach from the nearest street -> data/loot-spots.json [[x, y, z] cm]. Needs play mode: the walking map is not there in a plain script run,
# and project_point_to_navigation says yes to everything. Control: the same check on the middles of buildings must fail. Run after a new walking map or city.
import json, os, time, unreal
log = unreal.log_warning; N = unreal.NavigationSystemV1; P = unreal.Vector; st = {'w0': time.time(), 'i': 0, 'ok': [], 'bad': 0, 'mid': 0}; R = os.environ['RR_SCRIPTS'] + '/../../data/'
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
C = json.load(open(R + 'loot-candidates.json')); M = [b['p'] for b in json.load(open(R + 'map-city.json', encoding='utf8'))['b'][::12]]
def walk(w, x, z, a, b):
    x, z, a, b = x * 100, z * 100, a * 100, b * 100; t = N.find_path_to_location_synchronously(w, P(a, b, ground.z(a, b)), P(x, z, ground.z(x, z)))
    if not t or not t.is_valid() or t.is_partial(): return None
    e = list(t.get_editor_property('path_points')); return e[-1] if e and abs(e[-1].x - x) + abs(e[-1].y - z) < 150 else None
def tick(dt):
    try:
        w = ues.get_game_world()
        if time.time() - st['w0'] > 150: log('@@ RESULT timeout at %d' % st['i']); unreal.SystemLibrary.quit_editor(); return
        if not w or unreal.GameplayStatics.get_time_seconds(w) < 1.5: return
        for c in C[st['i']:st['i'] + 400]: q = walk(w, *c); q and st['ok'].append([round(q.x), round(q.y), round(q.z)])
        st['i'] += 400
        if st['i'] >= len(C):
            n = 0
            for p in M: x = sum(a[0] for a in p) / len(p); z = sum(a[1] for a in p) / len(p); c = min(C, key=lambda c: (c[0] - x) ** 2 + (c[1] - z) ** 2); n += bool(walk(w, x, z, c[2], c[3]))
            log('@@ RESULT %d of %d places can be reached; control: %d of %d building middles' % (len(st['ok']), len(C), n, len(M)))
            if len(st['ok']) > 1500 and n < len(M) * .1: json.dump(st['ok'], open(R + 'loot-spots.json', 'w')); log('@@ written')
            unreal.SystemLibrary.quit_editor(); st['i'] = -10 ** 9
    except Exception as e: log('@@ EXC %s' % str(e)[:300]); unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
