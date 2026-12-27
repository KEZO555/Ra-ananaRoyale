# the entrance halls: (1) a walking path from the pavement to the middle of the hall, for 1,500 random halls (what the bots use); (2) the player really walks through the door of 24 of them, with the keys only
import unreal, time, json, os, math, random
log = unreal.log_warning; st = {'w0': time.time()}; P = unreal.Vector; G = unreal.GameplayStatics; RO = os.environ['RR_SCRIPTS'] + '/../../'; ok = []
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C')
def check(name, good, info=''): ok.append(good); log('@@ %s %s %s' % ('PASS' if good else 'FAIL', name, info))
def blocker(w, p, l, tx, ty):   # what stands in the way, at the knee and at the chest
    r = max(math.hypot(tx - l.x, ty - l.y), 1); o = []
    for z in (-55, 20):
        t = unreal.SystemLibrary.sphere_trace_single(w, P(l.x, l.y, l.z + z), P(l.x + (tx - l.x) / r * 120, l.y + (ty - l.y) / r * 120, l.z + z), 30, unreal.TraceTypeQuery.TRACE_TYPE_QUERY1, False, [p], unreal.DrawDebugTrace.NONE, True); o.append(t and t.to_tuple()[9] and t.to_tuple()[9].get_actor_label())
    return o
def steps(w, p, c):
    p.set_editor_property('can_be_damaged', False); skip_jump(w); [x.destroy_actor() for x in G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC'))[2:]]; yield
    H = [(f + k, h) for f in ('m', 'c', '0', '1', '2', '3') for k, h in json.load(open(RO + 'data/lobbies-%s.json' % f)).items()]; random.seed(3); N = unreal.NavigationSystemV1; t0 = time.time(); bad = {}; n = 0
    for f, h in random.sample(H, 1500):
        o, m = h['out'], h['entry']; a = N.project_point_to_navigation(w, P(o[0] * 100, o[1] * 100, h['y'] * 100 - 30), None, None, P(150, 150, 150)); b = N.project_point_to_navigation(w, P(m[0] * 100, m[1] * 100, h['y'] * 100 + 10), None, None, P(60, 60, 60)); why = None; n += 1
        a, b = (x[-1] if isinstance(x, tuple) else x for x in (a, b))
        if not a or (a.x == 0 and a.y == 0): why = 'no walking map outside'
        elif not b or (b.x == 0 and b.y == 0): why = 'no walking map inside'
        else:
            q = N.find_path_to_location_synchronously(w, a, b)
            if not q or not q.is_valid() or q.is_partial(): why = 'no path'
            elif q.get_path_length() > 1500: why = 'long way round'
        if why: bad.setdefault(why, []).append(f)
        if n % 100 == 0:
            yield
            if time.time() - t0 > 40: break
    nb = sum(map(len, bad.values())); check('paths into halls', nb < .06 * n, '%d of %d without: %s' % (nb, n, {k: (len(v), v[:6]) for k, v in bad.items()}))
    # (3; about 1.6 percent are shut: an old garden wall or fence 1.5 m in front of the door) is every doorway open, wide and high enough: a body-wide ball from outside to inside at three heights, in all halls
    shut = []; m_ = 0
    for f, h in H:
        a, b = h['out'], h['entry']; m_ += 1
        for z in (75, 110, 150):
            t = unreal.SystemLibrary.sphere_trace_single(w, P(a[0] * 100, a[1] * 100, h['y'] * 100 + z), P(b[0] * 100, b[1] * 100, h['y'] * 100 + z), 36, unreal.TraceTypeQuery.TRACE_TYPE_QUERY1, False, [p], unreal.DrawDebugTrace.NONE, True)
            if t: k = t.to_tuple(); q = k[4]; shut.append((f, h['kind'], z, k[9].get_actor_label() if k[9] else None, [round(q.x - h['door'][0] * 100), round(q.y - h['door'][1] * 100)], h['n'])); break
        if m_ % 200 == 0: yield
    check('doorways open', len(shut) < .02 * m_, '%d of %d shut: %s' % (len(shut), m_, shut[:12]))
    miss = []; S = random.sample(H, 40)
    for f, h in S:
        d, nn = h['door'], h['n']; x, y = h['out'][0] * 100, h['out'][1] * 100; p.set_actor_location(P(x, y, max(gz(x, y), h['y'] * 100 + 60 if h['steps'] > 2 else -1e9) + 10), False, True); t = G.get_time_seconds(w); tx, ty = h['entry'][0] * 100, h['entry'][1] * 100; yield
        while G.get_time_seconds(w) - t < 1.2:
            l = p.get_actor_location(); r = math.hypot(tx - l.x, ty - l.y)
            if r > 25: p.add_movement_input(P((tx - l.x) / r, (ty - l.y) / r, 0), 1.0, False)
            c.set_control_rotation(unreal.Rotator(0, 0, math.degrees(math.atan2(ty - l.y, tx - l.x)))); yield
        l = p.get_actor_location(); dz = l.z - h['y'] * 100
        if math.hypot(tx - l.x, ty - l.y) > 70 or not 60 < dz < 130: miss.append((f, h['kind'], round(math.hypot(tx - l.x, ty - l.y)), round(dz), h['steps'], [round(v) for v in (l.x - d[0] * 100, l.y - d[1] * 100)], nn, blocker(w, p, l, tx, ty)))
    check('walks in through the door', len(miss) <= 2, '%d of %d failed %s' % (len(miss), len(S), miss)); log('@@ RESULT %d of %d passed' % (sum(ok), len(ok)))
def tick(dt):
    try:
        if time.time() - st['w0'] > 150: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world(); p = w and G.get_player_pawn(w, 0)
        if not p or st.get('end') or G.get_time_seconds(w) < 1: return
        if 'g' not in st: st['g'] = steps(w, p, G.get_player_controller(w, 0))
        next(st['g'])
    except StopIteration: st['end'] = 1; unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % str(e)[:500]); st['end'] = 1; unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
