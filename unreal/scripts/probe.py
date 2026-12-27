import unreal
out=[]
for n in dir(unreal):
    if n.startswith('GeometryScript') and not n.startswith('GeometryScript_') and 'Library' not in n: continue
    c=getattr(unreal,n)
    ms=[m for m in dir(c) if any(k in m for k in ('in_box','delete_selected','delete_triangle','transform_mesh','select_mesh','get_mesh_bounding','copy_mesh_from_static_mesh','copy_mesh_to_static_mesh','set_material'))]
    if ms: out.append(n+': '+', '.join(ms))
open(__file__.replace('probe.py','probe.txt'),'w').write('\n'.join(out))
