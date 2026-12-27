# frame time in a firefight (RR_DRAW=-RenderOffscreen): 12 bots with rifles are put 15-35 m around the player on open ground and everybody shoots for 15 s, compared with the same place without bots
import unreal, time, math
log = unreal.log_warning; st = {'w0': time.time(), 'k': 0, 'd': []}; P = unreal.Vector; G = unreal.GameplayStatics
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C')
def med(n): d = sorted(st['d']); log('@@ %s: frames %d, median %.1f ms, slowest 5 percent %.1f ms, worst %.1f ms' % (n, len(d), d[len(d) // 2] * 1000, d[int(len(d) * .95)] * 1000, d[-1] * 1000)) if d else 0; st['d'] = []
def tick(dt):
    try:
        if time.time() - st['w0'] > 110: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world(); p = w and G.get_player_pawn(w, 0)
        if not p: return
        t = G.get_time_seconds(w); c = G.get_player_controller(w, 0); B = G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC'))
        if st['k'] == 0 and t > 1:
            st['k'] = 1; unreal.SystemLibrary.execute_console_command(w, 't.MaxFPS 0'); p.set_editor_property('can_be_damaged', False); skip_jump(w); p.call_method('Add Weapon Class', (bc(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle'),))
        elif st['k'] == 1 and t > 12: st['k'] = 2; st['d'] = []
        elif st['k'] == 2:
            st['d'].append(dt)
            if t > 20:
                med('before the fight'); st['k'] = 3; l = p.get_actor_location(); live = [b for b in B if not b.actor_has_tag('Dead')][:12]; st['b'] = live
                for i, b in enumerate(live):
                    r = 1500 + 170 * i; a = math.radians(i * 30); x, y = l.x + r * math.cos(a), l.y + r * math.sin(a); b.set_actor_location(P(x, y, gz(x, y) + 20), False, True); b.set_editor_property('Current HP', 100000.0)
                p.call_method('Touch Shoot Start'); st['t'] = t
        elif st['k'] == 3 and t - st['t'] > 3:
            st['d'].append(dt); c.set_control_rotation(unreal.Rotator(0, 0, t * 40)); p.get_editor_property('Current Weapon').set_editor_property('Reserve', 90)
            if int(t) != st.get('s'): st['s'] = int(t); st.setdefault('n', []).append(len(G.get_all_actors_of_class(w, bc(V + 'Pickups/Projectiles/BP_ShooterProjectileBase'))))
            if t - st['t'] > 18: med('12 bots shooting'); log('@@ bullets in the air or just landed, each second %s; fighters shooting %d' % (st['n'], sum(b.get_editor_property('Is Shooting') for b in st['b']))); unreal.SystemLibrary.quit_editor(); st['k'] = 4
    except Exception as e: log('@@ EXC %s' % str(e)[:300]); unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
