--[[
	과자 나라 맵 점검 (Lune)
	  lune run tests/sim/sweets.luau build/sim.rbxlx
	맵을 코드로 만들어 보고 쪽지 자리와 봇이 서는 자리가 구조물 속에 묻히지 않는지, 과자집마다 문·계단·2층 바닥·미끄럼틀이 제대로 이어지는지,
	땅 색이 크림색 쪽지와 충분히 다른지, 초콜릿 강 색이 이 맵에서만 적용되는지, NPC 모자를 확인한다.
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local H = require("./harness")
H.verbose = process.env.SIM_VERBOSE == "1"
H.boot(process.args[1] or "build/sim.rbxlx")

local SSS = H.place:GetService("ServerScriptService")
local Modules = SSS.Server.Modules

local failures = {}
local function check(cond, name, detail)
	if cond then
		print("  ✓ " .. name)
	else
		print("  ✗ " .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
		table.insert(failures, name)
	end
end

print("과자 나라 점검")
local SweetsBuilder = H.require(Modules.SweetsBuilder)
local SweetsLayout = H.require(Modules.SweetsLayout)
local SpawnPlan = H.require(Modules.SpawnPlan)
local TerrainBuilder = H.require(Modules.TerrainBuilder)
local land = SweetsBuilder.build()
check(land.Parent == H.workspace.Maps, "맵 폴더가 Workspace/Maps에 생김")
check(SweetsBuilder.build() == land, "두 번 불러도 다시 만들지 않음")
check(#land.StartLine.StartPositions:GetChildren() == 10, "출발 위치 10개")

local o, half = SweetsLayout.ORIGIN, SweetsLayout.HALF_SIZE
local count, outside, solids = 0, {}, {}
for _, d in land:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
		local p = d.CFrame.Position
		if
			not d:IsDescendantOf(land.Geometry.Trees)
			and not d:IsDescendantOf(land.Boundary)
			and (math.abs(p.X - o.X) > half or math.abs(p.Z - o.Z) > half)
		then
			table.insert(outside, d:GetFullName())
		end
		if d:IsDescendantOf(land.Geometry) and d.CanCollide then
			table.insert(solids, d)
		end
	end
end
print("    파트 " .. count .. "개")
check(count < 4500, "파트 수가 휴대폰에 무리 없음", count)
check(#outside == 0, "구조물이 모두 울타리 안", outside[1])

-- point가 부딪히는 파트 속에 있는지. 둥근 파트는 둥글게 본다
local function inSolid(point, pad: number)
	for _, part in solids do
		local q = part.CFrame:PointToObjectSpace(point)
		local s = part.Size / 2
		local inside
		if part:IsA("Part") and part.Shape == roblox.Enum.PartType.Cylinder then
			inside = math.abs(q.X) < s.X + pad and math.sqrt(q.Y * q.Y + q.Z * q.Z) < s.Y + pad
		elseif part:IsA("Part") and part.Shape == roblox.Enum.PartType.Ball then
			inside = q.Magnitude < s.X + pad
		else
			inside = math.abs(q.X) < s.X + pad and math.abs(q.Y) < s.Y + pad and math.abs(q.Z) < s.Z + pad
		end
		if inside then
			return part
		end
	end
	return nil
end

-- 색이 다른 두 면이 같은 자리에 겹치면 보는 각도에 따라 번갈아 보인다 (깜빡임). 0.08스터드보다 가까우면 실패
-- 평평한 면끼리와, 축이 같은 원기둥 옆면끼리를 본다. 바닥이나 땅에 닿은 밑면은 보이지 않으니 뺀다
local FLICKER_GAP = 0.08
local function flickers(parts, layoutOf)
	local found, buckets, columns = {}, {}, {}
	local function bucketKey(n, d)
		return ("%d,%d,%d,%d"):format(math.round(n.X * 50), math.round(n.Y * 50), math.round(n.Z * 50), d)
	end
	local function sameLook(a, b)
		return a.Color == b.Color and a.Transparency == b.Transparency
	end
	-- 다른 배치의 소품끼리는 함께 나오지 않는다
	local function apart(a, b)
		local x, y = layoutOf[a], layoutOf[b]
		return x ~= nil and y ~= nil and x ~= y
	end
	local function name(part)
		return part.Parent.Name .. "." .. part.Name
	end
	local function overlap(f, g): number
		local small, big = f, g
		if f.hu * f.hv > g.hu * g.hv then
			small, big = g, f
		end
		local hit = 0
		for x = -9, 9, 2 do
			for y = -9, 9, 2 do
				if small.round and x * x + y * y > 100 then
					continue
				end
				local q = small.c + small.u * (small.hu * x / 10) + small.v * (small.hv * y / 10) - big.c
				local inside = math.abs(q:Dot(big.u)) < big.hu and math.abs(q:Dot(big.v)) < big.hv
				if inside and not (big.round and q.Magnitude > big.hu) then
					hit += 1
				end
			end
		end
		return hit / 100 * 4 * small.hu * small.hv
	end
	local function addFace(face)
		local d = math.floor(face.c:Dot(face.n) / 0.5)
		local y = face.c.Y
		if face.n.Y < -0.9 and (layoutOf[face.part] or y < 0.6 or (y > 15 and y < 15.5)) then
			return
		end
		for k = d - 1, d + 1 do
			for _, other in buckets[bucketKey(face.n, k)] or {} do
				if
					other.part ~= face.part
					and not sameLook(other.part, face.part)
					and not apart(other.part, face.part)
					and other.n:Dot(face.n) > 0.9999
					and math.abs((other.c - face.c):Dot(face.n)) < FLICKER_GAP
					and overlap(face, other) > 0.05
				then
					table.insert(found, name(face.part) .. " ↔ " .. name(other.part))
				end
			end
		end
		local key = bucketKey(face.n, d)
		buckets[key] = buckets[key] or {}
		table.insert(buckets[key], face)
	end
	for _, part in parts do
		local isPart = part:IsA("Part")
		local shape = if isPart then part.Shape else nil
		if
			part.Transparency >= 1
			or part:FindFirstChildOfClass("SpecialMesh")
			or shape == roblox.Enum.PartType.Ball
		then
			continue
		end
		local cf, s = part.CFrame, part.Size / 2
		local isRound = shape == roblox.Enum.PartType.Cylinder
		local axes = {
			{ cf.RightVector, s.X, cf.UpVector, s.Y, cf.LookVector, s.Z },
			{ cf.UpVector, s.Y, cf.RightVector, s.X, cf.LookVector, s.Z },
			{ cf.LookVector, s.Z, cf.RightVector, s.X, cf.UpVector, s.Y },
		}
		for i, a in axes do
			if i > 1 and (isRound or not isPart) then
				break -- 원기둥은 양 끝, 쐐기는 양 옆만 평평하게 본다
			end
			for _, sign in { -1, 1 } do
				local n = a[1] * sign
				addFace({
					part = part,
					n = n,
					c = cf.Position + n * a[2],
					u = a[3],
					hu = a[4],
					v = a[5],
					hv = a[6],
					round = isRound,
				})
			end
		end
		if isRound then
			local axis, p = cf.RightVector, cf.Position
			local cell = ("%d,%d"):format(math.floor(p.X / 8), math.floor(p.Z / 8))
			columns[cell] = columns[cell] or {}
			for _, other in columns[cell] do
				local o = other.CFrame.Position - p
				local along = math.abs(o:Dot(axis))
				local radius = math.abs(other.Size.Y - part.Size.Y) / 2
				if
					not sameLook(other, part)
					and not apart(other, part)
					and math.abs(other.CFrame.RightVector:Dot(axis)) > 0.9999
					and (o - axis * o:Dot(axis)).Magnitude < 0.05
					and radius < 0.07
					and along < s.X + other.Size.X / 2 - 0.05
				then
					table.insert(found, name(part) .. " ↔ " .. name(other) .. " (옆면)")
				end
			end
			table.insert(columns[cell], part)
		end
	end
	return found
end
do
	local shown = {}
	for _, d in land.Geometry:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(shown, d)
		end
	end
	local LayoutBuilder = H.require(Modules.LayoutBuilder)
	LayoutBuilder.build(SweetsLayout)
	local layoutOf = {}
	for _, layout in H.place:GetService("ServerStorage").MapData.SweetsLand.Layouts:GetChildren() do
		for _, d in layout.Props:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(shown, d)
				layoutOf[d] = layout.Name
			end
		end
	end
	local found = flickers(shown, layoutOf)
	check(
		#found == 0,
		"색이 다른 면이 겹쳐 깜빡이는 곳이 없음",
		#found .. "곳 " .. table.concat(found, ", ", 1, math.min(8, #found))
	)
end

local buried, blocked = {}, {}
local function examine(point)
	local part = inSolid(point.position + Vector3.new(0, 0.25, 0), 0.1)
	if part then
		table.insert(buried, point.id .. " ↔ " .. part.Name)
	end
	-- 봇·사람이 서는 자리: 몸통 높이에서 0.8스터드 안에 벽이 없다
	local stand = (point.approach or point.position) + Vector3.new(0, 2.5, 0)
	local wall = inSolid(stand, 0.8)
	if wall then
		table.insert(blocked, point.id .. " ↔ " .. wall.Name)
	end
end
local fixed = SpawnPlan.fixedPoints(SweetsLayout)
for _, point in fixed do
	examine(point)
end
for i = 1, SweetsLayout.LAYOUT_COUNT do
	for _, point in SpawnPlan.layout(SweetsLayout, i).points do
		examine(point)
	end
end
check(#buried == 0, "쪽지 자리가 구조물에 묻히지 않음", table.concat(buried, ", "))
check(#blocked == 0, "서는 자리가 구조물에 막히지 않음", table.concat(blocked, ", "))

-- 과자집 6채: 앞문 → 계단 → 2층 → 뒷문 미끄럼틀. 사람 크기(폭 2.4, 키 5)로 지나가 본다
local F1, F2 = SweetsLayout.FLOORS[1], SweetsLayout.FLOORS[2]
local STAIR, SLIDE = SweetsLayout.STAIR, SweetsLayout.SLIDE
check(#SweetsLayout.HOUSES == 6, "과자집 6채")
check(F2 - F1 >= 14, "층이 높아서 위아래 층 쪽지를 못 줍고 카메라가 천장에 덜 걸린다")
for _, house in SweetsLayout.HOUSES do
	local ix = SweetsLayout.houseInner(house)
	local hz = house.size.Z / 2
	local function at(x, y, z)
		local p = SweetsLayout.houseToMap(house, x, z)
		return o + Vector3.new(p.X, y, p.Z)
	end
	-- a에서 b까지(발 높이) 걸어갈 때 몸이 걸리는 파트
	local function walk(a, b)
		for k = 0, 40 do
			local foot = a:Lerp(b, k / 40)
			for _, y in { 1.8, 3, 5 } do
				local part = inSolid(foot + Vector3.new(0, y, 0), 1)
				if part then
					return part.Name
				end
			end
		end
		return nil
	end
	local sx = ix - STAIR.width / 2
	local slideX = -ix + SLIDE.inset
	local steps = {
		{ "앞문", at(0, F1, hz + 4), at(0, F1, hz - 4) },
		{ "계단 앞", at(0, F1, hz - 4), at(sx, F1, STAIR.bottom + 2) },
		{ "계단", at(sx, F1, STAIR.bottom), at(sx, F2, STAIR.top) },
		{ "2층 뒤쪽", at(sx, F2, STAIR.top - 2), at(ix - STAIR.width - 3, F2, STAIR.top - 1) },
		{ "2층 뒷문", at(slideX, F2, -hz + 5), at(slideX, F2, -hz) },
	}
	local wall
	for _, step in steps do
		local hit = walk(step[2], step[3])
		wall = wall or (hit and step[1] .. " ↔ " .. hit)
	end
	check(wall == nil, house.id .. " 앞문에서 2층 뒷문까지 지나갈 수 있음", wall)

	-- 층마다 뒤져 볼 가구와 눈에 보이는 쪽지 자리, 그리고 그 밑에 진짜 바닥
	local floating
	for i = 1, SweetsLayout.LAYOUT_COUNT do
		local found = { 0, 0 }
		for _, point in SpawnPlan.layout(SweetsLayout, i).points do
			if point.indoor and point.zone == house.id then
				local floor = if point.approach.Y > F2 - 1 then 2 else 1
				found[floor] += 1
				for _, p in { point.approach, point.liftFrom } do
					if not inSolid(p - Vector3.new(0, 0.3, 0), 0.05) or inSolid(p + Vector3.new(0, 1.2, 0), 0.3) then
						floating = point.id
					end
				end
				if (string.sub(point.spot, -2) == "2F") ~= (floor == 2) then
					floating = point.id .. " 힌트의 층이 다름"
				end
			end
		end
		if found[1] < 4 or found[2] < 4 then
			floating = ("배치 %d: 1층 %d, 2층 %d"):format(i, found[1], found[2])
		end
	end
	check(floating == nil, house.id .. " 층마다 가구 4개가 바닥 위에 있음", floating)
end

-- 크림색 쪽지가 묻히지 않는 땅 색 (해변 모래와 같은 기준: 밝기 0.5 아래)
local function luminance(c)
	local function f(x)
		return if x <= 0.04045 then x / 12.92 else ((x + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * f(c.R) + 0.7152 * f(c.G) + 0.0722 * f(c.B)
end
for name, color in SweetsLayout.TERRAIN_COLORS do
	check(luminance(color) < 0.5, name .. " 땅에서 쪽지가 보임", luminance(color))
end

-- 이 맵의 지형 재질은 다른 맵이 쓰지 않는다 (재질 색은 모든 맵이 함께 쓴다)
local MapRegistry = H.require(Modules.MapRegistry)
local shared
for _, entry in MapRegistry.MAPS do
	local def = entry.def
	if def.ID ~= SweetsLayout.ID then
		for x = -280, 280, 6 do
			for z = -280, 280, 6 do
				local name = def.terrainMaterial(x, z, def.groundHeight(x, z), 0)
				if SweetsLayout.TERRAIN_COLORS[name] then
					shared = def.ID .. " " .. name
				end
			end
		end
	end
end
check(shared == nil, "다른 맵의 땅 색을 바꾸지 않음", shared)

-- 초콜릿 강은 이 맵에서만. 다른 맵을 고르면 원래 물로 돌아온다
local terrain = H.workspace:FindFirstChildOfClass("Terrain")
if not terrain then
	terrain = roblox.Instance.new("Terrain")
	terrain.Parent = H.workspace
end
do
	TerrainBuilder.applyWater(SweetsLayout)
	check(terrain.WaterColor == SweetsLayout.WATER.WaterColor, "과자 나라의 물은 초콜릿색")
	TerrainBuilder.applyWater(MapRegistry.get("PicnicPark"))
	check(terrain.WaterColor == TerrainBuilder.WATER.WaterColor, "공원의 물은 원래 색")
end

-- NPC 모자
local CharacterRig = H.require(Modules.CharacterRig)
local StoryLook = H.require(Modules.StoryLook)
for _, role in { "Witch", "Baker", "Hansel", "Gretel" } do
	local model = CharacterRig.buildFallback()
	StoryLook.dress(model, role)
	local hat = model:FindFirstChild(StoryLook.NAME)
	local ok = hat ~= nil
	for _, p in if hat then hat:GetChildren() else {} do
		ok = ok and p:FindFirstChild("StoryWeld") ~= nil and not p.CanCollide and not p.Anchored
	end
	check(ok, role .. " 모자가 머리에 붙어 있음")
end
local plain = CharacterRig.buildFallback()
StoryLook.dress(plain, "Mom")
check(plain:FindFirstChild(StoryLook.NAME) == nil, "다른 NPC는 그대로")

print()
if #failures > 0 then
	print("과자 나라 점검 실패 " .. #failures .. "개")
	process.exit(1)
end
print("과자 나라 점검 통과")
