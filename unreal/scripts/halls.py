# The entrance halls (data/lobbies-*.json, made by tools/facade/lobby.py), while playing; run by game_rules.py after soldier.py.
#   BP_RaananaLamp   a lamp without shadows      BP_RaananaHalls  hangs 8 lamps in the halls nearest to the player, and tells the player when there is an upgrade bench within reach
import json, os, unreal
O = '/Game/Raanana/'; L = unreal.EditorAssetLibrary; B = unreal.BlueprintEditorLibrary; log = unreal.log_warning; T = B.get_basic_type_by_name
D = unreal.get_default_object(unreal.BlueprintDslToolset); ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
def make(name, parent, members=()):
    p = O + name; z = unreal.load_asset(p) if L.does_asset_exist(p) else B.create_blueprint_asset_with_parent(p, parent); have = [str(x).split('.')[-1] for x in B.list_member_variable_names(z)]
    for n, t in members:
        if n not in have: B.add_member_variable(z, n, t)
    B.compile_blueprint(z); return z
cdo = lambda n: unreal.get_default_object(L.load_blueprint_class(O + n))
z = make('BP_RaananaLamp', unreal.PointLight); c = cdo('BP_RaananaLamp').point_light_component
for k, v in (('mobility', unreal.ComponentMobility.MOVABLE), ('intensity_units', unreal.LightUnits.LUMENS), ('intensity', 170.0), ('attenuation_radius', 900.0), ('light_color', unreal.Color(r=255, g=226, b=184, a=255)), ('cast_shadows', False), ('source_radius', 20.0), ('volumetric_scattering_intensity', 0.0)):
    try: c.set_editor_property(k, v)
    except Exception as e: log('RULES lamp %s: %s' % (k, e))
B.compile_blueprint(z); L.save_asset(O + 'BP_RaananaLamp', False)
VEC = B.get_struct_type(unreal.Vector.static_struct()); arr = B.get_array_type; r, i = T('real'), T('int'); LAMP = B.get_object_reference_type(L.load_blueprint_class(O + 'BP_RaananaLamp')); SO = O + 'BP_RaananaSoldier'
z = make('BP_RaananaHalls', unreal.Actor, (('Halls', arr(VEC)), ('Benches', arr(VEC)), ('Close', arr(VEC)), ('Lamps', arr(LAMP)), ('Cand', arr(VEC)), ('At', i), ('Best', r), ('BestK', i), ('Bench', VEC), ('BenchD', r), ('Here', VEC), ('Lit', i)))
res = D.call_method('Write', (O + 'BP_RaananaHalls.BP_RaananaHalls', '''(event `self.ReceiveBeginPlay`
  (set `self.BenchD` 9999999.0)
  (for _i (range 8)
    (bind _l (`|SpawnActorFromClass` "%(o)sBP_RaananaLamp.BP_RaananaLamp_C" (`KismetMathLibrary.MakeTransform` (0 0 -90000)) "AlwaysSpawn"))
    (`KismetArrayLibrary.Array_Add` (`self.Lamps`) _l)))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (bind (_me _ok) (cast `%(so)s` (`GameplayStatics.GetPlayerPawn` 0) :!pure true))
  (if _ok
    (set `self.Here` (`Actor.K2_GetActorLocation` _me))
    (if (< (`KismetMathLibrary.Vector_Distance` (`self.Here`) (`self.Bench`)) 230.0) (set `%(so)s.BenchAt` _me (`KismetSystemLibrary.GetGameTimeInSeconds`)))
    (for _n (range 300)
      (if (< (`self.At`) (`KismetArrayLibrary.Array_Length` (`self.Halls`)))
        (if (< (`KismetMathLibrary.Vector_Distance` (`|GetArrayItem` (`self.Halls`) (`self.At`)) (`self.Here`)) 4500.0)
          (`KismetArrayLibrary.Array_Add` (`self.Cand`) (`|GetArrayItem` (`self.Halls`) (`self.At`))))
        (set `self.At` (+ (`self.At`) 1))))
    (if (>= (`self.At`) (`KismetArrayLibrary.Array_Length` (`self.Halls`)))
      ; once round: the lamps go to the nearest halls, one by one
      (set `self.At` 0) (set `self.Lit` 0)
      (for _k (`self.Lamps`)
        (set `self.Best` 9999999.0) (set `self.BestK` -1)
        (for _c (range (`KismetArrayLibrary.Array_Length` (`self.Cand`)))
          (bind _d (`KismetMathLibrary.Vector_Distance` (`|GetArrayItem` (`self.Cand`) _c) (`self.Here`)))
          (if (< _d (`self.Best`)) (set `self.Best` _d) (set `self.BestK` _c)))
        (if (>= (`self.BestK`) 0)
          (`Actor.K2_SetActorLocation` _k (`|GetArrayItem` (`self.Cand`) (`self.BestK`)) false true) (set `self.Lit` (+ (`self.Lit`) 1))
          (`KismetArrayLibrary.Array_Remove` (`self.Cand`) (`self.BestK`))
          (else (`Actor.K2_SetActorLocation` _k (0 0 -90000) false true))))
      (`KismetArrayLibrary.Array_Clear` (`self.Cand`))
      (`KismetArrayLibrary.Array_Clear` (`self.Close`)) (set `self.BenchD` 9999999.0)
      (for _b (`self.Benches`)
        (bind _bd (`KismetMathLibrary.Vector_Distance` _b (`self.Here`)))
        (if (< _bd 17000.0) (`KismetArrayLibrary.Array_Add` (`self.Close`) _b))
        (if (< _bd (`self.BenchD`)) (set `self.BenchD` _bd) (set `self.Bench` _b))))))''' % dict(o=O, so=SO), 'EventGraph'))
log('RULES write halls %s compiled %s' % (str(res)[:1200] if 'FAILED' in str(res) else 'ok', B.compile_blueprint(z)))
H = [h for f in ('m', 'c', '0', '1', '2', '3') for h in json.load(open(ROOT + '/data/lobbies-%s.json' % f)).values()]; V3 = unreal.Vector; c = cdo('BP_RaananaHalls')
c.set_editor_property('Halls', [V3(h['mid'][0] * 100, h['mid'][1] * 100, (h['y'] + h['h'] - .45) * 100) for h in H]); c.set_editor_property('Benches', [V3(h['bench'][0] * 100, h['bench'][1] * 100, h['y'] * 100 + 95) for h in H if h['bench']])
k = c.get_editor_property('primary_actor_tick'); k.set_editor_property('start_with_tick_enabled', True); c.set_editor_property('primary_actor_tick', k)
log('RULES halls %d, benches %d, saved %s' % (len(H), sum(bool(h['bench']) for h in H), L.save_asset(O + 'BP_RaananaHalls', False)))
