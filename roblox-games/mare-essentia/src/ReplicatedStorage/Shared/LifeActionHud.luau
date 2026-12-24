--!nonstrict
-- Shared fishing/hunting action geometry. No input, reward, timing or phase changes.
local MobileUI = require(script.Parent.MobileUI)
local Hud = {}
local function rect(x,y,w,h) return {x=x,y=y,w=w,h=h} end
function Hud.compute(width,height,fish)
 local edge,gap=MobileUI.BattleEdge,MobileUI.Gap*2
 local compact=width<520 or height<=MobileUI.ShortHeight
 local primary=(if compact then MobileUI.AttackCompact else MobileUI.AttackNormal)+(if fish then 16 else 0)
 local dodge=if compact then MobileUI.DodgeCompact else MobileUI.DodgeNormal
 local aux=if compact then MobileUI.AuxCompact else MobileUI.AuxNormal
 local px,py=width-edge-primary,height-edge-primary
 local quitW=if compact then (if fish then 84 else 88) else (if fish then 92 else 96)
 local quitY=if compact then 36 else 42
 local titleW=math.floor(width*.54)-edge
 local titleY,titleH=if compact then 4 else 8,if compact then 26 else 30
 local infoW=width-quitW-edge*3
 local result={
  compact=compact,
  primary=rect(px,py,primary,primary),
  quit=rect(width-edge-quitW,quitY,quitW,MobileUI.TouchMin),
  title=rect(edge,titleY,titleW,titleH),
  timer=rect(edge+titleW+gap,titleY,width-titleW-edge*2-gap,titleH),
 }
 if fish then
  result.hint=rect(edge,quitY,infoW,40)
  local gaugeW=math.min(300,px-edge-gap)
  local gaugeX=math.clamp(math.floor((width-gaugeW)/2),edge,px-gap-gaugeW)
  result.power=rect(gaugeX,height-edge-14,gaugeW,14)
  result.reel=rect(gaugeX,height-edge-22,gaugeW,22)
  result.toast=rect(edge,quitY+MobileUI.TouchMin+gap,width-edge*2,if compact then 32 else 36)
 else
  result.dodge=rect(width-edge-dodge,py-gap-dodge,dodge,dodge)
  result.breath=rect(px-gap-aux,py-math.floor(aux*.30),aux,aux)
  local stickSize=math.clamp(math.floor(math.min(width,height)*.35),MobileUI.StickMin,150)
  result.stick=rect(edge,height-edge-stickSize,stickSize,stickSize)
  result.knob=math.floor(stickSize*.42)
  local hpY,infoY,windY,coverY,trackY,toastY=if compact then 30 else 38,if compact then 48 else 60,if compact then 72 else 88,if compact then 90 else 110,if compact then 108 else 132,if compact then 126 else 154
  result.hp=rect(edge,hpY,math.min(infoW,120),if compact then 18 else 22)
  result.info=rect(edge,infoY,infoW,if compact then 24 else 28)
  result.wind=rect(edge,windY,infoW,if compact then 18 else 22)
  -- Clue/cover notices stay compact in the same legal centered hint region.
  -- A translucent track plaque must never span the entire view on wide displays.
  local coverW=math.min(infoW,if compact then 240 else 280)
  local trackW=math.min(infoW,if compact then 260 else 300)
  result.cover=rect(edge+math.floor((infoW-coverW)/2),coverY,coverW,if compact then 18 else 22)
  result.track=rect(edge+math.floor((infoW-trackW)/2),trackY,trackW,if compact then 18 else 22)
  result.toast=rect(edge,toastY,infoW,if compact then 16 else 36)
 end
 return result
end
-- Roblox UI constructors are injected by the scene; compute remains CLI-testable.
function Hud.using(runtime)
 local Vector2,UDim2,UDim,Enum,Instance=runtime.Vector2,runtime.UDim2,runtime.UDim,runtime.Enum,runtime.Instance
 local View={compute=Hud.compute}
 function View.place(obj,r)
 obj.AnchorPoint=Vector2.zero
 obj.Position=UDim2.fromOffset(r.x,r.y)
 obj.Size=UDim2.fromOffset(r.w,r.h)
end
function View.fitText(obj, minimum, maximum, wrapped)
 obj.TextWrapped=wrapped
 obj.TextScaled=true
 obj.TextTruncate=if wrapped then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
 local constraint=obj:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
 constraint.MinTextSize, constraint.MaxTextSize=minimum,maximum
 constraint.Parent=obj
end
function View.circle(button, box, minimum, maximum)
 View.place(button,box)
 local corner=button:FindFirstChildOfClass("UICorner")
 if corner then corner.CornerRadius=UDim.new(1,0) end
 View.fitText(button,minimum,maximum,true)
end
 return View
end
return Hud
