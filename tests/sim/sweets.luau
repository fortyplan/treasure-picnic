--[[
	과자 나라 맵 점검 (Lune)
	  lune run tests/sim/sweets.luau build/sim.rbxlx
	맵을 코드로 만들어 보고 쪽지 자리와 봇이 서는 자리가 구조물 속에 묻히지 않는지, 과자 집 문이 열려 있는지,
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

local buried, blocked = {}, {}
local function examine(point)
	local part = inSolid(point.position + Vector3.new(0, 0.25, 0), 0.1)
	if part then
		table.insert(buried, point.id .. " ↔ " .. part.Name)
	end
	-- 봇·사람이 서는 자리: 몸통 높이에서 0.8스터드 안에 벽이 없다 (집 안 식탁 밑은 옆에서 줍는다)
	if point.spot ~= "HouseTable" then
		local stand = (point.approach or point.position) + Vector3.new(0, 2.5, 0)
		local wall = inSolid(stand, 0.8)
		if wall then
			table.insert(blocked, point.id .. " ↔ " .. wall.Name)
		end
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

-- 과자 집: 앞문에서 뒷문까지, 그리고 문에서 집 안 쪽지까지 사람이 지나갈 수 있다
local house = SweetsLayout.ZONES.House
local wall
for z = house.Z + 20, house.Z - 20, -0.5 do
	for _, y in { 1.6, 3, 5 } do
		wall = wall or inSolid(o + Vector3.new(house.X, y, z), 1.2)
	end
end
check(wall == nil, "과자 집을 앞문에서 뒷문까지 지나갈 수 있음", wall and wall.Name)
local indoor = 0
for _, point in fixed do
	local p = point.position - o - house
	if math.abs(p.X) < SweetsLayout.HOUSE_SIZE.X / 2 and math.abs(p.Z) < SweetsLayout.HOUSE_SIZE.Z / 2 then
		indoor += 1
	end
end
check(indoor == 5, "집 안 쪽지 자리 5곳", indoor)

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
