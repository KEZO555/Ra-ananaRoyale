# pictures of the city (RR_DRAW=-RenderOffscreen; look_tour_*): streets, an entrance from outside, halls of every kind from inside, a bench. Not a test. RR_TOUR = which (default all)
import unreal, time, json, os, math
log = unreal.log_warning; st = {'w0': time.time()}; P = unreal.Vector; G = unreal.GameplayStatics; RO = os.environ['RR_SCRIPTS'] + '/../../'
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C')
def steps(w, p, c):
    def go(sec, each=None):
        t = G.get_time_seconds(w)
        while G.get_time_seconds(w) - t < sec:
            if each: each()
            yield
    p.set_editor_property('can_be_damaged', False); skip_jump(w); [x.destroy_actor() for x in G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC'))[2:]]; [z.destroy_actor() for z in G.get_all_actors_of_class(w, bc('/Game/Raanana/BP_RaananaZone'))] if 0 else None
    p.call_method('Add Weapon Class', (bc(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle'),)); H = [h for f in ('m', 'c', '0', '1', '2', '3') for h in json.load(open(RO + 'data/lobbies-%s.json' % f)).values()]
    def at(x, y, z, tx, ty, tz, n, sec=1.6):
        p.get_component_by_class(unreal.CharacterMovementComponent).set_movement_mode(unreal.MovementMode.MOVE_NONE); p.set_actor_location(P(x, y, z + 35), False, True); yield from go(sec, lambda: c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(P(x, y, z + 100), P(tx, ty, tz)))); unreal.SystemLibrary.execute_console_command(w, 'Shot showui filename=look_tour_' + n); yield; yield; log('@@ shot ' + n)
    o = p.get_actor_location(); f = p.get_actor_forward_vector()
    for n, (x, y, tx, ty) in (('street1', (25500, 25500, 34000, 21500)), ('street2', (53225, 31000, 60000, 33000)), ('street3', (-54055, 3000, -45000, 6000))): yield from at(x, y, ground.z(x, y) + 60, tx, ty, ground.z(tx, ty) + 500, n, 2.5)
    for kind in ('flats', 'house', 'shop', 'public'):
        K = [h for h in H if h['kind'] == kind and h['w'] > 4]; K = K[len(K) // 3], K[2 * len(K) // 3]
        for i, h in enumerate(K):
            d, m, nn = h['door'], h['mid'], h['n']; z = h['y'] * 100; x, y = (d[0] + nn[0] * 6.5) * 100, (d[1] + nn[1] * 6.5) * 100
            if i == 0: yield from at(x, y, ground.z(x, y) + 60, d[0] * 100, d[1] * 100, z + 170, kind + '_out')
            b = h['chest']; yield from at(d[0] * 100 - nn[0] * 45, d[1] * 100 - nn[1] * 45, z + 62, (b[0] + m[0]) * 50, (b[1] + m[1]) * 50, z + 110, kind + '_in%d' % i)
    h = next(h for h in H if h['bench'] and h['kind'] == 'flats' and h['w'] > 4); b, m = h['bench'], h['mid']; yield from at(m[0] * 100, m[1] * 100, h['y'] * 100 + 62, b[0] * 100, b[1] * 100, h['y'] * 100 + 110, 'bench')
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
