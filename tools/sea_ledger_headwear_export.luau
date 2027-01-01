local N=require("./NationAttire")
local function json(v)
 local t=type(v)
 if t=="nil" then return "null" elseif t=="boolean" or t=="number" then return tostring(v) elseif t=="string" then
  local s=string.gsub(v,"[%z\1-\31\\\"]",function(c) if c=="\\" then return "\\\\" elseif c=='"' then return '\"' else return string.format("\\u%04x",string.byte(c)) end end)
  return '"'..s..'"'
 elseif t=="table" then
  local isArray=true;local n=0
  for k,_ in v do if type(k)~="number" or k<1 or k%1~=0 then isArray=false;break end;n=math.max(n,k) end
  local out={}
  if isArray then for i=1,n do if v[i]==nil then isArray=false;break end end end
  if isArray then for i=1,n do table.insert(out,json(v[i])) end;return "["..table.concat(out,",").."]" end
  local keys={};for k,_ in v do table.insert(keys,k) end;table.sort(keys)
  for _,k in keys do table.insert(out,json(k)..":"..json(v[k])) end
  return "{"..table.concat(out,",").."}"
 end
 error("unsupported "..t)
end

local ids={"england","netherlands","france","portugal","spain","venice","sweden","denmark","ottoman","swahili","malabar","china","korea","japan","new_spain"}
local context={
 {id="class_common",job="laborer",opt={age="adult"}},
 {id="class_merchant",job="merchant",opt={age="adult"}},
 {id="class_elite",job="noble",opt={age="adult"}},
 {id="outdoor_farmer",job="farmer",opt={age="adult",outdoors=true}},
 {id="indoor_farmer",job="farmer",opt={age="adult",outdoors=false}},
 {id="official",job="official",opt={age="adult"}},
 {id="merchant_muslim_explicit",job="merchant",opt={age="adult",muslim=true}},
 {id="merchant_nonmuslim_explicit",job="merchant",opt={age="adult",muslim=false}},
 {id="unmarried_explicit",job="laborer",opt={age="adult",married=false}},
 {id="married_explicit",job="laborer",opt={age="adult",married=true}},
 {id="winter_explicit",job="laborer",opt={age="adult",winter=true}},
 {id="warrior_explicit",job="guard",opt={age="adult",warrior=true}},
}
local countries={}
for _,country in ipairs(ids) do
 local rows={}
 for _,c in ipairs(context) do
  for _,female in ipairs({false,true}) do
   local row=N.headwear(country,c.job,female,1517,c.opt)
   if row==nil then error("missing "..country) end
   table.insert(rows,{scenario=c.id,sourceJob=c.job,female=female,year=1517,explicitContext=c.opt,hat=row.hat,hair=row.hair,hatDescription=row.hatCandidate,hairDescription=row.hairCandidate,hatSourceKeyExists=row.hatAsset~=nil,hairSourceKeyExists=row.hairAsset~=nil})
  end
 end
 countries[country]=rows
end
print(json({countries=countries,scenarios=context}))
