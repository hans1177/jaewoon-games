extends SceneTree
const Land=preload("res://scripts/port_land.gd")
const Composer=preload("res://tools/port_terrain_composer.gd")
func _initialize():
	for pid in ["lisbon","amsterdam","bergen","canton","aden","osaka"]:
		for low in [true,false]:
			var city=Node3D.new()
			var n=FastNoiseLite.new()
			n.seed=hash(pid)%100000
			n.frequency=0.006
			n.fractal_octaves=4
			var r=RandomNumberGenerator.new()
			r.seed=hash(pid)
			Land.far_land(city,Land.spec(pid),n,r,low,ShaderMaterial.new())
			var old=city.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var neutral=Composer.compose(city,{})
			assert(neutral.changedVertices==0 and neutral.retainedForest==neutral.existingForest)
			neutral.preview.free()
			assert(Composer.compose(city,{"brushes":[{"x":0,"z":100,"radius":100,"height":30}]}).decision=="HOLD_INVALID_SETTINGS")
			var q=Composer.compose(city,{"relief":1.12,"slope":1.3,"density":0.8,"weathering":1.1,"brushes":[{"x":120,"z":680,"radius":180,"height":20}]})
			if q.decision=="STAGED_GEOMETRY_REVIEW_ONLY":
				assert(q.protectedChangedVertices==0)
				assert(old==city.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
				assert(q.retainedForest<=q.existingForest)
				assert(q.maxGroundOffsetError<0.0001)
				q.preview.free()
				q.erase("preview")
				q.erase("mesh")
			print(pid," ",low," ",JSON.stringify(q))
			city.free()
	quit()
