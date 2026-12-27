# the player's own moves on the street by Beit Chabad: walk, sprint, crouch, aim, empty a magazine, reload, bandage, armour, a head shot, and a scoped shot at 120 m. Bots are taken away except one.
import unreal, time
log = unreal.log_warning; st = {'k': 0, 't': 0, 'w0': time.time(), 'n': 0}; P = unreal.Vector; G = unreal.GameplayStatics; ok = []
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C')
def check(name, good, info=''): ok.append(good); log('@@ %s %s %s' % ('PASS' if good else 'FAIL', name, info))
def steps(w, p, c):
    g = p.get_editor_property; s = p.set_editor_property; gun = lambda n: g('Current Weapon').get_editor_property(n); keys = lambda k: s('Press', k)
    speed = lambda: __import__("math").hypot(p.get_velocity().x, p.get_velocity().y); cam = p.get_component_by_class(unreal.CameraComponent)
    def go(sec, move=0, each=None):
        t = G.get_time_seconds(w)
        while G.get_time_seconds(w) - t < sec:
            if move: p.add_movement_input(p.get_actor_forward_vector(), 1.0, False)
            if each: each()
            yield
    p.set_editor_property('can_be_damaged', False); skip_jump(w); b = G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC')); foe = b[0]
    for x in b[1:]: x.destroy_actor()
    foe.get_controller().destroy_actor(); foe.set_actor_location(P(0, 0, 90000), False, True); foe.set_editor_property('can_be_damaged', True)
    yield from go(1.0); check('health 100', g('Max HP') == 100 and g('Current HP') == 100)
    home = p.get_actor_location(); back = lambda: p.set_actor_location(home, False, True)
    yield from go(.8, 1); v = speed(); check('walk 480', abs(v - 480) < 30, '%.0f' % v)
    back(); yield from go(.3); keys('LeftShift;W;'); yield from go(.9, 1); v = speed(); check('sprint 720', abs(v - 720) < 40, '%.0f' % v); keys(''); back(); yield from go(.5)
    z0 = cam.get_world_location().z; keys('C;'); yield; keys(''); yield from go(.6, 1); v = speed(); z1 = cam.get_world_location().z; check('crouch', p.get_editor_property('is_crouched') and abs(v - 240) < 30 and 30 < z0 - z1 < 80, 'speed %.0f, eyes %.0f lower' % (v, z0 - z1)); keys('C;'); yield; keys(''); yield from go(.5); check('stand up', not p.get_editor_property('is_crouched')); back()
    wp = V + 'Pickups/Weapons/BP_ShooterWeapon_'; p.call_method('Add Weapon Class', (bc(wp + 'Rifle'),)); yield from go(.4); check('rifle 30 + 60', gun('Current Bullets') == 30 and gun('Reserve') == 60, '%s %s' % (gun('Current Bullets'), gun('Reserve')))
    hip = g('Spread'); keys('RightMouseButton;'); yield from go(.5); check('aim', g('Ads') > .99 and cam.field_of_view < 60 and g('Spread') < .2 < 1 < hip, 'fov %.0f spread %.2f from %.2f' % (cam.field_of_view, g('Spread'), hip))
    pitch = p.get_control_rotation().pitch; top = [pitch]; p.call_method('Touch Shoot Start'); yield from go(1.2, 0, lambda: top.append(p.get_control_rotation().pitch)); p.call_method('Touch Shoot End'); shots = 30 - gun('Current Bullets'); check('fires and climbs', 10 <= shots <= 15 and max(top) - pitch > 1, '%d shots, up %.1f deg' % (shots, max(top) - pitch)); yield from go(.8); check('recoil comes back', p.get_control_rotation().pitch < max(top) - .5, '%.1f' % (p.get_control_rotation().pitch - pitch))
    keys('R;'); yield; keys(''); yield; n = gun('Current Bullets'); check('reloading', g('Reloading')); p.call_method('Touch Shoot Start'); yield from go(.6); check('no fire while reloading', gun('Current Bullets') == n); p.call_method('Touch Shoot End'); yield from go(2.0); check('reloaded', gun('Current Bullets') == 30 and gun('Reserve') == 60 - shots, '%s %s' % (gun('Current Bullets'), gun('Reserve')))
    g('Current Weapon').set_editor_property('Reserve', 0); p.call_method('Touch Shoot Start'); yield from go(3.4); p.call_method('Touch Shoot End'); check('runs dry', gun('Current Bullets') == 0 and not g('Reloading')); p.call_method('Take', (0,)); yield from go(2.8); check('ammunition fills it', gun('Current Bullets') == 30, '%s %s' % (gun('Current Bullets'), gun('Reserve')))
    s('can_be_damaged', True); foe2 = c; G.apply_damage(p, 20, foe2, foe2, None); yield; check('hurt', 88 < g('Current HP') < 94, '%s' % g('Current HP')); p.call_method('Take', (2,)); h = g('Current HP'); G.apply_damage(p, 20, foe2, foe2, None); yield; check('armour takes part', abs(h - g('Current HP') - 3.6) < .2 and 44 < g('Armor') < 45, 'lost %.1f armour %.1f' % (h - g('Current HP'), g('Armor')))
    p.call_method('Take', (1,)); keys('H;'); yield; keys(''); yield from go(3.3); check('bandage', g('Current HP') == 100 and g('Meds') == 0, '%s' % g('Current HP')); s('can_be_damaged', False)
    def target(m, up, sec):   # the bot m metres in front of the player, aimed at `up` cm above its middle
        l = p.get_actor_location(); eye = P(l.x, l.y, l.z + 65); m0 = __import__('math')
        for k in range(0 if m in st else 72):   # the first direction with nothing in the way; found once, or the flying bullet itself would count as an obstacle
            r = m0.radians(k * 5); q = P(l.x + m0.cos(r) * m * 100, l.y + m0.sin(r) * m * 100, 0); q.z = gz(q.x, q.y) - 15; free = all(unreal.SystemLibrary.line_trace_single(w, eye, P(q.x, q.y, q.z + h), unreal.TraceTypeQuery.TRACE_TYPE_QUERY1, False, [p, foe], unreal.DrawDebugTrace.NONE, True) is None for h in (-40, 0, 80))
            if free: break
        if m not in st: st[m] = q; log('@@ target at %d m, direction %d, free %s' % (m, k * 5, free))
        q = st[m]; foe.set_actor_location(q, False, True); foe.get_component_by_class(unreal.CharacterMovementComponent).set_movement_mode(unreal.MovementMode.MOVE_NONE)
        yield from go(sec, 0, lambda: c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(cam.get_world_location(), foe.get_actor_location() + P(0, 0, up))))
    foe.set_editor_property('Current HP', 100.0); keys('RightMouseButton;'); yield from target(20, 0, .6); a = foe.get_editor_property('Current HP'); p.call_method('Touch Shoot Start'); yield; p.call_method('Touch Shoot End'); yield from target(20, 0, .4); d = a - foe.get_editor_property('Current HP'); check('body hit 27', d > 0 and d % 27 == 0, '%.0f' % d); check('hit marker', g('HitAt') > 0 and not g('HitHead'))
    foe.set_editor_property('Current HP', 100.0); yield from target(20, 74, .4); p.call_method('Touch Shoot Start'); yield; p.call_method('Touch Shoot End'); yield from target(20, 74, .4); d = 100 - foe.get_editor_property('Current HP'); check('head hit 54', d > 0 and d % 54 == 0 and g('HitHead'), '%.0f' % d)
    keys(''); p.call_method('Add Weapon Class', (bc('/Game/Raanana/BP_RaananaWeapon_Sniper'),)); yield from go(.5); check('sniper in hand', gun('Kind') == 2, '%s' % gun('Kind')); foe.set_editor_property('Current HP', 100.0); keys('RightMouseButton;'); yield from target(60, 74, .9); check('scope', cam.field_of_view < 17, '%.0f' % cam.field_of_view)
    p.call_method('Touch Shoot Start'); yield; p.call_method('Touch Shoot End'); yield from target(60, 74, .5); check('sniper head shot kills', foe.actor_has_tag('Dead') and g('Kills') == 1, 'hp %s kills %s' % (foe.get_editor_property('Current HP'), g('Kills')))
    keys('One;'); yield; keys(''); yield from go(.3); check('key 1 brings the rifle', gun('Kind') == 0); log('@@ RESULT %d of %d passed' % (sum(ok), len(ok)))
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
