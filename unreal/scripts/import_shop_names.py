# Import unreal/shop-names.glb (tools/facade/shop_names.py) and show it instead of the old boards (mesh_928). Console: py "<this file>".
import os, unreal
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); DST = '/Game/ShopNames'
t = unreal.AssetImportTask()
for k, v in (('filename', os.path.join(ROOT, 'unreal', 'shop-names.glb')), ('destination_path', DST), ('automated', True), ('replace_existing', True), ('save', True)): t.set_editor_property(k, v)
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
m = next(x for x in (unreal.load_asset(p) for p in unreal.EditorAssetLibrary.list_assets(DST, recursive=True)) if isinstance(x, unreal.StaticMesh))
old = next((x for x in (unreal.load_asset(p) for p in unreal.EditorAssetLibrary.list_assets('/Game/City', recursive=True) if p.endswith('.mesh_928')) if isinstance(x, unreal.StaticMesh)), None)
sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
ns = m.get_editor_property('nanite_settings'); ns.enabled = True; ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES; ns.fallback_percent_triangles = 1.0; sms.set_nanite_settings(m, ns, apply_changes=True)
if old: m.set_material(0, old.get_material(0))
unreal.EditorAssetLibrary.save_loaded_asset(m)
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); n = 0
for a in eas.get_all_level_actors():
    s = a.static_mesh_component.static_mesh if isinstance(a, unreal.StaticMeshActor) else None
    if a.get_actor_label() == 'shop_names' or (s and s.get_name() in ('mesh_928', 'mesh_928_cut')): eas.destroy_actor(a); n += 1
a = eas.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
a.set_actor_label('shop_names'); a.set_folder_path('ShopNames'); c = a.static_mesh_component; c.set_static_mesh(m)
c.set_collision_profile_name('NoCollision');   # the import gives this one mesh a simple hull over the whole city: it blocked the PlayerStart (set_collision_enabled alone did not hold)
c.set_editor_property('affect_distance_field_lighting', False)
unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
unreal.log_warning('SHOP NAMES: placed, %d old removed, material %s, bounds %s' % (n, m.get_material(0).get_name(), m.get_bounds().box_extent.to_tuple()))
