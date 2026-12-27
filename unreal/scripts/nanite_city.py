# Nanite on every placed city mesh (SM6 only). The full mesh is kept as the fallback, because walking collision uses it.
# Console: py "<this file>" [folder under /Game ...] [save]     default: City CityCut CityModel Street ShopNames
import sys, time, unreal
SAVE = 'save' in sys.argv[1:]; D = [a for a in sys.argv[1:] if a != 'save'] or ['City', 'CityCut', 'CityHill', 'CityModel', 'CityOuter', 'Street', 'ShopNames']
sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem); t0 = time.time(); M = {}; skip = {}; n = had = 0
for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
    m = a.static_mesh_component.static_mesh if isinstance(a, unreal.StaticMeshActor) else None
    if m and m.get_path_name().split('/')[2] in D: M[m.get_path_name()] = m
for p, m in M.items():
    B = [s.material_interface.get_blend_mode() for s in m.static_materials if s.material_interface]
    if any(b not in (unreal.BlendMode.BLEND_OPAQUE, unreal.BlendMode.BLEND_MASKED) for b in B): skip[m.get_name()] = 1; continue
    ns = m.get_editor_property('nanite_settings')
    if ns.enabled and ns.fallback_target == unreal.NaniteFallbackTarget.PERCENT_TRIANGLES: had += 1; continue
    ns.enabled = True; ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES; ns.fallback_percent_triangles = 1.0
    sms.set_nanite_settings(m, ns, apply_changes=True); n += 1
    if SAVE: unreal.EditorAssetLibrary.save_loaded_asset(m)
unreal.log_warning('NANITE %s: %d turned on, %d already, %d see-through skipped %s, %.0f s' % (D, n, had, len(skip), list(skip)[:12], time.time() - t0))
