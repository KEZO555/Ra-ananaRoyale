# all bots removed = win; the match must start again by itself with 60 bots, a new jump and full health (about 40 s). The HUD does the restarting, so run it with RR_DRAW=-RenderOffscreen
import unreal, time
log = unreal.log_warning; st = {'w0': time.time(), 'n': 0, 'k': 0, 'last': 1e9}; GS = unreal.GameplayStatics; C = lambda p: unreal.load_class(None, p)
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
def tick(dt):
    try:
        if time.time() - st['w0'] > 130: log('@@ RESULT timeout, matches seen %d' % st['n']); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world()
        if not w: return
        t = GS.get_time_seconds(w); p = GS.get_player_pawn(w, 0)
        if t < st['last'] - 1: st['n'] += 1; st['k'] = 0; log('@@ match %d begins' % st['n'])
        st['last'] = t
        if not p or t < 6 or st['k']: return
        st['k'] = 1; B = GS.get_all_actors_of_class(w, C('/Game/Variant_Shooter/Blueprints/AI/BP_ShooterNPC.BP_ShooterNPC_C')); D = GS.get_all_actors_of_class(w, C('/Game/Raanana/BP_RaananaDrop.BP_RaananaDrop_C')); l = p.get_actor_location()
        log('@@ match %d at %.0f s: bots %d, jump %d, player %.0f %.0f %.0f m, hp %.0f' % (st['n'], t, len(B), len(D), l.x / 100, l.y / 100, l.z / 100, p.get_editor_property('Current HP')))
        if st['n'] >= 2: log('@@ RESULT restarted'); unreal.SystemLibrary.quit_editor(); return
        for b in B: b.destroy_actor()
    except Exception as e: log('@@ EXC %s' % e); st['e'] = st.get('e', 0) + 1; (st['e'] > 5 and unreal.SystemLibrary.quit_editor())
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
