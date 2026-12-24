-- WaterService: 물을 건너는 동안 느려지기 (기획서 7.2절)
--
--   * 다리로 가지 않고 강·시냇물·연못·바다에 들어가면 걷는 속도에 WATER.SPEED_RATIO를 곱한다. 나오면 바로 돌아온다
--   * 사람과 봇에게 똑같이 적용한다
--   * 맵마다 따로 설정하지 않는다. 맵 정의의 isWater·WATER_LEVEL만 있으면 새 맵에서도 그대로 동작한다
--   * 몸 아래에 처음 닿는 것이 수면보다 낮은 땅이면 물에 있는 것으로 본다. 다리·선착장·바위 위는 그것이 먼저 닿으므로
--     느려지지 않고, 물 위에서 점프하는 동안에는 그대로 느리다 (폴짝폴짝 뛰어 피할 수 없게)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)

local Services = script.Parent
local MapService = require(Services.MapService)
local ScoreService = require(Services.ScoreService)

local WaterService = {}

local WATER = GameConfig.WATER
local RAY = Vector3.new(0, -40, 0) -- 점프 높이 + 가장 깊은 바닥까지 닿는 길이

local function makeParams(): RaycastParams
	local params = RaycastParams.new()
	params.IgnoreWater = true -- 수면이 아니라 물속 바닥을 찾는다
	params.RespectCanCollide = true -- 물풀처럼 통과하는 장식은 무시
	params.CollisionGroup = GameConfig.CHARACTER_COLLISION_GROUP -- 캐릭터끼리는 충돌하지 않으므로 몸도 무시된다
	return params
end

-- position: 몸 중심(HumanoidRootPart)의 월드 좌표
function WaterService.isInWater(position: Vector3): boolean
	local def = MapService.getMapDef()
	if not def.isWater or not def.WATER_LEVEL then
		return false
	end
	local localPosition = position - def.ORIGIN
	local t = def.TERRAIN
	if localPosition.X < t.minX or localPosition.X > t.maxX or localPosition.Z < t.minZ or localPosition.Z > t.maxZ then
		return false -- 대기실·시상대
	end
	if not def.isWater(localPosition.X, localPosition.Z) then
		return false
	end
	local hit = workspace:Raycast(position, RAY, makeParams())
	return hit ~= nil and hit.Position.Y - def.ORIGIN.Y < def.WATER_LEVEL - WATER.MIN_DEPTH
end

function WaterService.update()
	for _, participant in ScoreService.list() do
		local model = if participant.isBot
			then participant.botModel
			else (participant.player and participant.player.Character)
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local root = model and model.PrimaryPart
		-- 속도 0은 출발 전·종료 뒤 이동 제한이므로 건드리지 않는다 (SpawnService)
		if humanoid and root and humanoid.WalkSpeed > 0 then
			local speed = GameConfig.WALK_SPEED * participant.speedRatio
			if WaterService.isInWater(root.Position) then
				speed *= WATER.SPEED_RATIO
			end
			if math.abs(humanoid.WalkSpeed - speed) > 0.01 then
				humanoid.WalkSpeed = speed
			end
		end
	end
end

function WaterService.init()
	task.spawn(function()
		while true do
			task.wait(WATER.CHECK_INTERVAL)
			local ok, err = pcall(WaterService.update)
			if not ok then
				warn("[WaterService] " .. tostring(err))
			end
		end
	end)
end

return WaterService
