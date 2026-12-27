# picks up the rifle, puts one bot 8 m in front, fires with the player's own fire events until it dies
import unreal, time
log = unreal.log_warning; st = {'t': 0, 'k': 0, 'w0': time.time()}; P = unreal.Vector
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
C = '/Game/Variant_Shooter/Blueprints/'
def bots(w): return unreal.GameplayStatics.get_all_actors_of_class(w, unreal.load_class(None, C + 'AI/BP_ShooterNPC.BP_ShooterNPC_C'))
def tick(dt):
    try:
        if time.time() - st['w0'] > 90: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world()
        if not w: return
        t = unreal.GameplayStatics.get_time_seconds(w); p = unreal.GameplayStatics.get_player_pawn(w, 0)
        if not p: return
        p.set_editor_property('can_be_damaged', False); skip_jump(w)
        if st['k'] == 0 and t > 2:
            st['k'] = 1; p.set_editor_property('Press', '')
            g = unreal.GameplayStatics.get_all_actors_of_class(w, unreal.load_class(None, '/Game/Raanana/BP_RaananaGun.BP_RaananaGun_C')); g = [a for a in g if a.get_editor_property('Kind') in (0, 1, 4)]; g.sort(key=lambda a: a.get_distance_to(p)); q = g[0].get_actor_location()
            log('@@ nearest weapon kind %d at %.0f m of %d around' % (g[0].get_editor_property('Kind'), g[0].get_distance_to(p) / 100, len(g))); p.set_actor_location(P(q.x, q.y, gz(q.x, q.y)), False, True)
            log('@@ to pickup, funcs %s' % [f for f in dir(p) if 'fir' in f.lower() or 'shoot' in f.lower() or 'weapon' in f.lower()])
        elif st['k'] == 1 and t > 3.5:
            b = bots(w)[5]; st['b'] = b; l = p.get_actor_location(); m = __import__('math'); clear = lambda q: all(unreal.SystemLibrary.line_trace_single(w, l + P(0, 0, 60), q + P(0, 0, h), unreal.TraceTypeQuery.TRACE_TYPE_QUERY1, False, [p, b], unreal.DrawDebugTrace.NONE, True) is None for h in (-50, 0, 60))
            # it stands still in the middle of the widest gap: it used to walk behind the arcade's pillars
            ring = [P(l.x + 800 * m.cos(m.radians(k)), l.y + 800 * m.sin(m.radians(k)), 0) for k in range(0, 360, 10)]; [setattr(q, 'z', gz(q.x, q.y)) for q in ring]; good = [clear(q) for q in ring]; n = len(ring)
            k = max(range(n), key=lambda i: sum(good[(i + j) % n] for j in range(-4, 5)) + good[i]); q = ring[k]; log('@@ clear directions %d of %d' % (sum(good), n)); b.set_actor_location(q, False, True); b.get_component_by_class(unreal.CharacterMovementComponent).set_movement_mode(unreal.MovementMode.MOVE_NONE); st['k'] = 2; st['t'] = t; st['n'] = len(bots(w))
            log('@@ weapon %s, bot at 8 m' % p.get_editor_property('Current Weapon'))
        elif st['k'] == 2:
            b = st['b']; dead = b.actor_has_tag('Dead'); c = unreal.GameplayStatics.get_player_controller(w, 0)
            if not dead: c.set_control_rotation(unreal.MathLibrary.find_look_at_rotation(p.get_component_by_class(unreal.CameraComponent).get_world_location(), b.get_actor_location() + P(0, 0, 20)))
            if not st.get('fire') and t - st['t'] > .3: st['fire'] = 1; p.call_method('Touch Shoot Start'); log('@@ firing')
            if st.get('fire') and not dead and t - st.get('press', t0 := st.setdefault('t0', t)) > .5: st['press'] = t; p.call_method('Touch Shoot End'); p.call_method('Touch Shoot Start')      # a pistol fires once per press
            if t - st.get('l', 0) > 1.5: st['l'] = t; a = b.get_actor_location(); c0 = p.get_actor_location(); log('@@ player %.0f %.0f %.0f bot %.0f %.0f %.0f hp %s' % (c0.x, c0.y, c0.z, a.x, a.y, a.z, b.get_editor_property('Current HP')))
            if dead or t - st['t'] > 12: log('@@ RESULT dead %s after %.1f s' % (dead, t - st['t'])); st['k'] = 3; st['t'] = t; p.call_method('Touch Shoot End')
        elif st['k'] == 3 and t - st['t'] > 1:
            h = unreal.GameplayStatics.get_player_controller(w, 0).get_hud(); log('@@ HUD alive %s' % h.get_editor_property('Alive')); unreal.SystemLibrary.quit_editor(); st['k'] = 4
    except Exception as e: log('@@ EXC %s' % str(e)[:400]); st['e'] = st.get('e', 0) + 1; (st['e'] > 3 and unreal.SystemLibrary.quit_editor())
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
