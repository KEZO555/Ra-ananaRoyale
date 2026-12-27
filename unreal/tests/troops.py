# pictures of the soldiers in the game: standing, running, falling (RR_DRAW=-RenderOffscreen; look_troops, look_close, look_run, look_down), and where their feet and hands are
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
    f, r, l = p.get_actor_forward_vector(), p.get_actor_right_vector(), p.get_actor_location(); men = []; seen = {}; [x.destroy_actor() for x in b[16:]]
    for x in b[:16]:
        k = x.mesh.get_skeletal_mesh_asset().get_name(), x.get_editor_property('Weapon').get_editor_property('Kind') == 1
        if k[0] not in seen and len(men) < 4: seen[k[0]] = 1; men.append(x)
        else: x.set_actor_location(P(0, 0, 90000), False, True)
    W_ = lambda n: log('@@ step %s %s' % (n, [str(x.get_editor_property('Weapon'))[-40:-20] for x in men])); W_('start')
    log('@@ bodies %s' % list(seen)); back = f * -1; yaw = unreal.MathLibrary.conv_vector_to_rotator(back).yaw
    for k, x in enumerate(men):
        x.get_controller().get_component_by_class(unreal.BrainComponent).stop_logic('picture'); W_('stop'); q = l + f * 330 + r * (k * 95 - 142); q.z = gz(q.x, q.y) + 0; x.set_actor_location_and_rotation(q, unreal.Rotator(0, 0, yaw), False, True); W_('move')
    ws = [x.get_editor_property('Weapon') for x in men]; log('@@ weapons A %s hp %s' % ([w3 and w3.get_name() for w3 in ws], [x.get_editor_property('Current HP') for x in men])); yield; log('@@ weapons B %s' % [str(x.get_editor_property('Weapon'))[:60] for x in men])
    look = lambda d, z: c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(cam.get_world_location(), l + f * 330 + r * d + P(0, 0, z)))
    yield from go(1.2, lambda: look(0, -10))
    for x in men:
        m = x.mesh; j = lambda n: m.get_socket_location(n); fl = x.get_actor_location().z - x.capsule_component.get_scaled_capsule_half_height(); w3 = x.get_editor_property('Weapon'); log('@@ %s feet %.0f %.0f head %.0f hand %.0f grip-hand %.0f kind %s' % (m.get_skeletal_mesh_asset().get_name(), j('Bip01-L-Foot').z - fl, j('Bip01-R-Foot').z - fl, j('Bip01-Head').z - fl, j('Bip01-R-Hand').z - fl, (j('HandGrip_R') - j('Bip01-R-Hand')).length(), w3.get_editor_property('Kind')))
    for x in men:
        g3 = x.get_editor_property('Weapon'); v = g3.get_editor_property('TP_Weapon').get_right_vector() if hasattr(g3, 'x') else None; m = x.mesh; d = m.get_socket_location('Bip01-R-Hand') - m.get_socket_location('Bip01-R-UpperArm'); y = lambda v: (unreal.MathLibrary.conv_vector_to_rotator(v).yaw - x.get_actor_rotation().yaw + 180) % 360 - 180
        log('@@ kind %s capsule %.1f mesh z %.1f toe %.1f arm yaw %.0f grip axes yaw %s' % (g3.get_editor_property('Kind'), x.capsule_component.get_scaled_capsule_half_height(), m.relative_location.z, m.get_socket_location('Bip01-L-Toe0').z - x.get_actor_location().z + x.capsule_component.get_scaled_capsule_half_height(), y(d), [round(y(f3(m.get_socket_transform('HandGrip_R', unreal.RelativeTransformSpace.RTS_WORLD).rotation.rotator()))) for f3 in (unreal.MathLibrary.get_forward_vector, unreal.MathLibrary.get_right_vector)]))
    yield from shot('troops'); p.set_actor_location(l + f * 170 - r * 60, False, True); yield from go(.5, lambda: look(-60, 25)); yield from shot('close'); p.set_actor_location(l, False, True)
    for x in men: x.set_actor_rotation(unreal.Rotator(0, 0, unreal.MathLibrary.conv_vector_to_rotator(r).yaw), True)
    for k, x in enumerate(men): q = l + f * (300 + 110 * k) - r * 330; q.z = gz(q.x, q.y); x.set_actor_location(q, False, True)
    def run():
        look(0, 0); [x.add_movement_input(r, 1.0, True) for x in men]
    yield from go(.75, run); yield from shot('run'); log('@@ running %.0f cm/s, feet %s' % (men[0].get_velocity().length(), [round(men[0].mesh.get_socket_location(n).z - gz(men[0].get_actor_location().x, men[0].get_actor_location().y) + 98) for n in ('Bip01-L-Foot', 'Bip01-R-Foot')]))
    for x in men[:3]: G.apply_damage(x, 1000.0, c, p, unreal.DamageType)
    yield from go(2.2, lambda: look(0, -60)); yield from shot('down'); yield from go(1)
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
