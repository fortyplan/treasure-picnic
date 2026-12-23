-- DataService: 누적 기록 저장 (기획서 12절)
--
--   * DataStoreService + UpdateAsync. 라운드 결과를 "변화량(delta)"으로 모아 두었다가 저장 시
--     저장소의 최신 값에 더한다. 그래서 불러오기에 실패했더라도 기존 기록을 덮어쓰지 않는다.
--   * 라운드 종료 시 참가자 기록을 묶어서 저장. 보물 획득마다 저장하지 않음
--   * 퇴장 시, 서버 종료 시(BindToClose) 저장
--   * 실패하면 재시도, 그래도 실패하면 다음 저장 때 다시 시도. 게임 진행은 멈추지 않는다
--   * 봇 기록은 저장하지 않는다
--   * Studio에서 API 접근이 꺼져 있으면 저장 없이 진행 (Output에 한 번 안내)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Remotes = require(Shared.Remotes)

local BotSkill = require(script.Parent.Parent.Modules.BotSkill)
local RecordSchema = require(script.Parent.Parent.Modules.RecordSchema)
local ScoreService = require(script.Parent.ScoreService)

local DataService = {}

type Profile = {
	record: any, -- 화면 표시용 (불러온 값 + 이번 서버에서 더한 값)
	pending: any, -- 아직 저장 안 된 변화량
	saving: boolean,
	lastSave: number,
	loaded: boolean,
}

local profiles: { [Player]: Profile } = {}
local store: DataStore? = nil
local storeDisabled = false

local function key(userId: number): string
	return "user_" .. userId
end

local function getStore(): DataStore?
	if storeDisabled then
		return nil
	end
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DATASTORE_NAME)
	end)
	if ok then
		store = result
		return store
	end
	storeDisabled = true
	warn(
		"[DataService] DataStore를 쓸 수 없어 기록 저장을 끕니다. Studio라면 게임을 게시하고 "
			.. "Game Settings > Security > Enable Studio Access to API Services를 켜 주세요. ("
			.. tostring(result)
			.. ")"
	)
	return nil
end

-- Studio에서 API 접근이 꺼져 있을 때 나는 오류면 저장을 아예 끈다 (재시도해도 소용없음)
local function disableIfNoAccess(err: any): boolean
	local text = tostring(err)
	if
		string.find(text, "StudioAccessToApisNotAllowed")
		or string.find(text, "API Services")
		or string.find(text, "publish")
	then
		if not storeDisabled then
			storeDisabled = true
			warn(
				"[DataService] Studio에서 DataStore 접근이 꺼져 있어 기록 저장을 끕니다. 게임을 게시하고 "
					.. "Game Settings > Security > Enable Studio Access to API Services를 켜 주세요."
			)
		end
		return true
	end
	return false
end

local function sendRecord(player: Player)
	local profile = profiles[player]
	if profile and player.Parent == Players then
		Remotes.get("RecordUpdated"):FireClient(player, profile.record)
	end
end

local function load(player: Player)
	local profile: Profile = {
		record = RecordSchema.default(),
		pending = RecordSchema.emptyDelta(),
		saving = false,
		lastSave = 0,
		loaded = false,
	}
	profiles[player] = profile
	local ds = getStore()
	if ds then
		for attempt = 1, GameConfig.SAVE_RETRIES do
			local ok, data = pcall(function()
				return ds:GetAsync(key(player.UserId))
			end)
			if ok then
				-- 불러오는 사이에 쌓인 변화량도 반영
				profile.record = RecordSchema.apply(RecordSchema.migrate(data), profile.pending)
				profile.loaded = true
				break
			end
			warn(
				("[DataService] 불러오기 실패 (%d/%d): %s"):format(
					attempt,
					GameConfig.SAVE_RETRIES,
					tostring(data)
				)
			)
			task.wait(GameConfig.SAVE_RETRY_DELAY * attempt)
		end
	end
	if profiles[player] == profile then
		sendRecord(player)
	end
end

-- 대기 중인 변화량 저장. 성공하면 true
function DataService.save(player: Player, force: boolean?): boolean
	local profile = profiles[player]
	if not profile or profile.saving or RecordSchema.isEmpty(profile.pending) then
		return true
	end
	if not force and os.clock() - profile.lastSave < GameConfig.AUTOSAVE_MIN_INTERVAL then
		-- 너무 잦은 저장 방지: 조금 뒤에 다시
		task.delay(GameConfig.AUTOSAVE_MIN_INTERVAL, function()
			if profiles[player] == profile then
				DataService.save(player)
			end
		end)
		return true
	end
	local ds = getStore()
	if not ds then
		return false
	end
	profile.saving = true
	local snapshot = profile.pending
	profile.pending = RecordSchema.emptyDelta()
	local saved = false
	for attempt = 1, GameConfig.SAVE_RETRIES do
		local ok, err = pcall(function()
			ds:UpdateAsync(key(player.UserId), function(old)
				return RecordSchema.apply(RecordSchema.migrate(old), snapshot)
			end)
		end)
		if ok then
			saved = true
			break
		end
		if disableIfNoAccess(err) then
			break
		end
		warn(("[DataService] 저장 실패 (%d/%d): %s"):format(attempt, GameConfig.SAVE_RETRIES, tostring(err)))
		task.wait(GameConfig.SAVE_RETRY_DELAY * attempt)
	end
	if not saved then
		-- 다음 저장 때 다시 시도하도록 되돌려 놓는다
		profile.pending = RecordSchema.mergeDelta(snapshot, profile.pending)
	end
	profile.saving = false
	profile.lastSave = os.clock()
	if saved and not RecordSchema.isEmpty(profile.pending) and profiles[player] == profile then
		-- 저장하는 사이에 새 결과가 쌓였으면 다음 차례에 저장
		task.spawn(DataService.save, player)
	end
	return saved
end

-- 라운드 결과 반영 (Results 단계에서 호출). winnerSet: participantId → true
function DataService.recordRound(participants, winnerSet)
	for _, p in participants do
		if not p.isBot and not p.left and p.player and profiles[p.player] then
			local profile = profiles[p.player]
			local delta = RecordSchema.deltaFromRound(p, winnerSet[p.participantId] == true)
			local bestBotScore: number? = nil
			for _, other in participants do
				if other.isBot then
					bestBotScore = math.max(bestBotScore or 0, other.score)
				end
			end
			-- 봇이 없었거나 쪽지를 하나도 줍지 않은 판(자리 비움 등)은 실력으로 보지 않는다
			if bestBotScore and p.collectedCount > 0 then
				delta.rivalLevel = BotSkill.nextLevel(
					profile.record.rivalLevel,
					ScoreService.botsAbove(p.participantId),
					p.score,
					bestBotScore,
					GameConfig.BOT
				)
			end
			profile.pending = RecordSchema.mergeDelta(profile.pending, delta)
			profile.record = RecordSchema.apply(profile.record, delta)
			sendRecord(p.player)
			task.spawn(DataService.save, p.player)
		end
	end
end

function DataService.getRecord(player: Player)
	local profile = profiles[player]
	return profile and profile.record
end

-- 이 사람에게 맞는 라이벌 봇 세기 (0~1). 기록을 아직 못 불러왔으면 처음 온 사람처럼 0
function DataService.getRivalLevel(player: Player): number
	local profile = profiles[player]
	return if profile then profile.record.rivalLevel else 0
end

function DataService.init()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			local started = os.clock()
			while profile.saving and os.clock() - started < 15 do
				task.wait(0.2)
			end
			DataService.save(player, true)
		end
		profiles[player] = nil
	end)
	game:BindToClose(function()
		local remaining = 0
		for player in profiles do
			remaining += 1
			task.spawn(function()
				DataService.save(player, true)
				remaining -= 1
			end)
		end
		local started = os.clock()
		while remaining > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return DataService
