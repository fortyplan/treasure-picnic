--[[
	밀림 유적지 맵 점검 (Lune)
	  lune run tests/sim/jungle.luau build/sim.rbxlx
	맵을 코드로 만들어 보고 쪽지 자리와 봇이 서는 자리가 구조물 속에 묻히지 않는지, 돌계단·산길·문을 걸어서 지나갈 수 있는지,
	실내 등불이 낮에도 켜져 있는지, 실내 소품이 바닥 위에 있는지, 물 색이 이 맵에서만 적용되는지, NPC 모자를 확인한다.
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local H = require("./harness")
local flickers = require("./flicker")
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

print("밀림 유적지 점검")
local JungleBuilder = H.require(Modules.JungleBuilder)
local L = H.require(Modules.JungleLayout)
local SpawnPlan = H.require(Modules.SpawnPlan)
local TerrainBuilder = H.require(Modules.TerrainBuilder)
local probe = roblox.Instance.new("ModuleScript")
probe.Source = 'return game:GetService("CollectionService")'
local ServerTags = H.require(probe)
local land = JungleBuilder.build()
check(land.Parent == H.workspace.Maps, "맵 폴더가 Workspace/Maps에 생김")
check(JungleBuilder.build() == land, "두 번 불러도 다시 만들지 않음")
check(#land.StartLine.StartPositions:GetChildren() == 10, "출발 위치 10개")

local o, half = L.ORIGIN, L.HALF_SIZE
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
check(count < 5400, "파트 수가 휴대폰에 무리 없음", count)
check(#outside == 0, "구조물이 모두 맵 안", outside[1])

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
		elseif part:IsA("WedgePart") then -- +Z 쪽이 높은 비탈
			inside = math.abs(q.X) < s.X + pad
				and math.abs(q.Z) < s.Z + pad
				and q.Y > -s.Y - pad
				and q.Y < s.Y * math.clamp(q.Z / s.Z, -1, 1) + pad
		else
			inside = math.abs(q.X) < s.X + pad and math.abs(q.Y) < s.Y + pad and math.abs(q.Z) < s.Z + pad
		end
		if inside then
			return part
		end
	end
	return nil
end

do
	local shown = {}
	for _, d in land.Geometry:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(land.Geometry.Trees) then
			table.insert(shown, d)
		end
	end
	local LayoutBuilder = H.require(Modules.LayoutBuilder)
	LayoutBuilder.build(L)
	local layoutOf = {}
	for _, layout in H.place:GetService("ServerStorage").MapData.JungleRuins.Layouts:GetChildren() do
		for _, d in layout.Props:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(shown, d)
				layoutOf[d] = layout.Name
			end
		end
	end
	local found = flickers(shown, layoutOf, function(_y)
		return true -- 이 맵의 밑면은 모두 땅이나 바닥에 닿거나 천장 속에 있다
	end)
	local kinds, list = {}, {}
	for _, name in found do
		if not kinds[name] then
			table.insert(list, name)
		end
		kinds[name] = (kinds[name] or 0) + 1
	end
	check(
		#found == 0,
		"색이 다른 면이 겹쳐 깜빡이는 곳이 없음",
		#found .. "곳 " .. table.concat(list, ", ", 1, math.min(60, #list))
	)
end

local buried, blocked = {}, {}
local function examine(point)
	local part = inSolid(point.position + Vector3.new(0, 0.25, 0), 0.1)
	if part then
		table.insert(buried, point.id .. " ↔ " .. part.Name)
	end
	-- 봇·사람이 서는 자리: 몸통 높이에서 0.8스터드 안에 벽이 없다
	local wall = inSolid((point.approach or point.position) + Vector3.new(0, 2.5, 0), 0.8)
	if wall then
		table.insert(blocked, point.id .. " ↔ " .. wall.Name)
	end
end
for _, point in SpawnPlan.fixedPoints(L) do
	examine(point)
end
local indoor = {}
for i = 1, L.LAYOUT_COUNT do
	for _, point in SpawnPlan.layout(L, i).points do
		examine(point)
		if point.indoor then
			table.insert(indoor, point)
		end
	end
end
check(#buried == 0, "쪽지 자리가 구조물에 묻히지 않음", table.concat(buried, ", "))
check(#blocked == 0, "서는 자리가 구조물에 막히지 않음", table.concat(blocked, ", "))

-- 실내 소품을 뒤지는 자리는 돌바닥 위
local floating
for _, point in indoor do
	if not inSolid(point.approach - Vector3.new(0, 0.3, 0), 0.05) then
		floating = point.id
	end
end
check(#indoor > 0 and floating == nil, "실내 소품이 바닥 위에 있음 (" .. #indoor .. "곳)", floating)

-- 사람 크기(폭 2.4, 키 5)로 길을 따라 걸어 본다. 발 높이는 땅과 밟는 파트(돌계단·다리·방바닥) 가운데 높은 쪽
local function footAt(x: number, z: number, from: number): number
	local best = L.groundHeight(x, z)
	for _, part in solids do
		if math.abs(part.CFrame.UpVector.Y) > 0.7 and part.Name ~= "Trunk" then
			-- 파트 윗면의 이 자리 높이
			local up = part.CFrame.UpVector
			local top = part.CFrame.Position - o + up * (part.Size.Y / 2)
			local y = top.Y - (up.X * (x - top.X) + up.Z * (z - top.Z)) / up.Y
			if part:IsA("WedgePart") then
				local along = part.CFrame:PointToObjectSpace(o + Vector3.new(x, y, z)).Z / part.Size.Z
				y -= part.Size.Y * (0.5 - math.clamp(along, -0.5, 0.5))
			end
			local q = part.CFrame:PointToObjectSpace(o + Vector3.new(x, y, z))
			if
				math.abs(q.X) <= part.Size.X / 2
				and math.abs(q.Z) <= part.Size.Z / 2
				and y > best
				and y < from + 1.6
			then
				best = y
			end
		end
	end
	return best
end
local MAX_CLIMB = 1.6 -- 한 걸음(1스터드)에 오르는 높이. 사람은 2까지 오른다
local function walk(points)
	local y = footAt(points[1].X, points[1].Z, points[1].Y + 1)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local steps = math.ceil((Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude)
		for k = 0, steps do
			local at = a:Lerp(b, k / steps)
			local nextY = footAt(at.X, at.Z, y)
			local where = ("(%d, %d) 높이 %.1f"):format(at.X, at.Z, nextY)
			if math.abs(nextY - y) > MAX_CLIMB then
				return ("%s 턱 %.1f"):format(where, nextY - y)
			end
			y = nextY
			if y < L.WATER_LEVEL then
				return where .. " 물속"
			end
			for _, h in { 2.4, 3.5, 5 } do
				local part = inSolid(o + Vector3.new(at.X, y + h, at.Z), 1)
				if part then
					return where .. " ↔ " .. part.Name
				end
			end
		end
	end
	return nil
end
for _, path in L.PATHS do
	local stuck = walk(path.points)
	check(stuck == nil, path.name .. " 길을 끝까지 걸을 수 있음", stuck)
end

local nightOnly = {}
for _, d in ServerTags:GetTagged("NightLight") do
	nightOnly[d:GetFullName() .. tostring(d.Parent.CFrame.Position)] = true
end

-- 방: 문마다 드나들 수 있고, 등불이 낮에도 켜져 있고, 뒤져 볼 소품과 눈에 보이는 쪽지가 있다
for _, room in L.ROOMS do
	for _, door in room.doors do
		local c = room.center
		local out, inn
		if door.side == "S" then
			inn = Vector3.new(c.X + door.at, room.floor, c.Z + room.half.Z - 4)
			out = inn + Vector3.new(0, 0, 11)
		elseif door.side == "W" then
			inn = Vector3.new(c.X - room.half.X + 4, room.floor, c.Z + door.at)
			out = inn - Vector3.new(11, 0, 0)
		else
			inn = Vector3.new(c.X + room.half.X - 4, room.floor, c.Z + door.at)
			out = inn + Vector3.new(11, 0, 0)
		end
		local stuck = walk({ out, inn })
		check(stuck == nil, room.id .. " " .. door.side .. " 문으로 들어갈 수 있음", stuck)
	end
	local lamps, lit = 0, 0
	for _, d in land.Geometry:GetDescendants() do
		if d:IsA("PointLight") then
			local p = d.Parent.CFrame.Position - o - room.center
			if
				math.abs(p.X) < room.half.X
				and math.abs(p.Z) < room.half.Z
				and p.Y > room.floor
				and p.Y < room.floor + room.height
			then
				lamps += 1
				if d.Enabled and not nightOnly[d:GetFullName() .. tostring(d.Parent.CFrame.Position)] then
					lit += 1
				end
			end
		end
	end
	check(lamps >= 5 and lit == lamps, room.id .. " 등불이 낮에도 켜져 있음", lit .. "/" .. lamps)
end

-- 이 맵의 특징: 높낮이 차이
local low, high = math.huge, -math.huge
for _, name in L.ZONE_ORDER do
	local h = L.groundHeight(L.ZONES[name].X, L.ZONES[name].Z)
	low, high = math.min(low, h), math.max(high, h)
end
check(high - low > 20, "구역 높이 차이가 20 넘음", high - low)

-- 재질 색은 모든 맵이 함께 쓴다. 이 맵은 따로 바꾸지 않는다
local MapRegistry = H.require(Modules.MapRegistry)
check(L.TERRAIN_COLORS == nil, "다른 맵의 땅 색을 바꾸지 않음")

local terrain = H.workspace:FindFirstChildOfClass("Terrain")
if not terrain then
	terrain = roblox.Instance.new("Terrain")
	terrain.Parent = H.workspace
end
TerrainBuilder.applyWater(L)
check(terrain.WaterColor == L.WATER.WaterColor, "밀림의 물은 청록색")
TerrainBuilder.applyWater(MapRegistry.get("PicnicPark"))
check(terrain.WaterColor == TerrainBuilder.WATER.WaterColor, "공원의 물은 원래 색")

-- NPC 모자
local CharacterRig = H.require(Modules.CharacterRig)
local StoryLook = H.require(Modules.StoryLook)
for _, role in { "Explorer", "Archaeologist" } do
	local model = CharacterRig.buildFallback()
	StoryLook.dress(model, role)
	local hat = model:FindFirstChild(StoryLook.NAME)
	local ok = hat ~= nil
	for _, p in if hat then hat:GetChildren() else {} do
		ok = ok and p:FindFirstChild("StoryWeld") ~= nil and not p.CanCollide and not p.Anchored
	end
	check(ok, role .. " 모자가 머리에 붙어 있음")
end

print()
if #failures > 0 then
	print("밀림 유적지 점검 실패 " .. #failures .. "개")
	process.exit(1)
end
print("밀림 유적지 점검 통과")
