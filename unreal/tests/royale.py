# finding weapons, chests, slide, climbing, grenade, map and mark, neighbourhoods, quality of a weapon, the kill list, supply drop
import json, math, os, random, time, unreal
log = unreal.log_warning; st = {'w0': time.time()}; P = unreal.Vector; G = unreal.GameplayStatics; ok = []; R = os.environ['RR_SCRIPTS'] + '/../../data/'
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C'); N = unreal.NavigationSystemV1
def check(name, good, info=''): ok.append(bool(good)); log('@@ %s %s %s' % ('PASS' if good else 'FAIL', name, info))
def steps(w, p, c):
    g = p.get_editor_property; s = p.set_editor_property; keys = lambda k: s('Press', k); cam = p.get_component_by_class(unreal.CameraComponent); all_ = lambda n: G.get_all_actors_of_class(w, bc('/Game/Raanana/BP_Raanana' + n))
    def go(sec, each=None):
        t = G.get_time_seconds(w)
        while G.get_time_seconds(w) - t < sec:
            if each: each()
            yield
    def tap(k): keys(k); yield; keys(''); yield
    move = lambda: p.add_movement_input(p.get_actor_forward_vector(), 1.0, False); s('can_be_damaged', False); check('lobby shows the map', g('MapOpen')); skip_jump(w); yield; check('map closes', not g('MapOpen'))
    bots = G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC')); foe = bots[0]; [b.destroy_actor() for b in bots[1:]]; foe.get_controller().destroy_actor(); foe.set_actor_location(P(0, 0, 90000), False, True); home = p.get_actor_location(); back = lambda: p.set_actor_location(home, False, True)
    # how far is a weapon, on foot, from anywhere among the houses
    random.seed(3); C = random.sample([b['p'] for b in json.load(open(R + 'map-city.json', encoding='utf8'))['b']], 15); far = []; many = []
    for q in C:
        x, z = q[0][0] * 100 + 500, q[0][1] * 100 + 500; p.set_actor_location(P(x, z, gz(x, z)), False, True); yield from go(1.0); l = p.get_actor_location(); best = 999
        G_ = sorted(all_('Gun') + all_('Chest'), key=lambda a: a.get_distance_to(p)); many.append(len(G_))
        best = G_[0].get_distance_to(p) / 100 if G_ else 999; far.append(best)
    far.sort(); check('a weapon or chest nearby everywhere', far[-1] < 60 and far[7] < 30, 'metres %s, around %s' % ([round(v) for v in far], many)); back(); yield from go(1.2)
    stash = all_('Stash')[0]; yield from go(1.5); t_ = min(x.get_distance_to(p) for x in all_('Gun') + all_('Chest')); check('the arrow points at the nearest one', abs(stash.get_editor_property('NearD') - t_) < 200, 'arrow %.0f m, really %.0f m' % (stash.get_editor_property('NearD') / 100, t_ / 100))
    a = sorted(all_('Gun'), key=lambda a: a.get_distance_to(p))[0]; k, t = a.get_editor_property('Kind'), a.get_editor_property('Tier'); q = a.get_actor_location(); p.set_actor_location(P(q.x, q.y, gz(q.x, q.y)), False, True); yield from go(.4); gun = g('Current Weapon'); check('walking over a weapon takes it', gun and gun.get_editor_property('Kind') == k and gun.get_editor_property('Tier') == t, 'kind %d quality %d' % (k, t))
    p.call_method('Take Gun', (bc(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle'), 1)); p.call_method('Take Gun', (bc(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle'), 4)); p.call_method('Take Gun', (bc(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle'), 2)); r = [x for x in g('Owned Weapons') if x.get_editor_property('Kind') == 0]; check('the better one stays', len(r) == 1 and r[0].get_editor_property('Tier') == 4)
    a = sorted(all_('Chest'), key=lambda a: a.get_distance_to(p))[0]; q = a.get_actor_location(); p.set_actor_location(P(q.x + 150, q.y, gz(q.x + 150, q.y)), False, True); yield from go(.3); n = len(all_('Gun')); m = len(all_('Chest')); near = G.get_time_seconds(w) - g('ChestAt') < .2; yield from tap('E;'); yield from go(.2); check('E opens a chest', near and a not in all_('Chest'), 'weapons %d -> %d' % (n, len(all_('Gun'))))
    back(); yield from go(.4); keys('LeftShift;W;'); yield from go(.8, move); keys('LeftShift;W;C;'); yield; keys('LeftShift;W;'); v = 0
    top = [0]; yield from go(.35, lambda: top.append(math.hypot(p.get_velocity().x, p.get_velocity().y))); low = g('bIsCrouched'); check('slide', max(top) > 850 and low, '%.0f cm/s crouched %s' % (max(top), low)); keys(''); yield from go(.9)
    back(); yield from go(.4); f = p.get_actor_forward_vector(); l = p.get_actor_location(); b = all_('Gun')[0]; b.get_component_by_class(unreal.StaticMeshComponent); b.static_mesh_component.set_static_mesh(unreal.load_asset('/Engine/BasicShapes/Cube')); [x.set_collision_profile_name('NoCollision') for x in b.get_components_by_class(unreal.StaticMeshComponent)]      # any actor will do as a wall
    b.set_actor_location(P(l.x + f.x * 130, l.y + f.y * 130, l.z - 96 + 75), False, True); b.set_actor_rotation(unreal.Rotator(0, 0, 0), True); b.set_actor_scale3d(P(1, 1, 1.5)); b.static_mesh_component.set_collision_profile_name('BlockAll'); yield; z0 = p.get_actor_location().z; yield from tap('SpaceBar;'); yield from go(.8); check('climbs a 1.5 m wall', p.get_actor_location().z > z0 + 120, 'up %.0f cm' % (p.get_actor_location().z - z0)); b.destroy_actor()
    back(); yield from go(.6); p.call_method('Take', (3,)); l = p.get_actor_location(); st['f'] = f; q = P(l.x + f.x * 1500, l.y + f.y * 1500, 0); q.z = gz(q.x, q.y) - 15; foe.set_actor_location(q, False, True); foe.get_component_by_class(unreal.CharacterMovementComponent).set_movement_mode(unreal.MovementMode.MOVE_NONE); foe.set_editor_property('Current HP', 90.0)
    c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(cam.get_world_location(), q)); yield; yield; yield from tap('G;'); yield from go(1.6); check('grenade kills, counts and is listed', g('Nades') == 1 and foe.actor_has_tag('Dead') and g('Kills') == 1 and list(g('FeedK')) == [6] and list(g('FeedA')) == [0], 'left %s hp %s kills %s list %s %s' % (g('Nades'), foe.get_editor_property('Current HP'), g('Kills'), list(g('FeedA')), list(g('FeedK')))); check('damage counted', g('Dealt') > 80, '%.0f' % g('Dealt'))
    yield from tap('M;'); mapped = g('MapOpen'); yield from tap('MiddleMouseButton;'); check('mark on the map', mapped and g('Marked') and abs(g('Mark').x - p.get_actor_location().x) < 3000, '%s %s' % (g('Mark'), p.get_actor_location())); yield from tap('M;'); check('map closed again', not g('MapOpen'))
    z = all_('Zone')[0]; n = len([x for x in all_('Chest') if x.get_editor_property('Rich')]); z.set_editor_property('Phase', 1); yield from go(1); R_ = [x for x in all_('Chest') if x.get_editor_property('Rich')]; check('supply drop in the air', n == 0 and len(R_) == 1 and R_[0].get_editor_property('Fall')); G.set_global_time_dilation(w, 8); yield from go(26); G.set_global_time_dilation(w, 1); check('and lands', R_[0].get_editor_property('Ready') and abs(R_[0].get_actor_location().z - ground.z(R_[0].get_actor_location().x, R_[0].get_actor_location().y)) < 3000, '%.0f' % R_[0].get_actor_location().z)
    log('@@ RESULT %d of %d passed' % (sum(ok), len(ok)))
def tick(dt):
    try:
        if time.time() - st['w0'] > 120: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world(); p = w and G.get_player_pawn(w, 0)
        if not p or st.get('end') or G.get_time_seconds(w) < 1: return
        if 'g' not in st: st['g'] = steps(w, p, G.get_player_controller(w, 0))
        next(st['g'])
    except StopIteration: st['end'] = 1; unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % str(e)[:500]); st['end'] = 1; unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
