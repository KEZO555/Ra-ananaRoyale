# Materials for the entrance halls (tools/facade/lobby.py): /Game/Raanana/Lobby/MI_lob*. Run before an import of the buildings (needs a renderer);
# the import scripts put them on the slots by name (lobby_slots). `assign Street` puts them on meshes that are already there.
import os, sys, unreal
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools', 'facade'))
O = '/Game/Raanana/Lobby/'; L = unreal.EditorAssetLibrary
NAMES = ('floor', 'wall', 'dado', 'ceil', 'light', 'steel', 'wood', 'dark', 'green', 'cloth', 'red', 'goods', 'white', 'bench')
def lobby_slots(): return {'lob' + n: unreal.load_asset(O + 'MI_lob' + n) for n in NAMES if L.does_asset_exist(O + 'MI_lob' + n)}
N = 'struct F { float h(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); } float n(float2 p) { float2 i = floor(p), f = frac(p); f = f * f * (3 - 2 * f); return lerp(lerp(h(i), h(i + float2(1, 0)), f.x), lerp(h(i + float2(0, 1)), h(i + 1), f.x), f.y); } float s(float2 p) { return n(p) * .5 + n(p * 2.1 + 7) * .27 + n(p * 4.7 + 3) * .15 + n(p * 11 + 5) * .08; } } f; float2 p = UV; float3 c = Color.rgb; float r = Rough; '
CODE = {'floor': N + 'float2 q = p / .6, g = abs(frac(q) - .5); float line_ = smoothstep(.488, .497, max(g.x, g.y)); float t = f.h(floor(q)); c *= .88 + .2 * t + .12 * (f.s(p * 3 + t * 9) - .5); r = .3 + .25 * f.s(p * 2); float d = smoothstep(.46, .72, f.s(p * .55 + 3)); c = lerp(c, c * float3(.52, .46, .38), d * .75); r = lerp(r, .85, d); c = lerp(c, c * .35, line_); return float4(c, r);',
        'wall': N + 'float a = f.s(p * 1.3), b = f.s(float2(p.x * 7, p.y * .6) + 11); c *= .92 + .14 * (a - .5); float d = smoothstep(.56, .78, a) * .5 + smoothstep(.62, .85, b) * .28; c = lerp(c, c * float3(.62, .55, .45), d); return float4(c, .85);',
        'dado': N + 'float2 q = p / float2(.6, .3), g = abs(frac(q) - .5); float line_ = smoothstep(.485, .496, max(g.x, g.y)); c *= .85 + .25 * f.h(floor(q)) + .15 * (f.s(p * 5) - .5); float d = smoothstep(.45, .75, f.s(p * .9 + 2)); c = lerp(c, c * .6, d * .6); c = lerp(c, c * .4, line_); return float4(c, lerp(.35, .8, d));',
        'plain': N + 'float a = f.s(p * 4); c *= .88 + .24 * a; float d = smoothstep(.58, .8, f.s(p * 1.7 + 4)); c = lerp(c, c * float3(.6, .52, .42), d * .5); return float4(c, saturate(r + .25 * d));'}
def build():
    import re, types; src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools', 'facade', 'lobby.py'), encoding='utf8').read(); lobby = types.SimpleNamespace(MATS=eval(re.search(r'^MATS = (\{.*?\})$', src, re.S | re.M).group(1)))      # no numpy inside Unreal
    mel = unreal.MaterialEditingLibrary; AT = unreal.AssetToolsHelpers.get_asset_tools(); MP = unreal.MaterialProperty; base = {}
    for k, code in CODE.items():
        n = 'M_Lob_' + k; m = unreal.load_asset(O + n) if L.does_asset_exist(O + n) else AT.create_asset(n, O[:-1], unreal.Material, unreal.MaterialFactoryNew()); mel.delete_all_material_expressions(m); m.set_editor_property('used_with_nanite', True)
        c = mel.create_material_expression(m, unreal.MaterialExpressionCustom); c.set_editor_property('output_type', unreal.CustomMaterialOutputType.CMOT_FLOAT4); c.set_editor_property('code', code); ins = []
        for q in ('UV', 'Color', 'Rough'): i = unreal.CustomInput(); i.set_editor_property('input_name', q); ins.append(i)
        c.set_editor_property('inputs', ins); mel.connect_material_expressions(mel.create_material_expression(m, unreal.MaterialExpressionTextureCoordinate), '', c, 'UV')
        v = mel.create_material_expression(m, unreal.MaterialExpressionVectorParameter); v.set_editor_property('parameter_name', 'Color'); mel.connect_material_expressions(v, '', c, 'Color')
        P = {}
        for q, d in (('Rough', .6), ('Metal', 0), ('Glow', .3)): P[q] = mel.create_material_expression(m, unreal.MaterialExpressionScalarParameter); P[q].set_editor_property('parameter_name', q); P[q].set_editor_property('default_value', d)
        mel.connect_material_expressions(P['Rough'], '', c, 'Rough'); mel.connect_material_property(P['Metal'], '', MP.MP_METALLIC)
        rgb, a = (mel.create_material_expression(m, unreal.MaterialExpressionComponentMask) for _ in 'xx')
        for e, on in ((rgb, 'rgb'), (a, 'a')): [e.set_editor_property(q, q in on) for q in 'rgba']; mel.connect_material_expressions(c, '', e, '')
        g = mel.create_material_expression(m, unreal.MaterialExpressionMultiply); mel.connect_material_expressions(rgb, '', g, 'A'); mel.connect_material_expressions(P['Glow'], '', g, 'B')
        mel.connect_material_property(rgb, '', MP.MP_BASE_COLOR); mel.connect_material_property(a, '', MP.MP_ROUGHNESS); mel.connect_material_property(g, '', MP.MP_EMISSIVE_COLOR); mel.recompile_material(m); L.save_loaded_asset(m); base[k] = m
    for n in NAMES:
        (col, ro, me) = lobby.MATS['lob' + n]; p = O + 'MI_lob' + n; i = unreal.load_asset(p) if L.does_asset_exist(p) else AT.create_asset('MI_lob' + n, O[:-1], unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
        mel.set_material_instance_parent(i, base[n if n in base else 'wall' if n == 'ceil' else 'plain']); mel.set_material_instance_vector_parameter_value(i, 'Color', unreal.LinearColor(*col, 1))
        for q, v in (('Rough', ro), ('Metal', me), ('Glow', GLOW.get(n, GLOW['*']))): mel.set_material_instance_scalar_parameter_value(i, q, v)
        mel.update_material_instance(i); L.save_loaded_asset(i)
    unreal.log_warning('GAME lobby materials %d' % len(lobby_slots()))
GLOW = {'*': .22, 'light': 9.0, 'steel': .1, 'dark': .1}      # part of the room's light is in the surfaces themselves: 6,000 halls cannot each have lamps
if __name__ == '__main__' or os.path.basename(sys.argv[0]) == 'lobby_mats.py':
    if 'assign' in sys.argv:
        S = lobby_slots(); k = 0
        for d in sys.argv[sys.argv.index('assign') + 1:]:
            for p in L.list_assets('/Game/' + d, recursive=True):
                if '/lob' not in p.replace('_lob', '/lob'): continue
                m = unreal.load_asset(p)
                if not isinstance(m, unreal.StaticMesh): continue
                for i, s in enumerate(m.static_materials):
                    if str(s.material_slot_name) in S: m.set_material(i, S[str(s.material_slot_name)]); k += 1
                L.save_loaded_asset(m)
        unreal.log_warning('GAME lobby materials put on %d meshes' % k)
    else: build()
