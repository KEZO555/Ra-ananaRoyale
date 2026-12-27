# plays in the editor without graphics; the player cannot die; logs every bot each 5 s for 75 s of game time
import unreal, time
log = unreal.log_warning; st = {'t': -99, 'n': 0, 'w0': time.time()}
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem)
unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level('/Game/Maps/Ahuza')
def tick(dt):
    try:
        if time.time() - st['w0'] > 170: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world()
        if not w: return
        t = unreal.GameplayStatics.get_time_seconds(w)
        if t - st['t'] < 5: return
        st['t'] = t; p = unreal.GameplayStatics.get_player_pawn(w, 0)
        if p:
            p.set_editor_property('can_be_damaged', False); skip_jump(w)
            hp = p.get_editor_property('Current HP')
            l = p.get_actor_location(); log('@@ P %.0f %.1f %.1f %.1f hp %s' % (t, l.x / 100, l.y / 100, l.z / 100, hp))
        c = unreal.load_class(None, '/Game/Variant_Shooter/Blueprints/AI/BP_ShooterNPC.BP_ShooterNPC_C')
        for b in unreal.GameplayStatics.get_all_actors_of_class(w, c):
            l = b.get_actor_location(); log('@@ B %.0f %s %.1f %.1f %.1f' % (t, b.get_name(), l.x / 100, l.y / 100, l.z / 100))
        if t > 75: log('@@ done wall %.0f' % (time.time() - st['w0'])); unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % e)
h = unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
