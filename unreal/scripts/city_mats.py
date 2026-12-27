# Weathered walls, roofs and windows for every building, without a new import: the plain material instances that came with the GLBs keep their
# colour (BaseColorFactor, data/palette.json) and get a new parent: /Game/Raanana/City/M_Wall, M_Roof, M_Metal or M_Window. Run after every import of buildings. Needs a renderer.
#   M_Wall: plaster grain, rain streaks, damp and repainted patches, thin cracks, a few groups of bullet holes; all from the position in the world, so no two walls are alike
#   M_Window: rooms with depth behind the glass (calculated, no pictures), curtains, dust, some broken panes
import os, unreal
O = '/Game/Raanana/City/'; L = unreal.EditorAssetLibrary; mel = unreal.MaterialEditingLibrary; AT = unreal.AssetToolsHelpers.get_asset_tools(); MP = unreal.MaterialProperty; CT = unreal.CustomMaterialOutputType
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
def tex(n, normal=False, color=False):
    p = O + 'T_' + n
    if not L.does_asset_exist(p):
        t = unreal.AssetImportTask()
        for k, v in (('filename', '%s/source-assets/tex/%s.jpg' % (ROOT, n)), ('destination_path', O[:-1]), ('destination_name', 'T_' + n), ('automated', True), ('replace_existing', True), ('save', True)): t.set_editor_property(k, v)
        AT.import_asset_tasks([t]); x = unreal.load_asset(p); x.set_editor_property('srgb', color); x.set_editor_property('compression_settings', unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP if normal else unreal.TextureCompressionSettings.TC_DEFAULT if color else unreal.TextureCompressionSettings.TC_MASKS); L.save_loaded_asset(x)
    return unreal.load_asset(p)
FN = '''struct F { float h(float2 p) { p = frac(p * float2(.1031, .1130)); p += dot(p, p.yx + 33.33); return frac((p.x + p.y) * p.x * 7.31); }
 float n(float2 p) { float2 i = floor(p), f = frac(p); f = f * f * (3 - 2 * f); return lerp(lerp(h(i), h(i + float2(1, 0)), f.x), lerp(h(i + float2(0, 1)), h(i + 1), f.x), f.y); }
 float s(float2 p) { return n(p) * .5 + n(p * 2.03 + 17.3) * .26 + n(p * 4.1 + 5.7) * .15 + n(p * 8.3 + 9.1) * .09; }
 float hole(float2 p, float dens) { float2 i = floor(p), f = frac(p); float2 o = float2(h(i + 3.1), h(i + 8.7)) * .6 + .2; float r = .06 + .13 * h(i + 1.7); return h(i + 5.5) < dens ? smoothstep(r, r * .55, length(f - o)) : 0; } } f; '''
WALL = FN + '''float3 A = abs(N); float2 w = A.z > .6 ? W.xy * .01 : float2(dot(W.xy, float2(-N.y, N.x)), W.z) * .01; bool up = A.z > .6; float3 c = Col.rgb;
 float seed = f.h(floor(W.xy * .0004)); float m = f.s(w * .55 + seed * 40), fine = f.s(w * 6);
 c *= .90 + .26 * (m - .42) + .16 * (fine - .5);
 float patch_ = smoothstep(.60, .63, f.s(w * .23 + 71)); c = lerp(c, c * float3(.90, .93, .97) * 1.06, patch_ * .7);
 float st = f.n(float2(w.x * 3.1, w.y * .16)) * .6 + f.n(float2(w.x * 9.7, w.y * .35 + 4)) * .4; st = smoothstep(.52, .86, st) * smoothstep(.30, .62, f.s(float2(w.x * .5, w.y * .25) + 9)); if (up) st = smoothstep(.45, .7, m) * .8;
 c = lerp(c, c * float3(.42, .37, .31), st * .72 * Dirt);
 float damp = smoothstep(.57, .74, f.s(w * .34 + 31)); c = lerp(c, c * float3(.62, .57, .49), damp * .6 * Dirt);
 float cr = abs(f.s(w * .8 + 3) - .47) + abs(f.n(w * 5) - .5) * .025; float crack = smoothstep(.0055, .001, cr) * smoothstep(.5, .6, f.n(w * .31 + 13)); c *= 1 - .55 * crack * Dirt;
 float war = smoothstep(.66, .74, f.n(w * .19 + 47)) * Dirt; float ho = up ? 0 : f.hole(w * 4.3, .5 * war); float ch = up ? 0 : f.hole(w * 4.3 + .0, .5 * war); c = lerp(c, float3(.13, .115, .10), ho * .85);
 return float4(max(c, .004), saturate(Rough - .1 * patch_ + .05 * fine));'''
WALLN = '''float3 A = abs(N); if (A.z > .6) return N; float3 T = float3(-N.y, N.x, 0); float2 w = float2(dot(W.xy, T.xy), W.z) * .01; float2 n = (Texture2DSample(Tex, TexSampler, w * .6 * float2(1, -1)).xy * 2 - 1) * Bump; return normalize(N + T * n.x + float3(0, 0, 1) * n.y);'''
# a room 3.4 x 2.9 x 4.2 m behind every window: where does the line of sight meet its walls
WIN = FN + '''if (abs(N.z) > .6) return float4(.02, .022, .025, .2); float3 T = float3(-N.y, N.x, 0); float2 p = float2(dot(W.xy, T.xy), W.z) * .01; float3 V = -CamV; float3 d = float3(dot(V, T), V.z, max(-dot(V, N), .02)); float2 S = float2(3.4, 2.9); float2 cell = floor(p / S); float2 q = (frac(p / S)) * S; float h1 = f.h(cell + 3), h2 = f.h(cell + 11), h3 = f.h(cell + 23);
 float tx = (d.x > 0 ? S.x - q.x : -q.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x), ty = (d.y > 0 ? S.y - q.y : -q.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y), tz = 4.2 / d.z; float t = min(tx, min(ty, tz)); float3 e = float3(q, 0) + d * t; float3 wall_ = lerp(float3(.34, .31, .26), float3(.25, .29, .31), h1); float3 c = t == tz ? wall_ * .8 : t == tx ? wall_ : (d.y > 0 ? float3(.40, .39, .36) : float3(.16, .11, .07));
 if (t == tz) { float2 g = e.xy / S; if (abs(g.x - .3 - .4 * h2) < .13 && g.y < .7) c *= .35; if (abs(g.x - .75 + .4 * h2) < .10 && abs(g.y - .58) < .09) c = lerp(c, float3(.2, .13, .08), .8); if (g.y < .3 && h3 > .35) c *= .5; }
 c *= exp(-e.z * .42) * (.35 + .65 * smoothstep(0, 1.6, e.y + .4));
 float cur = h2 > .62 ? step(q.x / S.x, .25 + .5 * h3) : 0; c = lerp(c, float3(.42, .38, .31) * (.55 + .3 * sin(q.x * 34)), cur * .75);
 float dust = smoothstep(.35, .8, f.s(p * 1.4)) * .10; c = c * .34 + float3(.30, .26, .20) * dust; float2 b = p * 1.7; float br = h1 > .86 ? smoothstep(.52, .54, f.n(b * 1.3 + h3 * 30)) : 0; c = lerp(c, c * .25, br); return float4(c, lerp(.07 + dust * 2, .9, br));'''
def material(name, build):
    p = O + name; m = unreal.load_asset(p) if L.does_asset_exist(p) else AT.create_asset(name, O[:-1], unreal.Material, unreal.MaterialFactoryNew()); mel.delete_all_material_expressions(m); m.set_editor_property('used_with_nanite', True); E = lambda c, **k: node(m, c, **k); build(m, E); mel.recompile_material(m); L.save_loaded_asset(m); return m
def node(m, c, **k):
    e = mel.create_material_expression(m, getattr(unreal, 'MaterialExpression' + c))
    for q, v in k.items(): e.set_editor_property(q, v)
    return e
def custom(E, code, out, ins):
    c = E('Custom', output_type=out, code=code); I = []
    for n in ins: i = unreal.CustomInput(); i.set_editor_property('input_name', n); I.append(i)
    c.set_editor_property('inputs', I)
    for n, e in ins.items(): assert mel.connect_material_expressions(e, '', c, n), n
    return c
def split(E, c):
    r = []
    for on in ('rgb', 'a'): k = E('ComponentMask', **{q: q in on for q in 'rgba'}); mel.connect_material_expressions(c, '', k, ''); r.append(k)
    return r
def params(E): return E('VectorParameter', parameter_name='BaseColorFactor', default_value=unreal.LinearColor(.5, .47, .4, 1)), E('ScalarParameter', parameter_name='RoughnessFactor', default_value=.9), E('ScalarParameter', parameter_name='MetallicFactor', default_value=0.0)
def wall(dirt, bump, t):
    def build(m, E):
        col, ro, me = params(E); W, N = E('WorldPosition'), E('VertexNormalWS'); m.set_editor_property('tangent_space_normal', False)
        c = custom(E, WALL, CT.CMOT_FLOAT4, {'W': W, 'N': N, 'Col': col, 'Rough': ro, 'Dirt': E('ScalarParameter', parameter_name='Dirt', default_value=dirt)}); rgb, a = split(E, c)
        mel.connect_material_property(rgb, '', MP.MP_BASE_COLOR); mel.connect_material_property(a, '', MP.MP_ROUGHNESS); mel.connect_material_property(me, '', MP.MP_METALLIC)
        n = custom(E, WALLN, CT.CMOT_FLOAT3, {'W': W, 'N': N, 'Tex': E('TextureObject', texture=tex(t, True)), 'Bump': E('ScalarParameter', parameter_name='Bump', default_value=bump)}); mel.connect_material_property(n, '', MP.MP_NORMAL)
    return build
def window(m, E):
    W, N = E('WorldPosition'), E('VertexNormalWS'); c = custom(E, WIN, CT.CMOT_FLOAT4, {'W': W, 'N': N, 'CamV': E('CameraVectorWS')}); rgb, a = split(E, c); mel.connect_material_property(a, '', MP.MP_ROUGHNESS)
    mel.connect_material_property(E('Constant3Vector', constant=unreal.LinearColor(.012, .014, .016)), '', MP.MP_BASE_COLOR); mel.connect_material_property(E('Constant', r=.9), '', MP.MP_SPECULAR)
    g = E('Multiply'); mel.connect_material_expressions(rgb, '', g, 'A'); mel.connect_material_expressions(E('ScalarParameter', parameter_name='Room', default_value=.5), '', g, 'B'); mel.connect_material_property(g, '', MP.MP_EMISSIVE_COLOR)
# streets and pavements: the picture twice in two sizes (no visible repeat), patches of newer asphalt, oil, cracks, sand blown in from the sides
GROUND = FN + '''float2 w = W.xy * .01; float2 u = w * Scale, v = float2(w.x * .8 - w.y * .6, w.x * .6 + w.y * .8) * Scale * .37; float3 a = Texture2DSample(Tex, TexSampler, u).rgb, b = Texture2DSample(Tex, TexSampler, v).rgb; float m = f.s(w * .11), n = f.s(w * .9); float3 c = lerp(a, b, Mix * smoothstep(.35, .65, f.n(w * .5))) * Tint; c = lerp(dot(c, float3(.3, .55, .15)).xxx * float3(1.05, 1, .92), c, .55);
 c *= .72 + .5 * m; float pa = smoothstep(.62, .635, f.n(w * .13 + 40)) * Mix; c = lerp(c, c * .62, pa); float oil = smoothstep(.70, .82, f.s(w * .7 + 11)); c *= 1 - .45 * oil;
 float cr = abs(f.s(w * .35 + 3) - .48) + abs(f.n(w * 6) - .5) * .02; c *= 1 - .6 * smoothstep(.007, .0015, cr) * smoothstep(.42, .55, f.n(w * .09 + 13)); float sand = smoothstep(.54, .78, f.s(w * .19 + 77) * .7 + n * .3); c = lerp(c, float3(.20, .172, .132) * (.7 + .5 * n), sand * .55); return float4(c, saturate(lerp(.82, .95, sand) - .28 * oil - .1 * pa));'''
GROUNDN = '''float2 u = W.xy * .01 * Scale; float2 n = (Texture2DSample(Tex, TexSampler, u).xy * 2 - 1) * .8; return normalize(N + float3(n.x, n.y, 0));'''
def ground(t, scale, tint, mix):
    def build(m, E):
        m.set_editor_property('tangent_space_normal', False); W, N = E('WorldPosition'), E('VertexNormalWS'); K = lambda n, v: E('ScalarParameter', parameter_name=n, default_value=v); sc = K('Scale', scale)
        c = custom(E, GROUND, CT.CMOT_FLOAT4, {'W': W, 'Tex': E('TextureObject', texture=tex(t + '_Diffuse', color=True)), 'Scale': sc, 'Tint': K('Tint', tint), 'Mix': K('Mix', mix)}); rgb, a = split(E, c); mel.connect_material_property(rgb, '', MP.MP_BASE_COLOR); mel.connect_material_property(a, '', MP.MP_ROUGHNESS)
        n = custom(E, GROUNDN, CT.CMOT_FLOAT3, {'W': W, 'N': N, 'Tex': E('TextureObject', texture=tex(t + '_nor_gl', True)), 'Scale': sc}); mel.connect_material_property(n, '', MP.MP_NORMAL)
    return build
M = {'road': material('M_Road', ground('asphalt', .33, .85, 1.0)), 'walk': material('M_Walk', ground('paver', .5, .85, 0.0)), 'wall': material('M_Wall', wall(1.0, .55, 'plaster2_nor_gl')), 'roof': material('M_Roof', wall(1.0, .4, 'plaster_nor_gl')), 'metal': material('M_Metal', wall(.7, .12, 'plaster_nor_gl')), 'window': material('M_Window', window)}
def which(n):
    if n.startswith('wall_') or n in ('concrete', 'stone_clad') or n.startswith('plaster_b'): return 'wall'
    if n in ('roof_flat', 'roof_tile', 'roof'): return 'roof' if n != 'roof' else None
    if n in ('shutter', 'ac', 'fascia', 'frame', 'tank', 'awning_blue', 'awning_dark', 'awning_red'): return 'metal'
    if n in ('road', 'asphalt'): return 'road'
    if n in ('walk', 'paver'): return 'walk'
    return 'window' if n == 'glass' else None
k = {}
for d in ('/Game/CityModel', '/Game/CityOuter', '/Game/Street', '/Game/City'):
    for p in L.list_assets(d, recursive=True):
        w = which(p.split('.')[-1])
        if not w or (d == '/Game/City' and w not in ('road', 'walk')): continue
        i = unreal.load_asset(p)
        if not isinstance(i, unreal.MaterialInstanceConstant): continue
        if i.get_editor_property('parent') != M[w]: mel.set_material_instance_parent(i, M[w]); mel.update_material_instance(i); L.save_loaded_asset(i)
        k[w] = k.get(w, 0) + 1
unreal.log_warning('GAME city materials: %s' % k)
