# Blender 4.3.2 exact full source triangle order; invoke in recovered input directory.
import bpy,json
D=json.load(open('source-head.json'));m=bpy.data.meshes.new('head')
m.from_pydata(D['vertices'],[],D['faces']);m.update();m.calc_loop_triangles()
json.dump({'full_source_triangles':[list(t.vertices) for t in m.loop_triangles]},open('protected-lineage.json','w'))
