extends RefCounted
## Optional design-only adapter. No runtime caller. Exact draft assets or HOLD.
const PROFILE_PATH := "res://tools/ui_layout_producer/ui_layout_profile.json"
var profile: Dictionary
var texture_cache: Dictionary = {}
var font_cache: Dictionary = {}
func _init() -> void:
    profile=JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
func ready_assets() -> bool:
    if profile.is_empty() or not profile.has("pinned_assets"):return false
    for path in profile.pinned_assets:
        var full: String="res://"+path
        if not FileAccess.file_exists(full):return false
        var bytes:=FileAccess.get_file_as_bytes(full)
        var header: PackedByteArray=("blob %d"%bytes.size()).to_utf8_buffer()
        header.append(0)
        var hash:=HashingContext.new()
        hash.start(HashingContext.HASH_SHA1);hash.update(header);hash.update(bytes)
        if hash.finish().hex_encode()!=profile.pinned_assets[path]:
            push_warning("HOLD changed exact asset "+path);return false
    return true
func col(key: String) -> Color:
    var a: Array=profile.palette[key]
    return Color8(int(a[0]),int(a[1]),int(a[2]),int(a[3]))
func type_font(lang:String,title:=false) -> Font:
    var key:=lang+":"+str(title)
    if font_cache.has(key):return font_cache[key]
    var t:Dictionary=profile.typography
    var names: Array=(t.title.duplicate() if title and lang in ["ko","en"] else [t.body[lang]])
    names.append(t.body[lang]);names.append_array(t.fallback)
    var unique: Array[String]=[]
    for n in names:
        if not unique.has(n):unique.append(n)
    var base:=load("res://assets/fonts/"+unique[0]).duplicate() as FontFile
    var fallback: Array[Font]=[]
    for i in range(1,unique.size()):
        fallback.append(load("res://assets/fonts/"+unique[i]) as FontFile)
    base.fallbacks=fallback
    font_cache[key]=base
    return base
func panel_style(selected:=false) -> StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=col("selection" if selected else "panel")
    box.border_color=col("border")
    box.set_border_width_all(1)
    box.set_corner_radius_all(8 if selected else 10)
    return box
func texture(role:String,state:String,scaled_height:=0) -> Texture2D:
    if not profile.states.has(role) or not profile.states[role].has(state) or profile.states[role][state]==null:return null
    var rel:String=profile.states[role][state]
    var key:=rel+":"+str(scaled_height)
    if texture_cache.has(key):return texture_cache[key]
    var tex:=load("res://assets/ui/frame/"+rel) as Texture2D
    if tex==null:return null
    if scaled_height>0:
        var img:=tex.get_image()
        var w:=roundi(float(tex.get_width())*scaled_height/tex.get_height())
        img.resize(w,scaled_height,Image.INTERPOLATE_LANCZOS)
        tex=ImageTexture.create_from_image(img)
    texture_cache[key]=tex
    return tex
func bar_style(role:String,state:String,height:int) -> StyleBoxTexture:
    var sh:=mini(128,height)
    var tex:=texture(role,state,sh)
    if tex==null:return null
    var out:=StyleBoxTexture.new()
    out.texture=tex
    var corner:=roundi(48.0*sh/128.0)
    for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
        out.set_texture_margin(side,corner)
        # Source nine-slice margin is visual; text content padded independently.
        out.set_content_margin(side,4)
    out.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
    out.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
    return out
func make_bar(role:String,text:String,rect:Rect2,lang:String,font_px:int) -> Button:
    var b:=Button.new()
    b.text=text;b.position=rect.position;b.size=rect.size
    b.custom_minimum_size=Vector2(44,44)
    var normal:=bar_style(role,"on",int(rect.size.y))
    var pressed:=bar_style(role,"down",int(rect.size.y))
    if normal==null or pressed==null:return null
    b.add_theme_stylebox_override("normal",normal)
    b.add_theme_stylebox_override("hover",normal)
    b.add_theme_stylebox_override("pressed",pressed)
    # No fabricated bar off texture; this review creates enabled bars only.
    b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
    b.add_theme_font_override("font",type_font(lang))
    b.add_theme_font_size_override("font_size",font_px)
    for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        b.add_theme_color_override(k,col("text"))
    b.focus_mode=Control.FOCUS_NONE
    return b
func make_round(role:String,text:String,rect:Rect2,lang:String,font_px:int) -> TextureButton:
    var b:=TextureButton.new()
    b.position=rect.position;b.size=rect.size;b.custom_minimum_size=Vector2(44,44)
    b.ignore_texture_size=true;b.stretch_mode=TextureButton.STRETCH_SCALE
    b.texture_normal=texture(role,"on");b.texture_hover=b.texture_normal
    b.texture_pressed=texture(role,"down");b.texture_disabled=texture(role,"off")
    if b.texture_normal==null or b.texture_pressed==null or b.texture_disabled==null:return null
    b.focus_mode=Control.FOCUS_NONE
    var l:=Label.new();l.text=text;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_override("font",type_font(lang));l.add_theme_font_size_override("font_size",font_px)
    l.add_theme_color_override("font_color",col("text"));l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    b.add_child(l);l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return b
