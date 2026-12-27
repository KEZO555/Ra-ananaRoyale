# No distance fields for the rest of the city: those meshes are excluded from distance-field lighting anyway (no_df.py), and building the fields takes over an hour.
# ed.sh:  "df_off.py [folder ...]"   default CityOuter CityHill. import_outer.py already does this for what it imports.
import sys, time, unreal
sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem); EAL = unreal.EditorAssetLibrary; t = time.time(); n = 0
for d in sys.argv[1:] or ['CityOuter', 'CityHill']:
    for p in EAL.list_assets('/Game/' + d, recursive=True):
        m = unreal.load_asset(p)
        if not isinstance(m, unreal.StaticMesh): continue
        b = sms.get_lod_build_settings(m, 0)
        if b.distance_field_resolution_scale == 0: continue
        b.distance_field_resolution_scale = 0.0; sms.set_lod_build_settings(m, 0, b); EAL.save_loaded_asset(m); n += 1
        if n % 500 == 0: unreal.log_warning('GAME df off %d, %.0f s' % (n, time.time() - t))
unreal.log_warning('GAME df off %d meshes, %.0f s' % (n, time.time() - t))
