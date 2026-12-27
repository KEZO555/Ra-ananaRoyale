# the bots are removed; the player stands still outside the first circle: health must fall only while outside (about 40 s)
import unreal, time, math
log = unreal.log_warning; st = {'t': -99, 'w0': time.time()}; GS = unreal.GameplayStatics
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
def tick(dt):
    try:
        if time.time() - st['w0'] > 120: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world()
        if not w: return
        t = GS.get_time_seconds(w); p = GS.get_player_pawn(w, 0); z = GS.get_all_actors_of_class(w, unreal.load_class(None, '/Game/Raanana/BP_RaananaZone.BP_RaananaZone_C'))
        if not p or not z: return
        z = z[0]; g = z.get_editor_property
        if st['t'] < 0:
            GS.set_global_time_dilation(w, 8.0); skip_jump(w)
            for b in GS.get_all_actors_of_class(w, unreal.load_class(None, '/Game/Variant_Shooter/Blueprints/AI/BP_ShooterNPC.BP_ShooterNPC_C')): b.destroy_actor()
            # a place inside the city, far from the first circle
            q = max(((26360, 25140), (-250000, -60000), (120000, -110000), (-150000, 40000), (150000, 60000)), key=lambda q: math.hypot(q[0] - g('C2').x, q[1] - g('C2').y)); p.set_actor_location(unreal.Vector(q[0], q[1], gz(*q)), False, True)
        if t - st['t'] < 8: return
        st['t'] = t; l = p.get_actor_location(); c = g('C'); log('@@ H %.0f phase %d from wall %.0f m (+ = outside) hp %.0f z %.1f' % (t, g('Phase'), (math.hypot(l.x - c.x, l.y - c.y) - g('R')) / 100, p.get_editor_property('Current HP'), l.z / 100))
        if t > 330 or p.get_editor_property('Current HP') <= 0: log('@@ done'); unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % e); st['e'] = st.get('e', 0) + 1; (st['e'] > 5 and unreal.SystemLibrary.quit_editor())
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
