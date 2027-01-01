# Component-specific retained topology design: source skull/hand silhouette is important,
# interior spine/rib subdivisions and decorative trim carry lower triangle budgets.
import json
stats=[]
for o in parts:
 o.data.calc_loop_triangles();before=len(o.data.loop_triangles);name=o.name.lower()
 if before<24:continue
 if 'cc0 source fitted skull' in name:target=1600
 elif 'cc0 source fitted spine_' in name:target=max(20,int(before*.105))
 elif 'cc0 source fitted ripcage' in name:target=max(160,int(before*.16))
 elif 'cc0 source fitted' in name and ('metacarpal' in name or 'proximal' in name or 'distal' in name or 'middle.' in name or 'hand_center' in name):target=max(22,int(before*.19))
 elif 'cc0 fitted articulated' in name:target=max(72,int(before*.26))
 elif 'cc0 source fitted' in name:target=max(36,int(before*.19))
 elif 'edge trim' in name or 'thin forged rim' in name or 'stripe' in name or 'cuff' in name or 'trim' in name:target=max(16,int(before*.19))
 elif 'pauldron' in name or 'helmet' in name or 'toe cap' in name:target=max(64,int(before*.44))
 elif 'sword' in name or 'teal' in name:target=max(36,int(before*.40))
 else:target=max(28,int(before*.29))
 if target>=before:continue
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 d=o.modifiers.new('Component silhouette budget','DECIMATE');d.ratio=target/before
 bpy.ops.object.modifier_apply(modifier=d.name);o.select_set(False)
 o.data.calc_loop_triangles();stats.append({'name':o.name,'before':before,'after':len(o.data.loop_triangles),'target':target})
json.dump(stats,open('source_profile/mobile_stocky_components_receipt.json','w'),indent=2)
print('MOBILE_COMPONENT_REDUCTION',sum(x['before'] for x in stats),sum(x['after'] for x in stats),len(stats))
