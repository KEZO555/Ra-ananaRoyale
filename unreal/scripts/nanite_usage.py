# Saves the material instances of newly imported Nanite meshes again: the editor marks them "used with Nanite" when it draws them, and the game shows a grey
# checker instead of an unmarked one. ed.sh "nanite_usage.py [folder ...]"   (needs the renderer, no -nullrhi)
import sys, unreal
EAL = unreal.EditorAssetLibrary; mel = unreal.MaterialEditingLibrary; n = 0
for d in sys.argv[1:] or ['CityOuter', 'Raanana/Chute']:
    for p in EAL.list_assets('/Game/' + d, recursive=True):
        m = unreal.load_asset(p)
        if isinstance(m, unreal.StaticMesh) and d.startswith('Raanana'):   # not in the level: place it for a moment, so that it is marked too
            ns = m.get_editor_property('nanite_settings')
            if ns.enabled: ns.enabled = False; unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem).set_nanite_settings(m, ns, apply_changes=True); EAL.save_loaded_asset(m)      # 350 triangles need no Nanite
        if isinstance(m, unreal.MaterialInstanceConstant): mel.update_material_instance(m); n += bool(EAL.save_loaded_asset(m, only_if_is_dirty=False))
for p in ['/Game/Raanana/M_Tracer', '/Game/Raanana/M_Frag']:      # own materials on the engine's (Nanite) shapes
    if EAL.does_asset_exist(p): mel.set_material_usage(unreal.load_asset(p), unreal.MaterialUsage.MATUSAGE_NANITE); EAL.save_asset(p, False)
unreal.log_warning('GAME nanite usage: %d material instances saved' % n)
