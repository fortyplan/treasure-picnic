-- SearchService: 바위·덤불·상자 뒤져서 찾기 (기획서 v1.15, 4.10절)
--
--   * 소품의 자리 ID만 받는다. 쪽지가 있는지는 뒤지기가 끝난 뒤 그 사람에게만 알려 준다
--   * 사람은 SEARCH.SECONDS, 봇은 BOT.SEARCH_SECONDS 동안 뒤진다. 그사이 멀어졌으면 취소
--   * 쪽지가 있으면 바로 그 사람 것이 된다 (TreasureService.tryClaim, 줍기와 같은 규칙)
--   * 두 사람이 같은 곳을 뒤지면 먼저 끝낸 사람이 가져가고, 나중 사람에게는 빈 곳이다
--   * 사람과 봇이 같은 함수를 쓴다

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local TreasureConfig = require(Shared.TreasureConfig)
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Parent.Modules
local AntiExploit = require(Modules.AntiExploit)
local RoundRules = require(Modules.RoundRules)
local RoundState = require(Modules.RoundState)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)
local TreasureService = require(Services.TreasureService)

local SearchService = {}

local searching: { [any]: boolean } = {} -- 참가자 데이터 → 지금 뒤지는 중

-- 집 안 가구는 그 집 안에서만 (벽 너머 바깥에서는 안 된다)
local function sameHouse(position: Vector3, spot): boolean
	local def = MapService.getMapDef()
	if not spot.indoor or not def.houseAt then
		return true
	end
	local function house(p: Vector3): string?
		return def.houseAt(p.X - def.ORIGIN.X, p.Z - def.ORIGIN.Z)
	end
	return house(position) == house(spot.position)
end

local function inReach(position: Vector3, spot): boolean
	if not sameHouse(position, spot) then
		return false
	end
	local flat = Vector3.new(position.X - spot.position.X, 0, position.Z - spot.position.Z).Magnitude
	return flat <= GameConfig.SEARCH.DISTANCE + GameConfig.COLLECT_SERVER_TOLERANCE
		and math.abs(position.Y - spot.position.Y)
			<= GameConfig.COLLECT_MAX_HEIGHT_DIFF + GameConfig.COLLECT_SERVER_HEIGHT_TOLERANCE
end

SearchService.inReach = inReach -- 봇이 가구 앞에 다 왔는지 볼 때도 쓴다

local function finish(participant, spot, position: Vector3?): string
	if not RoundRules.canCollect(RoundState.get()) or participant.left then
		return "cancelled"
	end
	if not position or not inReach(position, spot) then
		return "cancelled"
	end
	local treasure = TreasureService.getHiddenAt(spot.id)
	if not treasure then
		return "empty"
	end
	local player = participant.player
	if player then
		-- 쪽지가 튀어나오는 모습을 그리도록 이 사람에게만 먼저 알린다 (꽝은 여기서도 일반 쪽지로)
		Remotes.get("SearchResult"):FireClient(player, { spotId = spot.id, result = "found" })
		Remotes.get("TreasureVisible"):FireClient(player, {
			{
				id = treasure.id,
				type = TreasureConfig.publicType(treasure.type),
				position = treasure.position,
				pose = treasure.pose,
				yaw = treasure.yaw,
			},
		})
	end
	TreasureService.tryClaim(participant, treasure.id, position, true)
	return "found"
end

-- 뒤지기 시작. 시작하지 못하면 false와 이유. seconds가 0이면 이 안에서 바로 끝난다.
-- getPosition: 지금 참가자 위치를 돌려주는 함수, onDone(result): "found" | "empty" | "cancelled"
function SearchService.begin(
	participant,
	spotId: string,
	getPosition: () -> Vector3?,
	seconds: number,
	onDone: ((string) -> ())?
): (boolean, string?)
	if not RoundRules.canCollect(RoundState.get()) then
		return false, "not_playing"
	end
	local spot = TreasureService.getSearchSpots()[spotId]
	if not spot then
		return false, "unknown_spot"
	end
	if searching[participant] then
		return false, "busy"
	end
	local position = getPosition()
	if not position or not inReach(position, spot) then
		return false, "too_far"
	end
	local function complete()
		searching[participant] = nil
		local result = finish(participant, spot, getPosition())
		if onDone then
			onDone(result)
		end
	end
	if seconds <= 0 then
		complete()
	else
		searching[participant] = true
		task.delay(seconds, complete)
	end
	return true, nil
end

local function onRequestSearch(player: Player, spotId: unknown)
	if typeof(spotId) ~= "string" or #spotId > 24 then
		AntiExploit.flag(player, "bad_search_arg")
		return
	end
	if not AntiExploit.allowPickup(player) then
		return
	end
	local participant = ScoreService.getByPlayer(player)
	if not participant then
		AntiExploit.flag(player, "search_not_participant")
		return
	end
	local function send(result: string)
		if player.Parent == Players then
			Remotes.get("SearchResult"):FireClient(player, { spotId = spotId, result = result })
		end
	end
	local ok, reason = SearchService.begin(
		participant,
		spotId,
		function()
			local root = PlayerService.getRoot(player)
			return if root then root.Position else nil
		end,
		GameConfig.SEARCH.SECONDS,
		function(result)
			if result ~= "found" then -- "found"는 쪽지보다 먼저 보내야 해서 finish가 보냈다
				send(result)
			end
		end
	)
	if not ok then
		if reason == "too_far" then
			AntiExploit.flag(player, "search_too_far", spotId)
		elseif reason == "unknown_spot" then
			AntiExploit.flag(player, "search_unknown_spot", spotId)
		end
		if reason ~= "busy" then
			send("cancelled")
		end
	end
end

function SearchService.init()
	Remotes.get("RequestSearch").OnServerEvent:Connect(onRequestSearch)
end

return SearchService
