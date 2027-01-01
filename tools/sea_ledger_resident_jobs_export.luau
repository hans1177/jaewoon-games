local L=require("./ResidentLife")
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
local jobs={}
local total=0
for job,rows in L.SUBJOBS do
 local out={}
 for _,row in ipairs(rows) do
  local a=L.jobAppearance(job,row)
  table.insert(out,{id=row.id,name=row.name,stage=row.lvl,phases=row.phases,trade=row.trade,worksite=L.workplaceRequirement({sub=row}),appearance={profession=a.profession,paletteProfession=a.paletteProfession,dye=a.dye,key=a.key}})
  total+=1
 end
 jobs[job]=out
end
local order={}
for i=1,5 do order[i]=L.scheduledJobOrder(i) end
print("DATA "..json({total=total,jobs=jobs,jobOrder=order}))
local sites={
 {},
 {market=true,dock=true,warehouse=true,well=true},
 {market=true,bank=true,smithy=true,library=true,fishery=true,tailor=true,carpenter=true,tavern=true,harbor=true},
 {lamp=true,school=true,religious=true,pasture=true,apiary=true,printer=true,art=true,arsenal=true},
}
-- Explicit all source worksite roles; no gameplay claim.
local all={}
for _,rows in jobs do for _,row in ipairs(rows) do if row.worksite then all[row.worksite]=true end end end
table.insert(sites,all)
for job,rows in jobs do
 for lvl=1,5 do
  for i,site in ipairs(sites) do
   for _,seed in ipairs({-333,-1,0,1,18,19,37,999,1000000}) do
    local r=L.subjobForWorksites(job,lvl,seed,site)
    print("CASE "..json({job,lvl,seed,i,r and r.id or ""}))
   end
  end
 end
end
print("SITES "..json(sites))
