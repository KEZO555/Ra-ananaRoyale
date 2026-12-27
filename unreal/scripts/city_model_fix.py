# City model meshes: Nanite on with the full mesh as fallback (collision uses it; the reduced fallback broke the thin windows), no generated LODs. Console: py "<this file>".
import sys, unreal
DIRS = sys.argv[1:] or ['/Game/CityModel']
sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem); info = []
for p in [a for d in DIRS if unreal.EditorAssetLibrary.does_directory_exist(d) for a in unreal.EditorAssetLibrary.list_assets(d, recursive=True)]:
    m = unreal.load_asset(p)
    if not isinstance(m, unreal.StaticMesh): continue
    ns = m.get_editor_property('nanite_settings'); before = (ns.enabled, sms.get_lod_count(m))
    ns.enabled = True; ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES; ns.fallback_percent_triangles = 1.0; sms.set_nanite_settings(m, ns, apply_changes=True)   # rebuilds the mesh
    if sms.get_lod_count(m) > 1: sms.remove_lods(m)
    unreal.EditorAssetLibrary.save_loaded_asset(m); info.append(before)
unreal.log_warning('CITY MODEL FIX: %d meshes, nanite before %d, lods>1 before %d' % (len(info), sum(1 for a, b in info if a), sum(1 for a, b in info if b > 1)))
