-- BotService: 빈 자리를 채우는 봇 (기획서 8절)
--
--   * 봇은 Humanoid NPC 모델 (Roblox는 가짜 Player를 만들 수 없음). 이름 앞에 [BOT]
--   * 서버가 아는 보물 위치를 직접 쓰지 않는다. 시야 반경(25) 안 + 레이캐스트로 가려지지 않은 보물만 "발견"
--   * 발견 후 반응 지연(0.5~1.5초)을 거쳐 PathfindingService로 이동
--   * 획득은 사람과 같은 TreasureService.tryClaim (같은 거리·상태 검증)
--   * 실력은 GameConfig.BOT 값으로 조절 (시야, 반응 지연, 속도 비율, 돌아다니는 무작위성)

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local Modules = script.Parent.Parent.Modules
local RoundState = require(Modules.RoundState)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)
local SpawnService = require(Services.SpawnService)
local TreasureService = require(Services.TreasureService)

local BotService = {}

local BOT = GameConfig.BOT
local botsFolder: Folder? = nil
local active = {} -- participantId → brain
local generation = 0 -- 라운드마다 증가. 이전 라운드 루프를 멈추는 데 씀

local SHIRT_COLORS = {
	Color3.fromRGB(240, 120, 120),
	Color3.fromRGB(120, 180, 240),
	Color3.fromRGB(250, 200, 90),
	Color3.fromRGB(140, 210, 140),
	Color3.fromRGB(200, 150, 230),
	Color3.fromRGB(250, 160, 200),
}
local SKIN_COLORS = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 96),
	Color3.fromRGB(141, 85, 54),
}

local function getFolder(): Folder
	if botsFolder and botsFolder.Parent then
		return botsFolder
	end
	local f = Instance.new("Folder")
	f.Name = "Bots"
	f.Parent = workspace
	botsFolder = f
	return f
end

-- 간단한 대체 모델 (아바타 생성이 실패했을 때)
local function buildFallbackRig(): Model
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = model
	local body = Instance.new("Part")
	body.Name = "Torso"
	body.Size = Vector3.new(2, 2, 1)
	body.Massless = true
	body.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.Massless = true
	head.Parent = model
	head.CFrame = root.CFrame * CFrame.new(0, 1.6, 0)
	for _, p in { body, head } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.HipHeight = 2
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

local function buildBotModel(name: string): Model
	local ok, model = pcall(function()
		local description = Instance.new("HumanoidDescription")
		local skin = SKIN_COLORS[math.random(1, #SKIN_COLORS)]
		local shirt = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
		description.HeadColor = skin
		description.LeftArmColor = skin
		description.RightArmColor = skin
		description.TorsoColor = shirt
		description.LeftLegColor = Color3.fromRGB(70, 80, 110)
		description.RightLegColor = Color3.fromRGB(70, 80, 110)
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[BotService] 아바타 생성 실패, 단순 모델 사용: " .. tostring(model))
		model = buildFallbackRig()
	end
	model.Name = "[BOT] " .. name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = "[BOT] " .. name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	return model
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function makeRaycastParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { getFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	return params
end

-- 봇의 "눈": 시야 반경 안이고 가려지지 않은 보물만
local function lookAround(brain, root: BasePart, now: number)
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	local params = nil
	for _, t in TreasureService.getAvailable() do
		if brain.discovered[t.id] == nil and (t.position - eye).Magnitude <= BOT.SIGHT_RADIUS then
			params = params or makeRaycastParams()
			local target = t.position + Vector3.new(0, 0.3, 0)
			local hit = workspace:Raycast(eye, target - eye, params)
			if not hit then
				local delay = BOT.REACTION_DELAY_MIN + math.random() * (BOT.REACTION_DELAY_MAX - BOT.REACTION_DELAY_MIN)
				brain.discovered[t.id] = now + delay
			end
		end
	end
end

local function computePath(brain, from: Vector3, to: Vector3)
	brain.waypoints = nil
	brain.waypointIndex = 1
	local ok = pcall(function()
		brain.path:ComputeAsync(from, to)
	end)
	if ok and brain.path.Status == Enum.PathStatus.Success then
		brain.waypoints = brain.path:GetWaypoints()
		brain.waypointIndex = math.min(2, #brain.waypoints)
	end
	brain.goal = to
	brain.goalSince = os.clock()
	brain.lastProgressPos = from
	brain.lastProgressTime = os.clock()
end

local function pickWanderGoal(brain, from: Vector3): Vector3
	-- 후보 지점(맵의 "숨기 좋은 곳") 근처를 돌아다닌다. 보물인지 아닌지는 모른다.
	local spots = TreasureService.getCandidatePositions()
	local jitter = 6 + 20 * BOT.WANDER_RANDOMNESS
	if #spots == 0 or math.random() < BOT.WANDER_RANDOMNESS * 0.3 then
		local def = MapService.getMapDef()
		local zone = def.ZONES[def.ZONE_ORDER[math.random(1, #def.ZONE_ORDER)]]
		return def.ORIGIN + zone + Vector3.new(math.random(-15, 15), 0, math.random(-15, 15))
	end
	-- 가까운 곳을 더 자주 고르도록 3개 뽑아 가장 가까운 것
	local best, bestDist = nil, math.huge
	for _ = 1, 3 do
		local s = spots[math.random(1, #spots)]
		local d = flatDistance(s, from)
		if d > 10 and d < bestDist then
			best, bestDist = s, d
		end
	end
	best = best or spots[math.random(1, #spots)]
	-- 맵 안쪽으로 제한 (맵 중심 기준 로컬 좌표로 계산)
	local def = MapService.getMapDef()
	local o = def.ORIGIN
	local edge = def.HALF_SIZE - 10
	local lx = math.clamp(best.X - o.X + (math.random() - 0.5) * jitter, -edge, edge)
	local lz = math.clamp(best.Z - o.Z + (math.random() - 0.5) * jitter, -edge, edge)
	return o + Vector3.new(lx, def.groundHeight(lx, lz), lz)
end

local function followPath(brain, humanoid: Humanoid, root: BasePart)
	local position = root.Position
	if brain.waypoints and brain.waypointIndex <= #brain.waypoints then
		local wp = brain.waypoints[brain.waypointIndex]
		if flatDistance(wp.Position, position) < 3 then
			brain.waypointIndex += 1
			wp = brain.waypoints[brain.waypointIndex]
		end
		if wp then
			if wp.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(wp.Position)
			return
		end
	end
	if brain.goal then
		humanoid:MoveTo(brain.goal)
	end
end

local function think(brain)
	local model = brain.model
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model.PrimaryPart
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	local position = root.Position

	-- 추락하면 안전 지점으로
	if position.Y < GameConfig.FALL_HEIGHT then
		model:PivotTo(MapService.getSafeSpawn().CFrame + Vector3.new(0, 3, 0))
		brain.goal = nil
		return
	end

	if RoundState.get() ~= "Playing" or SpawnService.isFrozen() then
		humanoid:Move(Vector3.zero)
		return
	end

	lookAround(brain, root, now)

	-- 쫓던 보물이 없어졌으면 포기
	if brain.chasing then
		local t = TreasureService.get(brain.chasing)
		if not t or t.status ~= "Available" or now - brain.goalSince > BOT.GIVE_UP_SECONDS then
			brain.ignored[brain.chasing] = true
			brain.chasing = nil
			brain.goal = nil
		elseif flatDistance(t.position, position) <= GameConfig.COLLECT_DISTANCE then
			TreasureService.tryClaim(brain.participant, t.id, position)
			brain.chasing = nil
			brain.goal = nil
			return
		end
	end

	-- 발견했고 반응 시간이 지난 보물 중 가장 가까운 것
	if not brain.chasing then
		local best, bestDist = nil, math.huge
		for id, readyAt in brain.discovered do
			local t = TreasureService.get(id)
			if t and t.status == "Available" and not brain.ignored[id] and now >= readyAt then
				local d = flatDistance(t.position, position)
				if d < bestDist then
					best, bestDist = t, d
				end
			end
		end
		if best then
			brain.chasing = best.id
			computePath(brain, position, best.position)
		end
	end

	-- 돌아다니기
	if not brain.chasing then
		if not brain.goal or flatDistance(brain.goal, position) < 4 or now - brain.goalSince > BOT.GIVE_UP_SECONDS then
			computePath(brain, position, pickWanderGoal(brain, position))
		end
	end

	-- 막혔으면 점프 후 경로 다시 찾기
	if (position - brain.lastProgressPos).Magnitude > 2 then
		brain.lastProgressPos = position
		brain.lastProgressTime = now
	elseif now - brain.lastProgressTime > BOT.STUCK_SECONDS and brain.goal then
		humanoid.Jump = true
		computePath(brain, position, brain.goal)
	end

	followPath(brain, humanoid, root)
end

-- 라운드용 봇 count명 생성 (Preparing에서 호출)
function BotService.spawnBots(count: number)
	BotService.removeAll()
	generation += 1
	local myGeneration = generation
	local names = table.clone(BOT.NAMES)
	for i = 1, count do
		local name = table.remove(names, math.random(1, #names)) or ("Bot" .. i)
		local model = buildBotModel(name)
		PlayerService.applyCharacterCollision(model)
		model:PivotTo(MapService.getSafeSpawn().CFrame + Vector3.new(0, 3, 0))
		model.Parent = getFolder()
		if model.PrimaryPart then
			pcall(function()
				model.PrimaryPart:SetNetworkOwner(nil) -- 서버가 물리 계산
			end)
		end
		local participant = ScoreService.addBot(i, name, model)
		local brain = {
			model = model,
			participant = participant,
			discovered = {},
			ignored = {},
			chasing = nil,
			goal = nil,
			goalSince = os.clock(),
			lastProgressPos = Vector3.zero,
			lastProgressTime = os.clock(),
			path = PathfindingService:CreatePath({
				AgentRadius = 2,
				AgentHeight = 5,
				AgentCanJump = true,
				WaypointSpacing = 6,
			}),
		}
		active[participant.participantId] = brain
		task.spawn(function()
			-- 봇마다 생각하는 타이밍을 조금씩 어긋나게
			task.wait(math.random() * BOT.THINK_INTERVAL)
			while generation == myGeneration and model.Parent do
				local ok, err = pcall(think, brain)
				if not ok then
					warn("[BotService] " .. tostring(err))
				end
				task.wait(BOT.THINK_INTERVAL)
			end
		end)
	end
end

function BotService.removeAll()
	generation += 1
	for _, brain in active do
		if brain.model then
			brain.model:Destroy()
		end
	end
	active = {}
	if botsFolder then
		botsFolder:ClearAllChildren()
	end
end

function BotService.count(): number
	local n = 0
	for _ in active do
		n += 1
	end
	return n
end

function BotService.init() end

return BotService
