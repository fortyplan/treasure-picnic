-- TreasureService: 보물 상태 관리와 획득 판정 (기획서 4.4, 4.5, 6절, 9절)
--
--   * 보물은 Workspace에 만들지 않는다. 서버 메모리에만 있다 (VisibilityService가 반경 안의 것만 알려줌)
--   * 상태: Available → Claimed → Removed
--   * tryClaim: 사람과 봇이 같은 함수를 쓴다. 상태 확인과 Claimed 변경 사이에 yield가 없어서
--     동시에 두 요청이 와도 먼저 처리된 하나만 성공한다 (6.4절)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local TreasureConfig = require(Shared.TreasureConfig)
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Parent.Modules
local TreasurePlacement = require(Modules.TreasurePlacement)
local RoundRules = require(Modules.RoundRules)
local RoundState = require(Modules.RoundState)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local AntiExploit = require(Modules.AntiExploit)
local ScoreService = require(Services.ScoreService)

local TreasureService = {}

local treasures = {} -- id → treasure (18절 형태)
local usedSpawnIds = {} -- 이번 라운드에 쓴 후보 지점
local candidates = {}
local searchSpots = {} -- 자리 ID → 후보 지점 (search만)
local lastSpecialZone: string? = nil
local roundNumber = 0
local claimedListeners = {}
local addedListeners = {}

local rng = {
	next = function()
		return math.random()
	end,
}

local function newTreasure(id: string, typeName: string, candidate, isFinalEvent: boolean)
	return {
		id = id,
		type = typeName,
		spawnPointId = candidate.id,
		zone = candidate.zone,
		spot = candidate.spot, -- 힌트 NPC가 말하는 장소 (4.7절)
		position = candidate.position,
		pose = candidate.pose, -- 쪽지를 놓은 모양·방향 (클라이언트가 그린다)
		yaw = candidate.yaw,
		approach = candidate.approach or candidate.position, -- 봇이 서는 자리
		score = TreasureConfig.Types[typeName].score,
		status = "Available",
		hidden = candidate.search == true, -- 뒤져야 나온다 (4.10절). 그 전에는 누구에게도 알리지 않는다
		isFinalEvent = isFinalEvent,
	}
end

-- 라운드 준비: 이번 소품 배치의 후보 지점에서 33개 선정 (기본 30 + 꽝 3)
function TreasureService.prepareRound()
	TreasureService.clear()
	roundNumber += 1
	candidates = MapService.getSpawnCandidates()
	for _, c in candidates do
		if c.search then
			searchSpots[c.id] = c
		end
	end
	local counts = {}
	for typeName, info in GameConfig.TREASURE_TYPES do
		counts[typeName] = info.Count
	end
	local assignments = TreasurePlacement.select(candidates, {
		counts = counts,
		zoneCap = GameConfig.TREASURE_ZONE_CAP,
		minDistances = GameConfig.TREASURE_MIN_DISTANCES,
		avoidSpecialZone = lastSpecialZone,
		hiddenCount = GameConfig.SEARCH.HIDDEN_COUNT,
		outdoorCap = MapService.getMapDef().OUTDOOR_NOTES, -- 과자 나라는 대부분 집 안에 숨긴다
	}, rng)
	-- ID 순서로 종류를 짐작할 수 없게 섞는다 (꽝 쪽지가 ID로 드러나지 않게)
	assignments = TreasurePlacement.shuffled(assignments, rng)
	for i, a in assignments do
		local id = ("T%d_%02d"):format(roundNumber, i)
		treasures[id] = newTreasure(id, a.treasureType, a.candidate, false)
		usedSpawnIds[a.candidate.id] = true
		if a.treasureType == "Special" then
			lastSpecialZone = a.candidate.zone
		end
	end
	print(
		("[TreasureService] 라운드 %d: 후보 %d개 중 보물 %d개 배치"):format(
			roundNumber,
			#candidates,
			#assignments
		)
	)
end

-- 마지막 30초 반짝 쪽지 (9.1절)
function TreasureService.spawnEventTreasures(participantPositions: { Vector3 })
	local chosen = TreasurePlacement.selectEventPoints(
		candidates,
		usedSpawnIds,
		participantPositions,
		GameConfig.FINAL_EVENT_TREASURE_COUNT,
		GameConfig.EVENT_MIN_DISTANCE_FROM_PARTICIPANTS,
		GameConfig.EVENT_MIN_DISTANCE_BETWEEN,
		rng
	)
	local created = {}
	for i, c in chosen do
		local id = ("T%d_E%d"):format(roundNumber, i)
		local t = newTreasure(id, "Event", c, true)
		treasures[id] = t
		usedSpawnIds[c.id] = true
		table.insert(created, t)
	end
	for _, fn in addedListeners do
		task.spawn(fn, created)
	end
	return created
end

function TreasureService.getAvailable()
	local list = {}
	for _, t in treasures do
		if t.status == "Available" then
			table.insert(list, t)
		end
	end
	return list
end

-- 눈에 보이는 보물만. 클라이언트에 알리거나 봇의 눈에 보이는 것은 반드시 이것을 쓴다
-- (뒤져야 나오는 쪽지는 SearchService로 뒤진 사람만 찾는다, 4.10절)
function TreasureService.getExposed()
	local list = {}
	for _, t in treasures do
		if t.status == "Available" and not t.hidden then
			table.insert(list, t)
		end
	end
	return list
end

-- 이번 라운드에 뒤져 볼 수 있는 자리 전부 (쪽지가 있든 없든, 있는지는 알려 주지 않음)
function TreasureService.getSearchSpots()
	return searchSpots
end

-- 그 자리에 아직 남아 있는 숨은 쪽지 (서버 안에서만 쓴다)
function TreasureService.getHiddenAt(spotId: string)
	for _, t in treasures do
		if t.hidden and t.spawnPointId == spotId and t.status == "Available" then
			return t
		end
	end
	return nil
end

-- 힌트 NPC용: 라운드 시작 때 숨긴 보물 전부 (이미 주운 것 포함, 4.7절)
-- 주운 보물도 넣어서 "이미 누가 가져갔을 수도 있는" 힌트가 된다. 무엇을 뺄지는 NpcHints가 정한다.
function TreasureService.getRoundTreasures()
	local list = {}
	for _, t in treasures do
		table.insert(list, t)
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

function TreasureService.get(id: string)
	return treasures[id]
end

-- 위치 정보 없이 후보 지점 위치만 (봇이 돌아다닐 목적지로 쓴다. 보물 여부는 알려주지 않음)
function TreasureService.getCandidatePositions(): { Vector3 }
	local list = {}
	for _, c in candidates do
		table.insert(list, c.approach or c.position) -- 소품 위 쪽지는 그 앞에 서는 자리
	end
	return list
end

local function skyCenter(): Vector3?
	local def = MapService.getMapDef()
	return def and def.ORIGIN or nil
end

local function skyHalf(): number?
	local def = MapService.getMapDef()
	return def and def.HALF_SIZE or nil
end

-- 획득 시도. 성공하면 true, 실패하면 false와 이유.
-- position: 서버가 본 참가자 위치 (HumanoidRootPart)
-- viaSearch: 뒤지기를 끝낸 SearchService만 true로 부른다
function TreasureService.tryClaim(
	participant,
	treasureId: string,
	position: Vector3,
	viaSearch: boolean?
): (boolean, string?)
	if not RoundRules.canCollect(RoundState.get()) then
		return false, "not_playing"
	end
	if not participant or participant.left then
		return false, "not_participant"
	end
	local t = treasures[treasureId]
	-- 숨은 쪽지의 ID를 짐작해서 뒤지지 않고 주우려는 요청도 없는 ID로 취급한다
	if not t or (t.hidden and not viaSearch) then
		return false, "unknown_id"
	end
	if t.status ~= "Available" then
		return false, "already_claimed"
	end
	local flat = Vector3.new(position.X - t.position.X, 0, position.Z - t.position.Z).Magnitude
	local reach = if t.hidden then GameConfig.SEARCH.DISTANCE else GameConfig.COLLECT_DISTANCE
	local maxDistance = reach + GameConfig.COLLECT_SERVER_TOLERANCE
	if flat > maxDistance then
		return false, "too_far"
	end
	if
		math.abs(position.Y - t.position.Y)
		> GameConfig.COLLECT_MAX_HEIGHT_DIFF + GameConfig.COLLECT_SERVER_HEIGHT_TOLERANCE
	then
		return false, "too_far"
	end
	-- 여기부터 yield 없이 처리 (원자성)
	t.status = "Claimed"
	ScoreService.recordCollect(participant, t, workspace:GetServerTimeNow())
	t.status = "Removed"

	Remotes.get("TreasureCollected"):FireAllClients({
		treasureId = t.id,
		treasureType = t.type,
		score = t.score,
		collectorId = participant.participantId,
		collectorName = participant.displayName,
		isBot = participant.isBot,
		-- 특별 쪽지만 주운 자리를 보낸다: 모두의 화면에서 그 자리에 폭죽이 터진다 (6.6절).
		-- 이미 주워서 없어진 쪽지 자리라 남은 쪽지 위치는 드러나지 않는다.
		position = if t.type == "Special" then t.position else nil,
		-- 하늘 불꽃놀이는 맵 전체 하늘에 (맵 가운데와 반 너비)
		skyCenter = if t.type == "Special" then skyCenter() else nil,
		skyHalf = if t.type == "Special" then skyHalf() else nil,
	})
	ScoreService.broadcastStandings()
	for _, fn in claimedListeners do
		task.spawn(fn, t, participant)
	end
	return true, nil
end

function TreasureService.onClaimed(fn)
	table.insert(claimedListeners, fn)
end

function TreasureService.onAdded(fn)
	table.insert(addedListeners, fn)
end

-- 라운드 종료: 남은 보물 모두 제거 (반짝 쪽지 포함)
function TreasureService.clear()
	for _, t in treasures do
		t.status = "Removed"
	end
	treasures = {}
	usedSpawnIds = {}
	searchSpots = {}
end

-- 클라이언트 줍기 요청 (보물 ID만 받는다, 기획서 20·21절)
local function onRequestPickup(player: Player, treasureId: unknown)
	if typeof(treasureId) ~= "string" or #treasureId > 24 then
		AntiExploit.flag(player, "bad_pickup_arg")
		return
	end
	if not AntiExploit.allowPickup(player) then
		return
	end
	local participant = ScoreService.getByPlayer(player)
	if not participant then
		AntiExploit.flag(player, "pickup_not_participant")
		return
	end
	local root = PlayerService.getRoot(player)
	if not root then
		return
	end
	local ok, reason = TreasureService.tryClaim(participant, treasureId, root.Position)
	if not ok then
		if reason == "too_far" then
			AntiExploit.flag(player, "pickup_too_far", treasureId)
		elseif reason == "unknown_id" then
			AntiExploit.flag(player, "pickup_unknown_id", treasureId)
		end
		-- already_claimed, not_playing은 정상적으로 생길 수 있음 (다른 사람이 먼저 주움 등)
	end
end

function TreasureService.init()
	Remotes.get("RequestPickup").OnServerEvent:Connect(onRequestPickup)
end

return TreasureService
