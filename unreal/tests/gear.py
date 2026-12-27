# pictures (RR_DRAW=-RenderOffscreen; look_gear_*): the weapon choice in the lobby, every weapon with all its extras from the hip and aimed, the upgrade bench. Not a test.
import unreal, time, json, os, math
log = unreal.log_warning; st = {'w0': time.time()}; P = unreal.Vector; G = unreal.GameplayStatics; RO = os.environ['RR_SCRIPTS'] + '/../../'
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C'); O = '/Game/Raanana/BP_Raanana'
def steps(w, p, c):
    s = p.set_editor_property; g = p.get_editor_property
    def go(sec, each=None):
        t = G.get_time_seconds(w)
        while G.get_time_seconds(w) - t < sec:
            if each: each()
            yield
    def shot(n): unreal.SystemLibrary.execute_console_command(w, 'Shot showui filename=look_gear_' + n); log('@@ shot ' + n); yield; yield
    def press(k): s('Press', k + ';'); yield; s('Press', ''); yield
    s('can_be_damaged', False); yield from go(2); yield from shot('lobby'); skip_jump(w); [x.destroy_actor() for x in G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC'))[2:]]; yield from go(1)
    f = p.get_actor_forward_vector(); face = lambda: c.set_control_rotation(unreal.MathLibrary.make_rot_from_x(P(f.x, f.y, .03)))
    for n, k in ((V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle', 'rifle'), (O + 'Weapon_Smg', 'smg'), (O + 'Weapon_Shotgun', 'shotgun'), (O + 'Weapon_Lmg', 'lmg'), (O + 'Weapon_Dmr', 'dmr'), (V + 'Pickups/Weapons/BP_ShooterWeapon_Pistol', 'pistol'), (O + 'Weapon_Sniper', 'sniper')):
        s('Press', ''); p.call_method('Take Gun', (bc(n), 4)); yield from go(1.0, face); yield from shot(k); s('Press', 'RightMouseButton;'); yield from go(.7, face); yield from shot(k + '_aim')
        if k == 'lmg': s('Press', ''); p.call_method('Touch Shoot Start'); yield from go(.3, face); yield from shot('fire'); p.call_method('Touch Shoot End')
    s('Press', ''); h = [h for q in ('m', 'c') for h in json.load(open(RO + 'data/lobbies-%s.json' % q)).values() if h['bench']][1]; b, m = h['bench'], h['mid']; dx, dy = m[0] - b[0], m[1] - b[1]; r = math.hypot(dx, dy)
    p.call_method('Take Gun', (bc(O + 'Weapon_Smg'), 0)); s('Cash', 700); p.set_actor_location(P(b[0] * 100 + dx / r * 150, b[1] * 100 + dy / r * 150, h['y'] * 100 + 100), False, True); yield from go(1.6, lambda: c.set_control_rotation(unreal.MathLibrary.make_rot_from_x(P(-dx, -dy, -.35)))); yield from shot('bench'); yield from press('Open'); yield from go(.3); yield from shot('shop')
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
