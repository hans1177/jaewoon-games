extends RefCounted
## Optional source-only owner regional banner sample. Not a historical ensign.
## Explicit player ownership + exact source & verified nonblank owner asset required.
const PINS := {
    "jahazi":{"sha":"174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934","node":"jahazi teak masts sloped yards","z_up":true,"x":-.16741732,"top":9.315,"bottom":9.05,"long":-.09052052,"ref":9.348451,"slope":.46/8.75,"fly":.46,"wave":.035},
    "kotia":{"sha":"61c0b2ad2b55146f50e6ec02d227442189cc75ccf3bfd865f31e978346f47f82","node":"kotia teak masts sloped yards","z_up":true,"x":-.1772653955,"top":9.57,"bottom":9.37,"long":-.62877,"ref":9.59867,"slope":.38/8.92,"fly":.38,"wave":.025},
    "kadirga":{"sha":"3cf20503f3257c276d7a74fbb19b4419290c5c03ebf2d20e94a24dea9ff49915","node":"kadirga wood","z_up":false,"x":-.1379,"top":9.06,"bottom":8.69,"long":1.90523,"ref":9.09827,"slope":-.30/7.78,"fly":.62,"wave":.045}}
const CATALOG=preload("res://tools/ship_flag_samples/owner_symbol_catalog.gd")
## Preferred reviewed entry point for a caller which has proven this is the
## player's own vessel. The passed object must be the actual GameState singleton
## in integration, not an NPC/port-derived owner.
static func apply_verified_player_state(model: Node3D, source_path: String, ship_id: String, state: Object, is_player_owner: bool) -> MeshInstance3D:
    if CATALOG.texture_for_player_state(state,is_player_owner)==null:
        return null
    return apply_verified_player(model,source_path,ship_id,state.get("nation_id"),is_player_owner)

static func apply_verified_player(model: Node3D, source_path: String, ship_id: String, owner_nation: String, is_player_owner: bool) -> MeshInstance3D:
    if not is_player_owner or not PINS.has(ship_id):
        return null
    var p: Dictionary=PINS[ship_id]
    if not FileAccess.file_exists(source_path) or FileAccess.get_sha256(source_path)!=p.sha:return null
    var mast := model.find_child(p.node,true,false) as MeshInstance3D
    if mast==null or mast.get_node_or_null("OwnerRegionalBanner")!=null:return null
    var tex:=CATALOG.texture_for_owner(owner_nation,is_player_owner)
    if tex==null:return null
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for v_idx in 8:
        for u_idx in 16:
            for corner in [Vector2i(u_idx,v_idx),Vector2i(u_idx,v_idx+1),Vector2i(u_idx+1,v_idx),Vector2i(u_idx+1,v_idx),Vector2i(u_idx,v_idx+1),Vector2i(u_idx+1,v_idx+1)]:
                var u:=float(corner.x)/16.0
                var v:=float(corner.y)/8.0
                var h:=lerpf(p.top,p.bottom,v)
                var longitudinal: float=p.long+(h-p.ref)*p.slope+p.fly*u
                # Exact measured mast-side line. Static cloth curves away from source geometry.
                var x: float=p.x-p.wave*u*(.5+.5*sin(u*TAU*1.15+v*.6))
                st.set_uv(Vector2(u,v))
                st.add_vertex(Vector3(x,longitudinal,h) if p.z_up else Vector3(x,h,longitudinal))
    st.generate_normals()
    st.index()
    var obj:=MeshInstance3D.new()
    obj.name="OwnerRegionalBanner"
    obj.mesh=st.commit()
    var mat:=StandardMaterial3D.new()
    mat.albedo_texture=tex
    mat.roughness=.93
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    obj.material_override=mat
    obj.set_meta("owner_region",owner_nation)
    mast.add_child(obj)
    return obj
