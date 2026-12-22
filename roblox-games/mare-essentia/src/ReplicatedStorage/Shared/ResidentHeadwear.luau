-- Fit registered People models to the face/crown of the existing animated R15 Head.
-- The native source's up/front convention is +Y/-Z. Bounds below come from the
-- registered GLBs, not from a universal hat bounding box. The anchor is a seam,
-- not the bottom of a trailing cloth, tie or feather.
return function(Vector3, Color3, cloth)
	local Headwear = {}
	Headwear.fitVersion = 3

	local ivory = Color3.fromRGB(201, 193, 174)
	local charcoal = Color3.fromRGB(39, 36, 34)
	local binding = Color3.fromRGB(30, 27, 26)
	local bamboo = Color3.fromRGB(160, 129, 75)
	local bambooBinding = Color3.fromRGB(113, 84, 48)
	local function hat(minX, minY, minZ, maxX, maxY, maxZ, sourceSeat, headSeat, color, trim)
		return {
			dimensions = Vector3.new(maxX-minX, maxY-minY, maxZ-minZ),
			center = Vector3.new((minX+maxX)*0.5, (minY+maxY)*0.5-sourceSeat, (minZ+maxZ)*0.5),
			seat = headSeat, color = color, trim = trim,
		}
	end
	local function beard(top, back)
		return { lipY = top, backZ = back }
	end

	local byAsset = {
		acc_china_guanmao = hat(-1.090, .320, -.469, 1.090, .939, .469, .329, .35, charcoal, binding),
		acc_desert_headscarf = hat(-.746, -.942, -.357, .742, .940, .767, .510, .44, ivory),
		acc_europe_bonnet = hat(-.610, -.750, -.296, .610, .891, .574, .500, .43, ivory),
		acc_europe_tricorn = hat(-.950, .275, -1.030, .950, .945, .753, .345, .37, Color3.fromRGB(40,39,37), binding),
		acc_feather_hat = hat(-.653, .150, -.571, .653, 1.445, .571, .295, .37),
		acc_japan_kasa = hat(-1.094, .297, -1.094, 1.094, .731, 1.094, .346, .40, bamboo, bambooBinding),
		acc_korea_gat = hat(-.975, .274, -.975, .975, 1.019, .975, .354, .38, charcoal, binding),
		acc_korea_sakkat = hat(-1.010, .218, -1.010, 1.010, .990, 1.010, .275, .36, bamboo, bambooBinding),
		acc_malabar_turban = hat(-.552, .290, -.544, .575, .839, .550, .335, .34, Color3.fromRGB(197,185,160)),
		acc_nordic_furhat = hat(-.570, .260, -.541, .570, .857, .541, .315, .34, Color3.fromRGB(47,65,83), Color3.fromRGB(108,76,50)),
		acc_ottoman_turban = hat(-.649, .280, -.621, .607, .980, .633, .330, .35, ivory),
		acc_seasia_headcloth = hat(-.511, .295, -.467, .511, .755, .545, .335, .34, Color3.fromRGB(96,74,48)),
		acc_stone_kokoshnik = hat(-.548, .310, -.515, .548, 1.265, .457, .338, .34, Color3.fromRGB(131,64,54)),
		acc_swahili_kofia = hat(-.487, .328, -.458, .487, .790, .458, .350, .35, Color3.fromRGB(200,191,171)),
		acc_wafrica_gele = hat(-.566, .290, -.589, .685, 1.171, .621, .340, .35, Color3.fromRGB(66,76,100)),
		-- Max Y is the hairline, max Z the face-side edge. A moustache sits wholly
		-- in front of the upper lip, while full beards are allowed to wrap the jaw.
		hair_beard = beard(-.115, -.19),
		hair_mustache = beard(-.13, -.438),
		hair_goatee = beard(-.285, -.405),
		hair_beard_long = beard(-.19, -.295),
		hair_beard_curly = beard(-.145, -.17),
		hair_beard_split = beard(-.275, -.410),
		hair_beard_coiled = beard(-.185, -.245),
	}
	function Headwear.get(assetName)
		return byAsset[assetName]
	end

	-- The library may expose a sized shell without any renderable geometry.
	-- A real primitive still counts. MeshPart needs its assigned mesh, as in DevChecks.
	function Headwear.visibleGeometry(part, ignoreLod)
		return part:IsA("BasePart") and part.Transparency < 0.95
			and (ignoreLod or part.LocalTransparencyModifier < 0.95)
			and (not part:IsA("MeshPart") or part.MeshId ~= "")
	end

	function Headwear.hasVisibleGeometry(worn, ignoreLod)
		if not worn then return false end
		for _, part in worn:GetDescendants() do
			if Headwear.visibleGeometry(part, ignoreLod) then return true end
		end
		return false
	end

	function Headwear.hatRatio(fit, headSize, size)
		-- Fit the authored envelope uniformly, retaining the brim and trailing cloth;
		-- the narrower depth of the live R15 head should not flatten the silhouette.
		local d = fit.dimensions
		return math.min(headSize.X * d.X * 1.04 / size.X,
			headSize.Y * d.Y * 1.10 / size.Y, headSize.Z * d.Z * 1.10 / size.Z)
	end

	function Headwear.offset(fit, headSize, scaledSize)
		if fit.lipY then
			return Vector3.new(0, headSize.Y * fit.lipY - scaledSize.Y * 0.5,
				headSize.Z * fit.backZ - scaledSize.Z * 0.5)
		end
		local center, d = fit.center, fit.dimensions
		return Vector3.new(center.X * scaledSize.X / d.X,
			headSize.Y * fit.seat + center.Y * scaledSize.Y / d.Y,
			center.Z * scaledSize.Z / d.Z)
	end

	function Headwear.neckRestCorrection(torsoAttach, headAttach, flipYaw)
		local rest = torsoAttach * headAttach:Inverse()
		if rest.LookVector.Z <= 0.35 then return nil end
		local jointBasis = torsoAttach.Rotation
		return jointBasis:Inverse() * flipYaw * jointBasis
	end

	function Headwear.fringeClearance(headSize, center, half)
		local x, y, z = headSize.X, headSize.Y, headSize.Z
		-- Evaluate only a strand or a thin front plate. Bounds of full crowns include
		-- deliberately empty face space, so must not move an entire hair shell.
		local compact = half.X < x * .40 and half.Y < y * .32
		local plate = half.Z < z * .17 and half.Y < y * .38
		local low, front = center.Y - half.Y, center.Z - half.Z
		if not (compact or plate) or math.abs(center.X) >= half.X + x * .27
			or low >= y * .20 or center.Y + half.Y <= -y * .25
			or front >= -z * .39 or center.Z + half.Z <= -z * .68 then
			return 0, 0
		end
		return math.clamp(y * .20 - low, 0, y * (if plate then .23 else .12)),
			math.clamp(-z * .39 - front, 0, z * .18)
	end

	function Headwear.restoreUnmapped(fit, part)
		if not fit.color then return end
		local label = part.Name:lower()
		local trim = label:find("binding", 1, true) or label:find("bound_", 1, true)
			or label:find("band", 1, true) or label:find("silk_rim", 1, true) or label:find("edge", 1, true)
		-- Called only for a texture-free Roblox default-gray import. Never write
		-- TextureID, ColorMap, normal/roughness maps, or a colored original.
		part.Color = if trim and fit.trim then fit.trim else fit.color
		part.Material = cloth
		part.Reflectance = 0
	end

	return Headwear
end
