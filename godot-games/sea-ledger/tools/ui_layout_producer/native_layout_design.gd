extends Control
## Reusable design-only Control builder, exact source profile/labels.
const Adapter=preload("res://tools/ui_layout_producer/native_theme_adapter.gd")
const LABEL_PATH="res://tools/ui_layout_producer/layout_labels.json"
var adapter: RefCounted
var f: Dictionary
var labels: Dictionary
var locale: String
var sample_mode: String
var buttons: Dictionary={}
var texts: Array[Dictionary]=[]
var targets: Array[Dictionary]=[]
var event_counts: Dictionary={}
func mount(a:RefCounted,mode:String,lang:String,screen:String) -> bool:
    adapter=a
    locale=lang;sample_mode=mode
    f=adapter.profile.breakpoints[screen]
    labels=JSON.parse_string(FileAccess.get_file_as_string(LABEL_PATH))[lang]
    size=Vector2(f.w,f.h)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    var bg:=TextureRect.new()
    bg.texture=load("res://assets/ui/frame/bg_%s.webp"%mode)
    bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
    bg.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var wash:=ColorRect.new();wash.color=Color8(7,11,13,63);wash.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(wash);wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var m:int=f.margin;var g:int=f.gap;var w:int=f.w;var h:int=f.h
    var header:int=f.header;var footer:int=f.footer;var small:=screen=="phone"
    panel(Rect2(m,m,w-2*m,header))
    txt(labels[mode],Rect2(m+14,m+3,int(w*.42),header-4),f.title_font,"text",HORIZONTAL_ALIGNMENT_LEFT,true)
    txt(labels.place,Rect2(int(w*.46),m+5,int(w*.26),header-8),f.sub_font,"muted",HORIZONTAL_ALIGNMENT_CENTER)
    txt(labels.balance,Rect2(int(w*.74),m+4,w-int(w*.74)-m-12,header-8),f.body_font,"accent",HORIZONTAL_ALIGNMENT_RIGHT)
    var sy:=m+header+g;var bottom:=h-m-footer;var bodyh:=bottom-sy-g
    var leftw:=roundi((w-2*m-g)*.57);var rightx:=m+leftw+g;var rightw:=w-m-rightx
    panel(Rect2(m,sy,leftw,bodyh));panel(Rect2(rightx,sy,rightw,bodyh))
    var titleh:=30 if small else 52
    txt(labels.trade_list if mode=="trade" else labels.quest_list,Rect2(m+12,sy+3,leftw-24,titleh-4),f.body_font,"accent",HORIZONTAL_ALIGNMENT_LEFT,true)
    txt(labels.details,Rect2(rightx+12,sy+3,rightw-24,titleh-4),f.body_font,"accent",HORIZONTAL_ALIGNMENT_LEFT,true)
    divider(Rect2(m+12,sy+titleh,leftw-24,1));divider(Rect2(rightx+12,sy+titleh,rightw-24,1))
    var rows:Array=labels[mode+"_rows"];var rh:int=f.row;var ry:=sy+titleh+8
    var col1:=int(leftw*.60);var col2:=int(leftw*.20)
    var headers:Array=[labels.price,labels.stock] if mode=="trade" else [labels.reward,labels.progress]
    txt(headers[0],Rect2(m+col1,ry,col2,20),f.sub_font,"muted",HORIZONTAL_ALIGNMENT_CENTER)
    txt(headers[1],Rect2(m+col1+col2,ry,leftw-col1-col2-10,20),f.sub_font,"muted",HORIZONTAL_ALIGNMENT_CENTER)
    ry+=22
    for i in range(rows.size()):
        var row:Array=rows[i]
        var rr:=Rect2(m+8,ry,leftw-16,rh)
        if i==0:
            panel(rr,true);divider(Rect2(m+8,ry+7,3,rh-14),true)
        txt(row[0],Rect2(m+18,ry+3,col1-23,rh-6),f.body_font)
        txt(row[1],Rect2(m+col1,ry,col2,rh),f.body_font,"accent" if i==0 else "text",HORIZONTAL_ALIGNMENT_CENTER)
        txt(row[2],Rect2(m+col1+col2,ry,leftw-col1-col2-10,rh),f.body_font,"muted",HORIZONTAL_ALIGNMENT_CENTER)
        # Real transparent Button hitbox over row; no state/economy callback.
        var rowhit:=Button.new()
        rowhit.position=rr.position;rowhit.size=rr.size;rowhit.focus_mode=Control.FOCUS_NONE
        for style in ["normal","hover","pressed","focus","disabled"]:
            rowhit.add_theme_stylebox_override(style,StyleBoxEmpty.new())
        add_child(rowhit);register_button("row_"+str(i),rowhit,rr)
        ry+=rh+3
    var tx:=rightx+12;var tw:=rightw-24;var ty:=sy+titleh+8
    txt(rows[0][0],Rect2(tx,ty,tw,30 if small else 44),f.body_font+3,"text",HORIZONTAL_ALIGNMENT_LEFT,true)
    ty+=32 if small else 48
    txt(labels[mode+"_desc"],Rect2(tx,ty,tw,24 if small else 38),f.sub_font,"muted")
    ty+=29 if small else 44;divider(Rect2(tx,ty,tw,1));ty+=9
    txt(labels.price if mode=="trade" else labels.reward,Rect2(tx,ty,tw*.51,24 if small else 35),f.sub_font,"muted")
    txt(rows[0][1],Rect2(tx+int(tw*.51),ty,tw-int(tw*.51),24 if small else 35),f.body_font,"accent",HORIZONTAL_ALIGNMENT_RIGHT)
    ty+=27 if small else 40
    txt(labels.stock if mode=="trade" else labels.progress,Rect2(tx,ty,tw*.51,24 if small else 35),f.sub_font,"muted")
    txt(rows[0][2],Rect2(tx+int(tw*.51),ty,tw-int(tw*.51),24 if small else 35),f.body_font,"text",HORIZONTAL_ALIGNMENT_RIGHT)
    ty+=27 if small else 42
    if mode=="trade":
        var side:=44 if small else 56;var qgap:=5 if small else 10;var valw:=30 if small else 48
        var qx:=tx+tw-2*side-2*qgap-valw
        txt(labels.qty,Rect2(tx,ty,maxi(40,qx-tx-5),side),f.sub_font,"muted")
        round_button("quantity_minus",Rect2(qx,ty,side,side),"-")
        txt("3",Rect2(qx+side+qgap,ty,valw,side),f.body_font,"accent",HORIZONTAL_ALIGNMENT_CENTER)
        round_button("quantity_plus",Rect2(qx+side+qgap+valw+qgap,ty,side,side),"+")
        if not small:
            ty+=side+18;divider(Rect2(tx,ty,tw,1));ty+=10
            txt(labels.total,Rect2(tx,ty,tw/2.0,40),f.body_font,"muted")
            txt("144",Rect2(tx+tw/2.0,ty,tw/2.0,40),f.title_font-6,"accent",HORIZONTAL_ALIGNMENT_RIGHT,true)
    else:
        var track:=Panel.new();track.position=Vector2(tx,ty+5);track.size=Vector2(tw,8 if small else 12);track.mouse_filter=Control.MOUSE_FILTER_IGNORE
        var sb:=StyleBoxFlat.new();sb.bg_color=Color8(39,35,27);sb.border_color=adapter.col("border");sb.set_border_width_all(1);sb.set_corner_radius_all(5);track.add_theme_stylebox_override("panel",sb);add_child(track)
    var fy:=h-m-footer+4;var bh:=44 if small else 56
    bar("close",Rect2(m,fy,144 if small else 200,bh),labels.close,false)
    if mode=="trade":
        var bw:=150 if small else 250
        bar("sell",Rect2(w-m-2*bw-g,fy,bw,bh),labels.sell,false)
        bar("buy",Rect2(w-m-bw,fy,bw,bh),labels.buy,true)
    else:
        var bw:=180 if small else 270
        bar("accept",Rect2(w-m-bw,fy,bw,bh),labels.accept,true)
    txt(labels.sample,Rect2(m+(158 if small else 220),fy,140 if small else 240,bh),f.sub_font,"muted",HORIZONTAL_ALIGNMENT_CENTER)
    if small and mode=="trade":txt(labels.total+" 144",Rect2(m+308,fy,146,bh),f.sub_font,"accent",HORIZONTAL_ALIGNMENT_CENTER)
    return true
func panel(r:Rect2,selected:=false)->void:
    var p:=Panel.new();p.position=r.position;p.size=r.size;p.mouse_filter=Control.MOUSE_FILTER_IGNORE;p.add_theme_stylebox_override("panel",adapter.panel_style(selected));add_child(p)
func divider(r:Rect2,accent:=false)->void:
    var c:=ColorRect.new();c.position=r.position;c.size=r.size;c.color=adapter.col("accent" if accent else "divider");c.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(c)
func txt(text:String,r:Rect2,px:int,color:="text",align:=HORIZONTAL_ALIGNMENT_LEFT,title:=false)->Label:
    var l:=Label.new();l.text=text;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    var ft:Font=adapter.type_font(locale,title)
    var minimum:=maxi(12,px-4)
    while px>minimum and (ft.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-2 or ft.get_height(px)>r.size.y-2):px-=1
    l.add_theme_font_override("font",ft);l.add_theme_font_size_override("font_size",px)
    l.add_theme_color_override("font_color",adapter.col(color))
    add_child(l);l.position=r.position;l.size=r.size
    texts.append({"node":l,"box":r,"font":ft,"px":px,"text":text})
    return l
func bar(role:String,r:Rect2,text:String,primary:bool)->void:
    var b:Button=adapter.make_bar("bar_primary" if primary else "bar_secondary",text,r,locale,f.button_font)
    add_child(b);register_button(role,b,r)
func round_button(role:String,r:Rect2,text:String)->void:
    var b:TextureButton=adapter.make_round("round_sub",text,r,locale,f.button_font+2)
    add_child(b);register_button(role,b,r)
func register_button(role:String,b:BaseButton,r:Rect2)->void:
    buttons[role]=b;targets.append({"role":role,"node":b,"box":r});event_counts[role]=0
    b.pressed.connect(func():event_counts[role]+=1)
func validate()->Dictionary:
    var errors:Array=[];var min_target:=9999.0
    for i in range(targets.size()):
        var a:Dictionary=targets[i];var n:Control=a.node;var r:=n.get_rect()
        min_target=minf(min_target,minf(r.size.x,r.size.y))
        if not Rect2(Vector2.ZERO,size).encloses(r) or r.size.x<44 or r.size.y<44 or r!=a.box:errors.append("target "+a.role+" "+str(r))
        for j in range(i):
            var prior:Control=targets[j].node
            if r.intersects(prior.get_rect()):errors.append("overlap "+a.role+" "+targets[j].role)
        if n is Button and n.text!="":
            var font:Font=n.get_theme_font("font");var px:int=n.get_theme_font_size("font_size")
            if font.get_string_size(n.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-8 or font.get_height(px)>r.size.y-8:errors.append("button text "+n.text)
    for v in texts:
        var n:Label=v.node;var r:Rect2=v.box;var font:Font=v.font
        if not n.get_rect().position.is_equal_approx(r.position) or not n.get_rect().size.is_equal_approx(r.size) or n.get_minimum_size().x>r.size.x+0.05 or n.get_minimum_size().y>r.size.y+0.05:errors.append("label rect "+v.text+" "+str(n.get_rect())+" expected "+str(r))
        for ch in v.text:
            if not font.has_char(ch.unicode_at(0)):errors.append("glyph "+ch+" in "+v.text)
    return {"errors":errors,"target_count":targets.size(),"text_count":texts.size(),"min_target":min_target}
