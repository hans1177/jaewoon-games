extends Control
const Adapter=preload("res://tools/ui_layout_producer/native_theme_adapter.gd")
const Design=preload("res://tools/ui_layout_producer/native_layout_design.gd")
var adapter
var data:Dictionary={}
func _ready()->void:
    adapter=Adapter.new()
    if not adapter.ready_assets():print("HOLD pins");get_tree().quit(2);return
    for mode in ["trade","quest"]:
        for lang in ["ko","en","ja","zh_CN"]:
            for screen in ["desktop","phone"]:
                var f:Dictionary=adapter.profile.breakpoints[screen]
                get_window().size=Vector2i(f.w,f.h)
                var d:=Design.new();add_child(d);d.mount(adapter,mode,lang,screen)
                for i in 3:await get_tree().process_frame
                var result:=d.validate()
                var name: String=mode+"_"+lang+"_"+screen
                print("VALIDATE ",name," ",JSON.stringify(result))
                if not result.errors.is_empty():get_tree().quit(3);return
                await capture(name)
                if name=="trade_ko_phone":
                    var b:BaseButton=d.buttons.buy
                    var start:int=d.event_counts.buy
                    press(b,true);await get_tree().process_frame
                    if not b.button_pressed:print("DOWN FAIL");get_tree().quit(4);return
                    await capture("trade_ko_phone_gold_down")
                    press(b,false);await get_tree().process_frame
                    if d.event_counts.buy!=start+1:print("PRESS FAIL");get_tree().quit(5);return
                    var round:BaseButton=d.buttons.quantity_plus
                    var rstart:int=d.event_counts.quantity_plus
                    press(round,true);await get_tree().process_frame
                    if not round.button_pressed:get_tree().quit(6);return
                    await capture("trade_ko_phone_round_down")
                    press(round,false);await get_tree().process_frame
                    if d.event_counts.quantity_plus!=rstart+1:get_tree().quit(7);return
                    round.disabled=true
                    await capture("trade_ko_phone_round_off")
                    press(round,true);press(round,false);await get_tree().process_frame
                    if d.event_counts.quantity_plus!=rstart+1:get_tree().quit(8);return
                    print("LOCAL EVENTS gold once, round once, disabled ignored: PASS")
                data[name]=result
                d.free()
                await get_tree().process_frame
    var f:=FileAccess.open("res://proof/native_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(data,"  "))
    get_tree().quit(0)
func press(b:BaseButton,down:bool)->void:
    var e:=InputEventMouseButton.new()
    e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=b.get_global_rect().get_center();e.global_position=e.position
    get_viewport().push_input(e,true)
func capture(label:String)->void:
    for i in 3:await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img:=get_viewport().get_texture().get_image()
    print("CAPTURE ",label," ",img.get_size()," ",img.save_png("res://proof/"+label+".png"))
