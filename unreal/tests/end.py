# picture of the kill list and of the screen after losing (RR_DRAW=-RenderOffscreen; look_feed, look_end)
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
    q = p.get_actor_location(); D_ = unreal.DamageType
    for x in b[:2]: G.apply_damage(x, 1000.0, c, p, D_); yield from go(.3)
    log('@@ kills %s dealt %s' % (g('Kills'), g('Dealt'))); yield from shot('feed'); s('can_be_damaged', True); G.apply_damage(p, 1000.0, b[6].get_controller(), b[6], D_); yield from go(.8)
    log('@@ dead %s killed by %s with %s' % (p.actor_has_tag('Dead'), g('KilledBy'), g('KilledHow'))); yield from shot('end'); yield from go(1)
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
