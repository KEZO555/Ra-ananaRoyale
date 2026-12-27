# pictures (run with RR_DRAW=-RenderOffscreen; Saved/Screenshots/WindowsEditor/look_*.png): every weapon from the hip and aimed, reload, hurt. Not a test. # by Beit Chabad: walk, sprint, crouch, aim, empty a magazine, reload, bandage, armour, a head shot, and a scoped shot at 120 m. Bots are taken away except one.
import unreal, time
log = unreal.log_warning; st = {'k': 0, 't': 0, 'w0': time.time(), 'n': 0}; P = unreal.Vector; G = unreal.GameplayStatics; ok = []
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C')
def check(name, good, info=''): ok.append(good); log('@@ %s %s %s' % ('PASS' if good else 'FAIL', name, info))
def steps(w, p, c):
    g = p.get_editor_property; s = p.set_editor_property; keys = lambda k: s('Press', k); cam = p.get_component_by_class(unreal.CameraComponent)
    def go(sec, each=None):
        t = G.get_time_seconds(w)
        while G.get_time_seconds(w) - t < sec:
            if each: each()
            yield
    def shot(n): unreal.SystemLibrary.execute_console_command(w, 'Shot showui filename=look_%s' % n); log('@@ shot ' + n); yield; yield
    s('can_be_damaged', False); skip_jump(w); b = G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC')); yield from go(3)
    foe = b[0]; [x.destroy_actor() for x in b[1:]]; foe.get_controller().destroy_actor(); f = p.get_actor_forward_vector(); l = p.get_actor_location(); q = P(l.x + f.x * 1500, l.y + f.y * 1500, 0); q.z = gz(q.x, q.y) - 15; foe.set_actor_location(q, False, True); foe.set_editor_property('Current HP', 100000.0)
    aim = lambda: c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(cam.get_world_location(), foe.get_actor_location() + P(0, 0, 40)))
    yield from go(.5, aim); yield from shot('empty'); wp = V + 'Pickups/Weapons/BP_ShooterWeapon_'
    for n, k in ((wp + 'Rifle', 'rifle'), (wp + 'Pistol', 'pistol'), ('/Game/Raanana/BP_RaananaWeapon_Sniper', 'sniper'), (wp + 'GrenadeLauncher', 'launcher')):
        keys(''); p.call_method('Add Weapon Class', (bc(n),)); yield from go(1.2, aim); yield from shot(k); keys('RightMouseButton;'); yield from go(.8, aim); yield from shot(k + '_aim')
        if k == 'rifle':
            p.call_method('Touch Shoot Start'); yield from go(.25, aim); yield from shot('fire'); p.call_method('Touch Shoot End'); keys('R;'); yield; keys(''); yield from go(1.0, aim); yield from shot('reload'); yield from go(1.6)
            foe.set_actor_location(P(q.x - f.y * 1500, q.y + f.x * 1500, q.z), False, True); s('HurtFrom', foe.get_actor_location()) if 0 else None; s('can_be_damaged', True); G.apply_damage(p, 180, c, foe, None); s('can_be_damaged', False); p.call_method('Take', (1,)); p.call_method('Take', (2,)); foe.set_actor_location(q, False, True); yield; yield from shot('hurt')
    for n, k in (('Smg', 'smg'), ('Shotgun', 'shotgun')):
        keys(''); p.call_method('Take Gun', (bc('/Game/Raanana/BP_RaananaWeapon_' + n), 3)); yield from go(1.2, aim); yield from shot(k); keys('RightMouseButton;'); yield from go(.8, aim); yield from shot(k + '_aim')
    keys('')
    for n, up in (('Gun', 60), ('Chest', 40), ('Loot', 10)):
        x = sorted((a for a in G.get_all_actors_of_class(w, bc('/Game/Raanana/BP_Raanana' + n)) if n != 'Loot' or a.get_editor_property('Kind') == 3), key=lambda a: a.get_distance_to(p))
        if not x: log('@@ no ' + n); continue
        o = x[0].get_actor_location(); log('@@ %s %d around, nearest %.0f m' % (n, len(x), x[0].get_distance_to(p) / 100)); eye = P(o.x + 240, o.y + 90, gz(o.x + 240, o.y + 90)); p.set_actor_location(eye, False, True); yield from go(1.0, lambda: c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(cam.get_world_location(), o + P(0, 0, up)))); yield from shot('ground_' + n)
    keys('M;'); yield; keys(''); p.call_method('Set Mark', (P(-40000, -30000, 0),)); yield from go(.4); yield from shot('map'); keys('M;'); yield; keys(''); yield from go(.4)
    yield from go(1)
def tick(dt):
    try:
        if time.time() - st['w0'] > 110: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world(); p = w and G.get_player_pawn(w, 0)
        if not p or st.get('end'): return
        if G.get_time_seconds(w) < 1: return
        if 'g' not in st: st['g'] = steps(w, p, G.get_player_controller(w, 0))
        next(st['g'])
    except StopIteration: st['end'] = 1; unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % str(e)[:500]); st['end'] = 1; unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
