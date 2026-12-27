# Console: py "<this file>", or headless with -run=pythonscript (editor closed).   Builds /Game/Raanana: BP_RaananaHUD (crosshair, bots left, win / lose, restart) and
# BP_RaananaGameMode (Epic's shooter game mode without its team score), and hides the bots' debug text.
# The logic is written in Epic's Blueprint text language (BlueprintDslToolset; its reference: call_method('Docs')).
import unreal
from state_tree_toolset.state_tree import StateTreeToolset as ST
V = '/Game/Variant_Shooter/Blueprints/'; O = '/Game/Raanana/'; L = unreal.EditorAssetLibrary; B = unreal.BlueprintEditorLibrary
D = unreal.get_default_object(unreal.BlueprintDslToolset); log = unreal.log_warning
def make(name, parent):
    p = O + name
    return unreal.load_asset(p) if L.does_asset_exist(p) else B.create_blueprint_asset_with_parent(p, parent)
def write(name, dsl):
    r = D.call_method('Write', (O + name + '.' + name, dsl, 'EventGraph')); log('RULES write %s: %s' % (name, str(r)[:1500]))
SRC = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), '..', '..', 'source-assets', 'hud')
for k in __import__('json').load(open(SRC + '/../../data/hud-words.json', encoding='utf-8-sig')):   # Unreal's font has no Hebrew letters
    t = unreal.AssetImportTask()
    for p, v in (('filename', '%s/%s.png' % (SRC, k)), ('destination_path', O + 'Hud'), ('destination_name', 'T_' + k), ('replace_existing', True), ('automated', True), ('save', False)): t.set_editor_property(p, v)
    f_ = '%s/%s.png' % (SRC, k); os_ = __import__('os').path; u_ = os_.join(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_content_dir()), 'Raanana', 'Hud', 'T_%s.uasset' % k)
    if os_.exists(u_) and os_.getmtime(u_) > os_.getmtime(f_): continue      # only what changed
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t]); x = unreal.load_asset(O + 'Hud/T_' + k)
    x.set_editor_property('compression_settings', unreal.TextureCompressionSettings.TC_EDITOR_ICON); x.set_editor_property('mip_gen_settings', unreal.TextureMipGenSettings.TMGS_SHARPEN4); x.set_editor_property('never_stream', True); L.save_loaded_asset(x)
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'zone.py'))   # the shrinking zone: must exist before the HUD and the mode
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'soldier.py'))   # weapons, the player, bots that fight each other
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'troops.py'))   # the bots' bodies
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'halls.py'))   # lamps and upgrade benches in the entrance halls
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'drop.py'))   # the jump at the start
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'menu.py'))   # the start and pause menu
NPC, CH = V + 'AI/BP_ShooterNPC', V + 'BP_ShooterCharacter'
hud = make('BP_RaananaHUD', unreal.HUD)
for n, t in (('Alive', 'int'), ('Dead', 'bool'), ('Seen', 'bool'), ('Ended', 'bool'), ('Ground', 'real'), ('Air', 'bool'), ('Fly', 'int'), ('Kind', 'int'), ('Dry', 'bool')):
    if n not in [str(x).split('.')[-1] for x in B.list_member_variable_names(hud)]: B.add_member_variable(hud, n, B.get_basic_type_by_name(t))
B.compile_blueprint(hud)
__import__('sys').path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__))); import city_frame; FRAME = (city_frame.CX * 100, city_frame.CZ * 100, city_frame.HALF * 200)
# The radar's face: the street map (tools/radar_map.ps1, north up, the square of city_frame.py) turned and zoomed around the player inside a disc
t = unreal.AssetImportTask()
for p, v in (('filename', SRC + '/radar_map.png'), ('destination_path', O + 'Hud'), ('destination_name', 'T_radar_map'), ('replace_existing', True), ('automated', True), ('save', False)): t.set_editor_property(p, v)
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t]); rmap = unreal.load_asset(O + 'Hud/T_radar_map'); rmap.set_editor_property('never_stream', True)
for a in ('address_x', 'address_y'): rmap.set_editor_property(a, unreal.TextureAddress.TA_CLAMP)
L.save_loaded_asset(rmap); MEL = unreal.MaterialEditingLibrary
if L.does_asset_exist(O + 'M_Radar'): rm = unreal.load_asset(O + 'M_Radar'); MEL.delete_all_material_expressions(rm)
else: rm = unreal.AssetToolsHelpers.get_asset_tools().create_asset('M_Radar', O[:-1], unreal.Material, unreal.MaterialFactoryNew())
rm.set_editor_property('material_domain', unreal.MaterialDomain.MD_UI); rm.set_editor_property('blend_mode', unreal.BlendMode.BLEND_TRANSLUCENT)
def custom(code, out, names):
    c = MEL.create_material_expression(rm, unreal.MaterialExpressionCustom); c.set_editor_property('output_type', out); c.set_editor_property('code', code); ins = []
    for n in names: i = unreal.CustomInput(); i.set_editor_property('input_name', n); ins.append(i)
    c.set_editor_property('inputs', ins); return c
uv = MEL.create_material_expression(rm, unreal.MaterialExpressionTextureCoordinate); RP = ('X', 'Z', 'Fx', 'Fz', 'View')
c = custom('float2 p = UV * 2 - 1; float2 d = float2(-Fz * p.x - Fx * p.y, Fx * p.x - Fz * p.y) * View; return (float2(X, Z) + d - float2(%.1f, %.1f)) / %.1f + 0.5;' % FRAME, unreal.CustomMaterialOutputType.CMOT_FLOAT2, ('UV',) + RP)
MEL.connect_material_expressions(uv, '', c, 'UV')
for n in RP: e = MEL.create_material_expression(rm, unreal.MaterialExpressionScalarParameter); e.set_editor_property('parameter_name', n); e.set_editor_property('default_value', 5000.0 if n == 'View' else 0.0); MEL.connect_material_expressions(e, '', c, n)
x = MEL.create_material_expression(rm, unreal.MaterialExpressionTextureSample); x.set_editor_property('texture', rmap); MEL.connect_material_expressions(c, '', x, 'UVs')
l = custom('return pow(max(C, 0.0), 0.62);', unreal.CustomMaterialOutputType.CMOT_FLOAT3, ('C',)); MEL.connect_material_expressions(x, 'RGB', l, 'C'); MEL.connect_material_property(l, '', unreal.MaterialProperty.MP_EMISSIVE_COLOR)   # lifted: the canvas shows it darker than the PNG
a = custom('float r = length(UV * 2 - 1); return 0.88 * smoothstep(1.0, 0.98, r);', unreal.CustomMaterialOutputType.CMOT_FLOAT1, ('UV',)); MEL.connect_material_expressions(uv, '', a, 'UV'); MEL.connect_material_property(a, '', unreal.MaterialProperty.MP_OPACITY)
MEL.recompile_material(rm); L.save_loaded_asset(rm)
FONT = '"/Engine/EngineFonts/Roboto.Roboto"'; WHITE = '(struct :`R` 1.0 :`G` 0.95 :`B` 0.85 :`A` 0.9)'; GOLD = '(struct :`R` 1.0 :`G` 0.72 :`B` 0.25 :`A` 1.0)'; RED = '(struct :`R` 0.9 :`G` 0.15 :`B` 0.08 :`A` 1.0)'
WORDS = __import__('json').load(open(SRC + '/../../data/hud-words.json', encoding='utf-8-sig'))      # width of each PNG, all 128 high (tools/hud_words.ps1)
def word(k, color, x, y, h):   # one word image; x is its left edge, y and h are fractions of the screen height
    return '(`self.DrawTexture` "%sHud/T_%s.T_%s" %s (* _sy %.4f) (* _sy %.4f) (* _sy %.4f) 0.0 0.0 1.0 1.0 %s "BLEND_Translucent" 1.0)' % (O, k, k, x, y, WORDS[k] / 128 * h, h, color)
def centred(k, color, y, h): return word(k, color, '(- _cx (* _sy %.4f))' % (WORDS[k] / 256 * h), y, h)
def digits(value, color, x, y, h, side=0):   # a sharp number (tools/menu_text.ps1): x and y are expressions in pixels, h a part of the screen height; x is its right edge (0), middle (1) or left edge (2). Draw Digits: hud.py
    return '(`self.Draw Digits` %s %s %s %s (* _sy %.4f) %d)' % (value, color, x, y, h, side)
def counted(i, k, value, color, y, h):   # word on the right, number to its left, as Hebrew is read; the pair is centred
    x = '(- _cx (* _sy %.4f))' % (WORDS[k] / 256 * h - h * .5)
    return digits(value, color, '(- %s (* _sy %.4f))' % (x, h * .15), '(* _sy %.4f)' % y, h * .75) + '\n' + word(k, color, x, y, h)
PLATE = '(struct :`R` 0.0 :`G` 0.0 :`B` 0.0 :`A` 0.5)'
def plate(half, y0, y1): return '(`self.DrawRect` %s (- _cx (* _sy %.4f)) (* _sy %.4f) (* _sy %.4f) (* _sy %.4f))' % (PLATE, half, y0, half * 2, y1 - y0)   # dark strip behind words: the sky is bright
BLACK = '(struct :`R` 0.0 :`G` 0.0 :`B` 0.0 :`A` 0.7)'
line = lambda *p: '\n'.join('(`self.DrawLine` (+ _cx %s) (+ _cy %s) (+ _cx %s) (+ _cy %s) %s %s)' % (*p, c, t) for c, t in ((BLACK, 5.0), (WHITE, 2.0)))   # dark edge: readable on the bright haze
Z = '%sBP_RaananaZone' % O; zv = lambda n: '(`%s.%s` _z)' % (Z, n)
def ring(i, c, r, color, t):   # a circle on the radar, only the parts inside its square
    pt = lambda a: ('(bind _%s%d_x (/ (+ (- (.x %s) (.x _here)) (* %s (`KismetMathLibrary.DegCos` _%s%d))) _view))' % (a, i, c, r, a, i), '(bind _%s%d_y (/ (+ (- (.y %s) (.y _here)) (* %s (`KismetMathLibrary.DegSin` _%s%d))) _view))' % (a, i, c, r, a, i))
    X = lambda a: '(+ _rx (* _rr (- (* _%s%d_y _fx) (* _%s%d_x _fy))))' % (a, i, a, i); Y = lambda a: '(- _ry (* _rr (+ (* _%s%d_x _fx) (* _%s%d_y _fy))))' % (a, i, a, i)
    inside = lambda a: '(< (+ (* _%s%d_x _%s%d_x) (* _%s%d_y _%s%d_y)) 1.0)' % ((a, i) * 4)
    return '\n'.join(['(for _s%d (range 72)' % i, '(bind _a%d (* 5.0 (`KismetMathLibrary.Conv_IntToDouble` _s%d)))' % (i, i), '(bind _b%d (+ _a%d 5.0))' % (i, i), *pt('a'), *pt('b'),
        '(if (and %s %s) (`self.DrawLine` %s %s %s %s %s %s)))' % (inside('a'), inside('b'), X('a'), Y('a'), X('b'), Y('b'), color, t)])
exec(compile(open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'hud.py'), encoding='utf8').read(), 'hud.py', 'exec'), globals())
gm = make('BP_RaananaGameMode', L.load_blueprint_class(V + 'BP_ShooterGameMode'))
# No parent call: that only makes the team score. Every 15 s the bots "hear" the player: 40 m at first, further as the match goes on, so they close in.
write('BP_RaananaGameMode', '''(event `Close In`
  (bind _p (`GameplayStatics.GetPlayerPawn` 0))
  (`/Engine/EditorBlueprintResources/StandardMacros.IsValid` _p
    (:`Is Valid`
      (`AISense_Hearing.ReportNoiseEvent` (`Actor.K2_GetActorLocation` _p) (+ 1.0 (/ (`KismetSystemLibrary.GetGameTimeInSeconds`) 40.0)) _p 0.0 "Player"))))
(event `self.ReceiveBeginPlay`
  (`KismetSystemLibrary.PrintString` "Raanana match started" false true)
  (`|SpawnActorFromClass` "/Game/Raanana/BP_RaananaZone.BP_RaananaZone_C" (`KismetMathLibrary.MakeTransform` (-70600 -76900 2900)) "AlwaysSpawn")
  (`|SpawnActorFromClass` "/Game/Raanana/BP_RaananaStash.BP_RaananaStash_C" (`KismetMathLibrary.MakeTransform` (0 0 0)) "AlwaysSpawn")
  (`|SpawnActorFromClass` "/Game/Raanana/BP_RaananaHalls.BP_RaananaHalls_C" (`KismetMathLibrary.MakeTransform` (0 0 0)) "AlwaysSpawn")
  (`|SpawnActorFromClass` "/Game/Raanana/BP_RaananaDrop.BP_RaananaDrop_C" (`KismetMathLibrary.MakeTransform` (0 0 0)) "AlwaysSpawn")
  (`|SpawnActorFromClass` "/Game/Raanana/BP_RaananaMenu.BP_RaananaMenu_C" (`KismetMathLibrary.MakeTransform` (0 0 0)) "AlwaysSpawn")
  (`KismetSystemLibrary.K2_SetTimerDelegate` (delegate `Close In`) 15.0 true))''')
log('RULES mode compiled %s' % B.compile_blueprint(gm))
unreal.get_default_object(L.load_blueprint_class(O + 'BP_RaananaGameMode')).set_editor_property('hud_class', L.load_blueprint_class(O + 'BP_RaananaHUD'))
unreal.get_default_object(L.load_blueprint_class(O + 'BP_RaananaGameMode')).set_editor_property('default_pawn_class', L.load_blueprint_class(O + 'BP_RaananaSoldier'))
for n in ('BP_RaananaHUD', 'BP_RaananaGameMode'): L.save_asset(O + n, False)
W = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
if not W or W.get_name() != 'Ahuza': W = unreal.EditorLoadingAndSavingUtils.load_map('/Game/Maps/Ahuza')   # headless run
W.get_world_settings().set_editor_property('default_game_mode', L.load_blueprint_class(O + 'BP_RaananaGameMode'))
for n in ('AI/ST_Shooter', 'AI/ST_Shooter_ShootAtTarget'):   # the text over the bots' heads
    st = unreal.load_asset(V + n); k = 0
    for s in ST.get_all_states(st):
        for t in ST.get_tasks(s):
            g = t.get_editor_property('id'); d = ST.get_node_instance_data(st, g); x = d.export_text()
            if 'DebugText' not in x or 'bEnabled=False' in x: continue
            d.import_text(x.replace('(', '(bEnabled=False,', 1) if 'bEnabled' not in x else x.replace('bEnabled=True', 'bEnabled=False'))
            k += bool(ST.set_node_instance_data(st, g, d)); x and k == 1 and log('RULES debug task %s -> %s' % (x[:200], ST.get_node_instance_data(st, g).export_text()[:200]))
    r = ST.compile(st) if k else None; k and L.save_asset(V + n, False)
    log('RULES %s: %d debug texts off, compile %s' % (n, k, r))
EA_ = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); PK_ = [a for a in EA_.get_all_level_actors() if a.get_actor_label().startswith('Pickup_') and str(a.get_folder_path()) == 'Game/Weapons']      # Epic's pickups of the older version: loot.py replaces them
[EA_.destroy_actor(a) for a in PK_]; log('RULES %d old pickups taken off the map' % len(PK_))
log('RULES map saved %s' % unreal.EditorLoadingAndSavingUtils.save_map(W, '/Game/Maps/Ahuza'))
# bots see 45 m and hear 40 m (Epic's arena values are 15 m, too short for an open street)
p = V + 'AI/BP_ShooterAIController'; L.load_blueprint_class(p); n = 0
for x in unreal.ObjectIterator(unreal.AISenseConfig):
    if 'BP_ShooterAIController_C:AIPerception_GEN_VARIABLE' in x.get_path_name():
        if isinstance(x, unreal.AISenseConfig_Sight): x.set_editor_property('sight_radius', 4500.0); x.set_editor_property('lose_sight_radius', 6000.0); n += 1
        if isinstance(x, unreal.AISenseConfig_Hearing): x.set_editor_property('hearing_range', 4000.0); n += 1
log('RULES senses set %d, saved %s' % (n, L.save_asset(p, False)))
# Epic's bullets are orange foam darts: make them small, dark brass, and gone after a second
M = O + 'M_Bullet'; mel = unreal.MaterialEditingLibrary
if not L.does_asset_exist(M):
    m = unreal.AssetToolsHelpers.get_asset_tools().create_asset('M_Bullet', O[:-1], unreal.Material, unreal.MaterialFactoryNew())
    c = mel.create_material_expression(m, unreal.MaterialExpressionConstant3Vector); c.set_editor_property('constant', unreal.LinearColor(0.35, 0.22, 0.08)); mel.connect_material_property(c, '', unreal.MaterialProperty.MP_BASE_COLOR)
    for v, prop in ((1.0, unreal.MaterialProperty.MP_METALLIC), (0.35, unreal.MaterialProperty.MP_ROUGHNESS)):
        k = mel.create_material_expression(m, unreal.MaterialExpressionConstant); k.set_editor_property('r', v); mel.connect_material_property(k, '', prop)
    mel.recompile_material(m); L.save_loaded_asset(m)
m = unreal.load_asset(M); mel.set_material_usage(m, unreal.MaterialUsage.MATUSAGE_NANITE); mel.recompile_material(m); L.save_loaded_asset(m)   # needs a renderer: headless runs use -AllowCommandletRendering -RenderOffscreen, not -nullrhi
p = V + 'Pickups/Projectiles/BP_ShooterProjectile_Bullet'; c = L.load_blueprint_class(p); n = []
unreal.get_default_object(c).set_editor_property('Deferred Destruction Time', 1.0)
for x in unreal.ObjectIterator(unreal.StaticMeshComponent):
    if 'BP_ShooterProjectile_Bullet_C:' in x.get_path_name():
        x.set_editor_property('relative_scale3d', unreal.Vector(0.25, 5.0, 0.25)); x.set_material(0, unreal.load_asset(O + 'M_Tracer')); n.append(x.get_name())
log('RULES bullet parts %s, saved %s' % (n, L.save_asset(p, False)))
# where a bot may walk to: Epic tests a box from the floor up for obstacles; our ground layers lie 1-4 cm high, so the floor itself could block it. Start the box at 35 cm.
p = V + 'AI/EQS/EQS_FindRoamLocation'; q = L.load_asset(p); n = []
for x in unreal.ObjectIterator(unreal.EnvQueryTest_Overlap):
    if 'EQS_FindRoamLocation' in x.get_path_name():
        o = x.get_editor_property('overlap_data'); o.set_editor_property('extent_z', 80.0); o.set_editor_property('shape_offset', unreal.Vector(0, 0, 115)); x.set_editor_property('overlap_data', o); n.append(str(x.get_editor_property('overlap_data').get_editor_property('extent_z')))
q.modify(); log('RULES roam test %s, saved %s' % (n, L.save_asset(p, False)))
__import__('runpy').run_path(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'perf.py'))
