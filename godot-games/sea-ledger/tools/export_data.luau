-- 바다의 장부(고도판) 데이터 추출: 로블록스판 Luau 원본 → JSON. 숫자를 고도에서 따로 고치지 않는다.
local Ports = require("./Ports")
local function enc(v, seen)
	local t = type(v)
	if t == "nil" then return "null" elseif t == "boolean" then return tostring(v)
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		if math.floor(v) == v and math.abs(v) < 1e15 then return string.format("%d", v) end
		return string.format("%.6g", v)
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
			return string.format("\\u%04x", string.byte(c)) end) .. '"'
	elseif t == "table" then
		seen = seen or {}
		if seen[v] then return "null" end
		seen[v] = true
		local n = #v
		local isArr = n > 0 or next(v) == nil
		if isArr then for k in v do if type(k) ~= "number" then isArr = false break end end end
		local out = {}
		if isArr then
			for i = 1, n do out[i] = enc(v[i], seen) end
			seen[v] = nil
			return "[" .. table.concat(out, ",") .. "]"
		end
		local keys = {}
		for k in v do if type(k) == "string" or type(k) == "number" then table.insert(keys, k) end end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in keys do
			local val = v[k]
			if type(val) ~= "function" then table.insert(out, enc(tostring(k)) .. ":" .. enc(val, seen)) end
		end
		seen[v] = nil
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "null"
end
local keys = {}
for k in Ports do table.insert(keys, k) end
table.sort(keys)
print("KEYS " .. table.concat(keys, ","))
local pick = { Ports = Ports.Ports, Goods = Ports.Goods, Nations = Ports.Nations }
print("JSON " .. enc(pick))
