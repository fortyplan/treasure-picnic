-- RoundService: 라운드 상태 진행 (기획서 3절, 9절)
--
-- Waiting → Preparing → Countdown(10) → Playing(180, 150초부터 FinalEvent) → Ending(4) → Results(15)
-- → Intermission(5) → Waiting
--
--   * 사람 1명 이상이면 20초 뒤 시작, 10명이면 즉시. 빈 자리는 봇으로 채워 항상 10명
--   * 라운드 도중 들어온 사람은 대기실에서 기다렸다가 다음 라운드 참가
--   * 라운드 중 사람이 0명이 되면 즉시 정리하고 Waiting으로
--   * 클라이언트 타이머는 매초 신호 없이 endsAt(workspace:GetServerTimeNow 기준)으로 계산

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Parent.Modules
local BotSkill = require(Modules.BotSkill)
local RoundRules = require(Modules.RoundRules)
local RoundState = require(Modules.RoundState)

local Services = script.Parent
local BotService = require(Services.BotService)
local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local NpcService = require(Services.NpcService)
local PlayerService = require(Services.PlayerService)
local PodiumService = require(Services.PodiumService)
local RewardService = require(Services.RewardService)
local ScoreService = require(Services.ScoreService)
local SpawnService = require(Services.SpawnService)
local TreasureService = require(Services.TreasureService)
local VisibilityService = require(Services.VisibilityService)

local RoundService = {}

local current = {
	state = "Waiting",
	endsAt = nil :: number?,
	timeOfDay = nil :: string?,
	mapId = nil :: string?,
	isFinalEvent = false,
}
local lastResult = nil
local devSkip = false

local function now(): number
	return workspace:GetServerTimeNow()
end

local function payload()
	return {
		state = current.state,
		endsAt = current.endsAt,
		timeOfDay = current.timeOfDay,
		mapId = current.mapId,
		isFinalEvent = current.isFinalEvent,
		humans = #Players:GetPlayers(),
		participants = #ScoreService.list(),
	}
end

local function broadcast()
	Remotes.get("RoundStateChanged"):FireAllClients(payload())
end

local function setState(state: string, duration: number?)
	current.state = state
	current.endsAt = if duration then now() + duration else nil
	if state ~= "Playing" then
		current.isFinalEvent = false
	end
	RoundState.set(state)
	broadcast()
	print(("[RoundService] %s%s"):format(state, if duration then (" (%ds)"):format(duration) else ""))
end

local function waitingSeconds(): number
	if RunService:IsStudio() then
		return GameConfig.DEV.WAITING_SECONDS
	end
	return GameConfig.WAITING_SECONDS
end

-- endsAt까지 기다린다. 중간에 사람이 모두 나가면 false
local function waitUntilEnd(onTick: (() -> ())?): boolean
	while current.endsAt and now() < current.endsAt do
		if RoundRules.shouldAbort(current.state, ScoreService.humanCount()) then
			return false
		end
		if devSkip then
			devSkip = false
			return true
		end
		if onTick then
			onTick()
		end
		task.wait(0.1)
	end
	return true
end

local function cleanupRound()
	SpawnService.setFrozen(false)
	BotService.removeAll()
	TreasureService.clear()
	NpcService.clear()
	RewardService.endRound()
	VisibilityService.clearAll()
	ScoreService.clear()
end

local function runWaiting()
	setState("Waiting", nil)
	local waitStart: number? = nil
	while true do
		local humans = #Players:GetPlayers()
		if humans >= GameConfig.MIN_HUMANS_TO_START then
			if not waitStart then
				waitStart = now()
				current.endsAt = waitStart + waitingSeconds()
				broadcast()
			end
		elseif waitStart then
			waitStart = nil
			current.endsAt = nil
			broadcast()
		end
		local waited = if waitStart then now() - waitStart else 0
		if devSkip and humans > 0 then
			devSkip = false
			return
		end
		if RoundRules.shouldStart(humans, waited, GameConfig, waitingSeconds()) then
			return
		end
		task.wait(0.2)
	end
end

local function runPreparing()
	setState("Preparing", nil)
	ScoreService.clear()
	-- 참가자: 지금 서버에 있는 사람 전원 (최대 10)
	local humans = Players:GetPlayers()
	for i, player in humans do
		if i > GameConfig.PARTICIPANTS_PER_ROUND then
			break
		end
		ScoreService.addHuman(player)
		if not player.Character then
			player:LoadCharacter()
		end
	end
	current.mapId = MapService.pickNextMap()
	current.timeOfDay = MapService.pickRandomTimeOfDay()
	MapService.pickNextLayout()
	TreasureService.prepareRound()
	NpcService.prepareRound()
	local levels = {}
	for _, p in ScoreService.list() do
		table.insert(levels, DataService.getRivalLevel(p.player))
	end
	BotService.spawnBots(
		RoundRules.botsNeeded(ScoreService.humanCount(), GameConfig.PARTICIPANTS_PER_ROUND),
		BotSkill.roundLevel(levels)
	)
	SpawnService.setFrozen(true)
	SpawnService.placeAtStart()
	RewardService.startRound() -- 지난 판에 받은 쪽지 선물을 입힌다 (4.8절)
	ScoreService.broadcastStandings()
end

local function runPlaying(): boolean
	SpawnService.setFrozen(false)
	setState("Playing", GameConfig.ROUND_SECONDS)
	local startedAt = now()
	return waitUntilEnd(function()
		if
			not current.isFinalEvent
			and RoundRules.isFinalEvent(now() - startedAt, GameConfig.ROUND_SECONDS, GameConfig.FINAL_EVENT_SECONDS)
		then
			current.isFinalEvent = true
			RoundState.setFinalEvent(true)
			local positions = {}
			for _, p in ScoreService.list() do
				local model = if p.isBot then p.botModel else (p.player and p.player.Character)
				local root = model and model:FindFirstChild("HumanoidRootPart")
				if root then
					table.insert(positions, root.Position)
				end
			end
			local created = TreasureService.spawnEventTreasures(positions)
			print(("[RoundService] 마지막 30초 이벤트: 반짝 쪽지 %d개"):format(#created))
			Remotes.get("FinalEventStarted"):FireAllClients({ endsAt = current.endsAt, count = #created })
			broadcast()
		end
	end)
end

local function runResults()
	local result, winnerSet = ScoreService.resultPayload()
	lastResult = result
	setState("Results", GameConfig.RESULT_SECONDS)
	-- 시상식 신호를 결과표보다 먼저 보낸다 (받은 클라이언트는 시상식이 끝난 뒤 결과표를 연다)
	local ok, err = pcall(PodiumService.stage, result)
	if not ok then
		warn("[RoundService] 시상식 오류: " .. tostring(err))
	end
	Remotes.get("ResultUpdated"):FireAllClients(result)
	DataService.recordRound(ScoreService.list(), winnerSet)
	waitUntilEnd()
end

local function runRound()
	runPreparing()

	setState("Countdown", GameConfig.COUNTDOWN_SECONDS)
	if not waitUntilEnd() then
		return false
	end

	if not runPlaying() then
		return false
	end

	setState("Ending", GameConfig.ENDING_SECONDS)
	SpawnService.setFrozen(true) -- 종료 연출 중에는 멈춤 (획득은 RoundRules가 차단)
	if not waitUntilEnd() then
		return false
	end

	runResults()

	setState("Intermission", GameConfig.INTERMISSION_SECONDS)
	SpawnService.setFrozen(false)
	BotService.removeAll()
	TreasureService.clear()
	NpcService.clear()
	SpawnService.sendAllHumansToLobby()
	RewardService.endRound() -- 이번 판 선물은 여기까지
	ScoreService.clear()
	waitUntilEnd()
	return true
end

-- 캐릭터가 생길 때 어디에 둘지 (PlayerService가 물어봄)
local function resolveSpawn(player: Player): CFrame?
	local participant = ScoreService.getByPlayer(player)
	if not participant then
		return MapService.lobbyCFrameFor(player) -- 대기실의 비어 있는 시작 자리
	end
	local state = current.state
	if state == "Preparing" or state == "Countdown" then
		return SpawnService.startCFrame(participant.participantId)
	elseif state == "Playing" or state == "Ending" then
		return MapService.getSafeSpawn().CFrame -- 점수는 유지 (3.6절)
	end
	return MapService.lobbyCFrameFor(player)
end

function RoundService.getState(): string
	return current.state
end

function RoundService.getLastResult()
	return lastResult
end

-- 개발용: 지금 단계를 바로 끝냄 (Waiting이면 바로 시작)
function RoundService.devSkip()
	devSkip = true
end

function RoundService.init()
	PlayerService.setSpawnResolver(resolveSpawn)
	PlayerService.onCharacterAdded(function(player)
		local participant = ScoreService.getByPlayer(player)
		if participant then
			SpawnService.refresh(participant)
		end
	end)
	-- 새로 들어온 사람에게 현재 상태 알려주기
	Players.PlayerAdded:Connect(function(player)
		task.wait(1)
		if player.Parent == Players then
			Remotes.get("RoundStateChanged"):FireClient(player, payload())
			if current.state ~= "Waiting" then
				Remotes.get("ScoreUpdated"):FireClient(player, ScoreService.standingsPayload())
			end
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(broadcast)
	end)
end

function RoundService.start()
	task.spawn(function()
		while true do
			runWaiting()
			local ok, finished = pcall(runRound)
			if not ok then
				warn("[RoundService] 라운드 오류: " .. tostring(finished))
			elseif not finished then
				print("[RoundService] 사람이 모두 나가서 라운드를 중단합니다")
			end
			if not ok or not finished then
				-- 정리 중 오류가 나도 라운드 루프는 계속 돌아야 한다
				local cleaned, err = pcall(function()
					cleanupRound()
					SpawnService.sendAllHumansToLobby()
				end)
				if not cleaned then
					warn("[RoundService] 정리 오류: " .. tostring(err))
				end
			end
		end
	end)
end

return RoundService
