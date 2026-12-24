--[[
	물을 건너면 느려지고 다리 위에서는 그대로인지 확인 (Lune)
	  lune run tests/sim/water.luau build/sim.rbxlx
	맵 목록(MapRegistry)을 모두 돌므로 새 맵도 저절로 확인한다.
	레이캐스트는 실제로 지은 다리·선착장 파트와 맵 정의의 땅 높이로 흉내 낸다.
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local H = require("./harness")
H.boot(process.args[1] or "build/sim.rbxlx")
local RS = H.place:GetService("ReplicatedStorage")
local Server = H.place:GetService("ServerScriptService").Server
local Modules, Services = Server.Modules, Server.Services

local failures = 0
local function check(cond, name, detail)
	print((if cond then "  ✓ " else "  ✗ ") .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
	if not cond then
		failures += 1
	end
end

local GameConfig = H.require(RS.Shared.GameConfig)
H.require(RS.Shared.Remotes).init()
H.require(Modules.TerrainBuilder).build = function() -- 지형은 땅 높이 함수로 대신한다
	return false
end
local MapRegistry = H.require(Modules.MapRegistry)
MapRegistry.buildAll()
H.require(Modules.LayoutBuilder).buildAll()
local MapService = H.require(Services.MapService)
local ScoreService = H.require(Services.ScoreService)
local WaterService = H.require(Services.WaterService)

-- 밟을 수 있는 파트의 윗면 높이 (경사로 WedgePart는 +Z 쪽이 높다)
local solids = {}
local function topOf(part, position)
	local p = part.CFrame:PointToObjectSpace(Vector3.new(position.X, part.CFrame.Position.Y, position.Z))
	local size = part.Size
	if math.abs(p.X) > size.X / 2 or math.abs(p.Z) > size.Z / 2 then
		return nil
	end
	if part.ClassName == "WedgePart" then
		return part.CFrame.Position.Y - size.Y / 2 + size.Y * (p.Z / size.Z + 0.5)
	end
	return part.CFrame.Position.Y + size.Y / 2
end
local function surfaceAt(position)
	local def = MapService.getMapDef()
	local y = def.ORIGIN.Y + def.groundHeight(position.X - def.ORIGIN.X, position.Z - def.ORIGIN.Z)
	for _, part in solids do
		local top = topOf(part, position)
		if top and top <= position.Y and top > y then
			y = top
		end
	end
	return y
end
H.raycast = function(origin, direction)
	local y = surfaceAt(origin)
	if y > origin.Y or y < origin.Y + direction.Y then
		return nil
	end
	return { Position = Vector3.new(origin.X, y, origin.Z) }
end

-- 로컬 좌표 (x, z)에 선 사람의 몸 중심. above: 땅에서 더 떠 있는 높이 (점프)
local function standing(def, x, z, above)
	local top = def.ORIGIN + Vector3.new(x, 8, z)
	return Vector3.new(top.X, surfaceAt(top) + 3 + (above or 0), top.Z)
end

for _, map in MapRegistry.MAPS do
	local def = map.def
	print("▶ " .. def.ID)
	MapService.setMap(def.ID)
	solids = {}
	local geometry = MapService.getMapFolder().Geometry
	for _, bridge in def.BRIDGES do
		local model = geometry:FindFirstChild(bridge.id, true)
		for _, part in if model then model:GetDescendants() else {} do
			if part:IsA("BasePart") and (part.Name == "Deck" or part.Name == "Ramp") then
				table.insert(solids, part)
			end
		end
		check(#solids > 0, bridge.id .. " 찾음")
		local base = CFrame.new(bridge.center) * CFrame.Angles(0, bridge.yaw or 0, 0)
		local onBridge, beside, jumping, banks = 0, 0, 0, 0
		for z = -bridge.length / 2, bridge.length / 2, 0.5 do
			local p = base * Vector3.new(0, 0, z)
			if WaterService.isInWater(standing(def, p.X, p.Z)) then
				onBridge += 1
			end
			if WaterService.isInWater(standing(def, p.X, p.Z, 7)) then
				onBridge += 1
			end
			local q = base * Vector3.new(bridge.width / 2 + 4, 0, z)
			if WaterService.isInWater(standing(def, q.X, q.Z)) then
				beside += 1
				if WaterService.isInWater(standing(def, q.X, q.Z, 7)) then
					jumping += 1
				end
			end
		end
		for _, dir in { -1, 1 } do
			local q = base * Vector3.new(bridge.width / 2 + 4, 0, dir * (bridge.length / 2 + 4))
			if WaterService.isInWater(standing(def, q.X, q.Z)) then
				banks += 1
			end
		end
		check(onBridge == 0, bridge.id .. " 위에서는 걷거나 뛰어도 그대로", onBridge)
		check(beside > 0, bridge.id .. " 옆 물로 건너면 느려짐", (beside / 2) .. " 스터드")
		check(jumping == beside, bridge.id .. " 옆 물에서 점프해도 느림", jumping)
		check(banks == 0, bridge.id .. " 물가 땅에서는 그대로", banks)
	end
	local wet = 0
	for x = -def.HALF_SIZE, def.HALF_SIZE, 4 do
		for z = -def.HALF_SIZE, def.HALF_SIZE, 4 do
			if WaterService.isInWater(standing(def, x, z)) then
				wet += 1
			end
		end
	end
	check(wet > 0, "물이 있다", wet .. "칸")
	local startsWet = 0
	for _, marker in MapService.getStartPositions() do
		if WaterService.isInWater(marker.CFrame.Position + Vector3.new(0, 3, 0)) then
			startsWet += 1
		end
	end
	check(startsWet == 0, "출발선은 물이 아니다")
	check(not WaterService.isInWater(MapService.getLobbySpawn().CFrame.Position), "대기실은 물이 아니다")
end

print("▶ 사람과 봇 속도")
MapService.setMap("PicnicPark")
solids = {}
local park = MapService.getMapDef()
local wetSpot = standing(park, 60, park.streamZ(60))
local drySpot = standing(park, 60, park.streamZ(60) + 30)
local function body()
	local model = H.newInstance("Model")
	local root = H.newInstance("Part")
	root.Name = "HumanoidRootPart"
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = H.newInstance("Humanoid")
	humanoid.Parent = model
	return model, root, humanoid
end
local function near(a, b)
	return math.abs(a - b) < 0.01
end
local ratio = GameConfig.WATER.SPEED_RATIO
local botModel, botRoot, botHumanoid = body()
local bot = ScoreService.addBot(1, "Test", botModel)
bot.speedRatio = 0.9
local model, root, humanoid = body()
local human = ScoreService.addBot(2, "Human", model) -- 사람 참가자처럼 player.Character로 읽게 한다
human.isBot, human.botModel, human.player = false, nil, { Character = model }

for _, r in { root, botRoot } do
	r.CFrame = CFrame.new(wetSpot)
end
WaterService.update()
WaterService.update()
check(near(humanoid.WalkSpeed, 16 * ratio), "사람은 물에서 느려진다", humanoid.WalkSpeed)
check(near(botHumanoid.WalkSpeed, 16 * 0.9 * ratio), "봇도 같은 비율로 느려진다", botHumanoid.WalkSpeed)
for _, r in { root, botRoot } do
	r.CFrame = CFrame.new(drySpot)
end
WaterService.update()
check(near(humanoid.WalkSpeed, 16), "나오면 원래 속도", humanoid.WalkSpeed)
check(near(botHumanoid.WalkSpeed, 16 * 0.9), "봇은 자기 원래 속도", botHumanoid.WalkSpeed)
humanoid.WalkSpeed = 0
root.CFrame = CFrame.new(wetSpot)
WaterService.update()
check(humanoid.WalkSpeed == 0, "이동 제한 중에는 건드리지 않는다")

if failures > 0 then
	print(("실패 %d개"):format(failures))
	process.exit(1)
end
print("물 점검 통과")
process.exit(0)
