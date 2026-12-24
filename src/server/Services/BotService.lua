-- BotService: 빈 자리를 채우는 봇 (기획서 8절)
--
--   * 봇은 Humanoid NPC 모델 (Roblox는 가짜 Player를 만들 수 없음). 이름 앞에 [BOT]
--   * 서버가 아는 보물 위치를 직접 쓰지 않는다. 시야 반경(25) 안 + 레이캐스트로 가려지지 않은 보물만 "발견"
--   * 발견 후 반응 지연(0.5~1.5초)을 거쳐 PathfindingService로 이동
--   * 바위·덤불·상자는 안에 쪽지가 있는지 모른 채 눈에 띄는 것을 골라 뒤져 본다 (SearchService, 4.10절)
--   * 획득은 사람과 같은 TreasureService.tryClaim (같은 거리·상태 검증)
--   * 실력은 판마다 라이벌·보통·느긋한 봇으로 나눈다 (BotSkill, GameConfig.BOT, 8.3절). 경기 중에는 바뀌지 않는다

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local Modules = script.Parent.Parent.Modules
local BotSkill = require(Modules.BotSkill)
local RoundState = require(Modules.RoundState)
local CharacterRig = require(Modules.CharacterRig)
local NpcAnimator = require(Modules.NpcAnimator)
local PicnicGear = require(Shared.PicnicGear)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)
local SearchService = require(Services.SearchService)
local SpawnService = require(Services.SpawnService)
local TreasureService = require(Services.TreasureService)

local BotService = {}

local BOT = GameConfig.BOT
local botsFolder: Folder? = nil
local active = {} -- participantId → brain
local generation = 0 -- 라운드마다 증가. 이전 라운드 루프를 멈추는 데 씀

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

local function buildBotModel(name: string, index: number): Model
	local model = CharacterRig.build(nil, "BotService")
	-- 스트리밍 중에도 봇 몸·모자·가방이 따로 놀지 않고 통째로 보이게
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	model.Name = "[BOT] " .. name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = "[BOT] " .. name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	NpcAnimator.attach(model) -- 걷기·뛰기·점프 동작
	return model
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- 층이 다른지 (과자집 2층처럼). 몸 중심은 바닥에서 3스터드 위라서 여유를 둔다
local LEVEL_GAP = 9
local function sameLevel(a: Vector3, b: Vector3): boolean
	return math.abs(a.Y - b.Y) <= LEVEL_GAP
end

-- 걸어갈 거리 어림. 층이 다르면 계단까지 돌아가는 만큼 멀게 본다
local STAIRS_DETOUR = 30
local function walkDistance(a: Vector3, b: Vector3): number
	return flatDistance(a, b) + (if sameLevel(a, b) then 0 else STAIRS_DETOUR)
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
	local skill = brain.skill
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	local params = nil
	for _, t in TreasureService.getExposed() do
		if brain.discovered[t.id] == nil and (t.position - eye).Magnitude <= skill.SIGHT_RADIUS then
			params = params or makeRaycastParams()
			local target = t.position + Vector3.new(0, 0.3, 0)
			local hit = workspace:Raycast(eye, target - eye, params)
			if not hit then
				local delay = skill.REACTION_DELAY_MIN
					+ math.random() * (skill.REACTION_DELAY_MAX - skill.REACTION_DELAY_MIN)
				brain.discovered[t.id] = now + delay
			end
		end
	end
end

-- 눈에 들어온 뒤져 볼 소품 중 가장 가까운 것. 쪽지가 들어 있는지는 보지 않는다
local function pickSearchSpot(brain, position: Vector3)
	local skill = brain.skill
	local best, bestDist = nil, skill.SIGHT_RADIUS
	for id, spot in TreasureService.getSearchSpots() do
		local d = walkDistance(spot.position, position) -- 다른 층 가구는 눈에 안 띈다
		if d <= skill.SIGHT_RADIUS and brain.wantsSearch[id] == nil then
			brain.wantsSearch[id] = math.random() < skill.SEARCH_CHANCE
		end
		if brain.wantsSearch[id] and d < bestDist then
			best, bestDist = spot, d
		end
	end
	return best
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

-- 아직 지나가 보지 않은 "숨기 좋은 곳" 중 가장 가까운 것. 쪽지가 있는지는 모른다
local function nearestUnvisited(brain, spots: { Vector3 }, from: Vector3): Vector3?
	local best, bestDist = nil, math.huge
	for _, s in spots do
		local d = walkDistance(s, from)
		if d < bestDist and d > BOT.VISITED_RADIUS then
			local visited = false
			for _, p in brain.trail do
				if walkDistance(s, p) <= BOT.VISITED_RADIUS then
					visited = true
					break
				end
			end
			if not visited then
				best, bestDist = s, d
			end
		end
	end
	return best
end

local function pickWanderGoal(brain, from: Vector3): Vector3
	-- 후보 지점(맵의 "숨기 좋은 곳") 근처를 돌아다닌다. 보물인지 아닌지는 모른다.
	local spots = TreasureService.getCandidatePositions()
	local wander = brain.skill.WANDER_RANDOMNESS
	if math.random() < brain.skill.EXPLORE then
		local unvisited = nearestUnvisited(brain, spots, from)
		if unvisited then
			table.insert(brain.trail, unvisited) -- 길이 막혀 못 가도 같은 곳을 다시 고르지 않는다
			return unvisited
		end
	end
	local jitter = 6 + 20 * wander
	if #spots == 0 or math.random() < wander * 0.3 then
		local def = MapService.getMapDef()
		for _ = 1, 6 do
			local zone = def.ZONES[def.ZONE_ORDER[math.random(1, #def.ZONE_ORDER)]]
			local lx, lz = zone.X + math.random(-15, 15), zone.Z + math.random(-15, 15)
			if not (def.isWater and def.isWater(lx, lz)) then -- 연못·바다 한가운데는 고르지 않는다
				return def.ORIGIN + Vector3.new(lx, def.groundHeight(lx, lz), lz)
			end
		end
		if #spots == 0 then
			return from
		end
	end
	-- 가까운 곳을 더 자주 고르도록 3개 뽑아 가장 가까운 것
	local best, bestDist = nil, math.huge
	for _ = 1, 3 do
		local s = spots[math.random(1, #spots)]
		local d = walkDistance(s, from)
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
	local ground = def.groundHeight(lx, lz)
	if def.isWater and def.isWater(lx, lz) then
		return best -- 흔든 자리가 물이면 후보 지점 그대로
	end
	if best.Y - o.Y - ground > LEVEL_GAP or (def.isIndoors and def.isIndoors(best.X - o.X, best.Z - o.Z)) then
		return best -- 집 안·2층은 벽이나 가구 속을 고르지 않게 후보 지점 그대로
	end
	return o + Vector3.new(lx, ground, lz)
end

local function followPath(brain, humanoid: Humanoid, root: BasePart)
	local position = root.Position
	if brain.waypoints and brain.waypointIndex <= #brain.waypoints then
		local wp = brain.waypoints[brain.waypointIndex]
		if flatDistance(wp.Position, position) < 3 and sameLevel(wp.Position, position) then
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

	-- 뒤지는 중에는 그 자리에 서 있는다
	if brain.searching then
		return
	end

	lookAround(brain, root, now)
	local lastTrail = brain.trail[#brain.trail]
	if not lastTrail or walkDistance(lastTrail, position) > BOT.VISITED_RADIUS / 2 then
		table.insert(brain.trail, position)
	end

	-- 쫓던 보물이 없어졌으면 포기
	if brain.chasing then
		local t = TreasureService.get(brain.chasing)
		if not t or t.status ~= "Available" or now - brain.goalSince > BOT.GIVE_UP_SECONDS then
			brain.ignored[brain.chasing] = true
			brain.chasing = nil
			brain.goal = nil
		elseif
			flatDistance(t.position, position) <= GameConfig.COLLECT_DISTANCE
			-- 놀이대 위처럼 높이가 안 맞으면 계속 걸어가 보고, 안 되면 위에서 포기한다
			and math.abs(t.position.Y - position.Y) <= GameConfig.COLLECT_MAX_HEIGHT_DIFF
		then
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
				local d = walkDistance(t.position, position)
				if d < bestDist then
					best, bestDist = t, d
				end
			end
		end
		if best then
			brain.chasing = best.id
			brain.spot = nil -- 눈에 보이는 쪽지가 먼저
			computePath(brain, position, best.approach or best.position) -- 가지 위·바위 틈 쪽지는 옆 땅으로
		end
	end

	-- 뒤져 보기: 소품 앞까지 가서 사람처럼 잠깐 뒤진다
	if not brain.chasing then
		local spot = brain.spot
		if spot and now - brain.goalSince > BOT.GIVE_UP_SECONDS then
			brain.wantsSearch[spot.id] = false
			brain.spot, brain.goal, spot = nil, nil, nil
		end
		if
			spot
			and flatDistance(spot.position, position) <= GameConfig.SEARCH.DISTANCE - 1
			and SearchService.inReach(position, spot) -- 벽 너머·다른 층이면 문과 계단으로 마저 걸어간다
		then
			brain.wantsSearch[spot.id] = false
			brain.spot, brain.goal, brain.waypoints = nil, nil, nil
			brain.searching = SearchService.begin(
				brain.participant,
				spot.id,
				function()
					return if root.Parent then root.Position else nil
				end,
				brain.skill.SEARCH_SECONDS,
				function()
					brain.searching = false
					brain.lastProgressTime = os.clock()
				end
			)
			if brain.searching then
				humanoid:MoveTo(position - Vector3.new(0, 3, 0)) -- 지금 자리로 = 멈춤
				return
			end
		elseif not spot then
			spot = pickSearchSpot(brain, position)
			if spot then
				brain.spot = spot
				computePath(brain, position, spot.approach or spot.position)
			end
		end
	end

	-- 돌아다니기
	if not brain.chasing and not brain.spot then
		if not brain.goal or walkDistance(brain.goal, position) < 4 or now - brain.goalSince > BOT.GIVE_UP_SECONDS then
			computePath(brain, position, pickWanderGoal(brain, position))
		end
	end

	-- 막혔으면 점프 후 경로 다시 찾기
	if (position - brain.lastProgressPos).Magnitude > 2 then
		brain.lastProgressPos = position
		brain.lastProgressTime = now
	elseif now - brain.lastProgressTime > BOT.STUCK_SECONDS and brain.goal then
		humanoid.Jump = true
		local since = brain.goalSince
		computePath(brain, position, brain.goal)
		brain.goalSince = since -- 같은 목표를 다시 찾는 것이므로 포기 시간은 이어서 잰다
	end

	-- 사람처럼 가끔 폴짝 뛰기 (움직이는 중일 때만)
	if brain.goal and math.random() < BOT.HOP_CHANCE then
		humanoid.Jump = true
	end

	followPath(brain, humanoid, root)
end

-- 라운드용 봇 count명 생성 (Preparing에서 호출). level: 이번 판 라이벌 세기 (0~1)
function BotService.spawnBots(count: number, level: number)
	BotService.removeAll()
	generation += 1
	local myGeneration = generation
	local names = table.clone(BOT.NAMES)
	local roster = BotSkill.roster(count, level, BOT, math.random)
	for i = 1, count do
		local name = table.remove(names, math.random(1, #names)) or ("Bot" .. i)
		local model = buildBotModel(name, i)
		PlayerService.applyCharacterCollision(model)
		model:PivotTo(MapService.getSafeSpawn().CFrame + Vector3.new(0, 3, 0))
		model.Parent = getFolder()
		-- 원복·모자·가방은 Workspace에 들어가 관절·머리카락 위치가 맞춰진 뒤에 입힌다 (플레이어와 같은 순서)
		PicnicGear.equip(model, i)
		if model.PrimaryPart then
			pcall(function()
				model.PrimaryPart:SetNetworkOwner(nil) -- 서버가 물리 계산
			end)
		end
		local participant = ScoreService.addBot(i, name, model)
		participant.speedRatio = roster[i].skill.SPEED_RATIO
		local brain = {
			model = model,
			participant = participant,
			tier = roster[i].tier,
			skill = roster[i].skill,
			discovered = {},
			ignored = {},
			wantsSearch = {}, -- 소품 자리 ID → 뒤져 볼지 (한 번 정하면 그대로, 뒤졌으면 false)
			trail = {}, -- 지나온 자리 (안 가 본 곳을 고를 때 쓴다)
			spot = nil, -- 뒤지러 가는 소품
			searching = false,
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
				-- 물(연못·시냇물·바다)은 돌아가거나 다리로 건넌다. 과자집 미끄럼틀 대신 계단으로 다닌다
				Costs = { Water = math.huge, Slide = math.huge },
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
