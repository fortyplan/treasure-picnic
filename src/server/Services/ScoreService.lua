-- ScoreService: 라운드 참가자(사람 + 봇)와 점수, 순위 (기획서 10절, 19절)
-- 참가자·점수·순위는 처음부터 "사람 또는 봇"을 같은 형태로 다룬다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Ranking = require(Shared.Ranking)
local Remotes = require(Shared.Remotes)

local ScoreService = {}

-- participantId → 참가자 데이터 (기획서 19절 + 내부용 player/bot 참조)
local participants = {}
local order = {} -- 참가 순서 (출발 위치 배정용)

local TYPE_FIELD = {
	Normal = "normalCount",
	Golden = "goldenCount",
	Special = "specialCount",
	Event = "eventCount",
}

local function newData(participantId: string, isBot: boolean, userId: number?, displayName: string)
	return {
		participantId = participantId,
		isBot = isBot,
		userId = userId,
		displayName = displayName,
		score = 0,
		collectedCount = 0,
		normalCount = 0,
		goldenCount = 0,
		specialCount = 0,
		eventCount = 0,
		dudCount = 0, -- 꽝 쪽지 (점수·보물 수·동점 기준에 안 들어감)
		lastCollectTime = nil,
		collectedTreasures = {},
		-- 내부용
		player = nil :: Player?,
		botModel = nil :: Model?,
		speedRatio = 1, -- 걷는 속도 비율. 봇만 실력에 따라 바꾼다
		left = false,
	}
end

function ScoreService.humanId(player: Player): string
	return "user:" .. player.UserId
end

function ScoreService.clear()
	participants = {}
	order = {}
	for _, player in Players:GetPlayers() do
		player:SetAttribute("InRound", nil)
	end
end

function ScoreService.addHuman(player: Player)
	local data = newData(ScoreService.humanId(player), false, player.UserId, player.DisplayName)
	data.player = player
	participants[data.participantId] = data
	table.insert(order, data.participantId)
	player:SetAttribute("InRound", true)
	return data
end

function ScoreService.addBot(index: number, name: string, model: Model)
	local data = newData("bot:" .. index, true, nil, "[BOT] " .. name)
	data.botModel = model
	participants[data.participantId] = data
	table.insert(order, data.participantId)
	return data
end

function ScoreService.get(participantId: string)
	return participants[participantId]
end

function ScoreService.getByPlayer(player: Player)
	local data = participants[ScoreService.humanId(player)]
	if data and not data.left then
		return data
	end
	return nil
end

function ScoreService.isParticipant(player: Player): boolean
	return ScoreService.getByPlayer(player) ~= nil
end

-- 참가 순서대로 (나간 사람 제외)
function ScoreService.list()
	local list = {}
	for _, id in order do
		local data = participants[id]
		if data and not data.left then
			table.insert(list, data)
		end
	end
	return list
end

function ScoreService.humanCount(): number
	local n = 0
	for _, data in ScoreService.list() do
		if not data.isBot then
			n += 1
		end
	end
	return n
end

-- 라운드 중 나간 사람은 결과에서 제외 (기획서 3.3절)
function ScoreService.markLeft(player: Player)
	local data = participants[ScoreService.humanId(player)]
	if data then
		data.left = true
	end
end

-- 점수 지급. TreasureService가 Claimed로 바꾼 직후(같은 스레드, yield 없음) 호출한다.
function ScoreService.recordCollect(data, treasure, now: number)
	if treasure.type == "Dud" then
		-- 꽝: 0점. 찾은 보물 수, 마지막 획득 시각, 누적 기록에도 넣지 않는다 (4.6절)
		data.dudCount += 1
		return
	end
	data.score += treasure.score
	data.collectedCount += 1
	local field = TYPE_FIELD[treasure.type]
	if field then
		data[field] += 1
	end
	data.lastCollectTime = now
	table.insert(data.collectedTreasures, treasure.id)
end

function ScoreService.ranked()
	return Ranking.rank(ScoreService.list())
end

-- 이 사람보다 순위가 높은 봇 수 (다음 판 라이벌 세기, 8.3절)
function ScoreService.botsAbove(participantId: string): number
	local ranked = ScoreService.ranked()
	local myRank = math.huge
	for _, r in ranked do
		if r.entry.participantId == participantId then
			myRank = r.rank
		end
	end
	local count = 0
	for _, r in ranked do
		if r.entry.isBot and r.rank < myRank then
			count += 1
		end
	end
	return count
end

-- 클라이언트로 보내는 순위표 (10명이라 전부 보낸다)
function ScoreService.standingsPayload()
	local payload = {}
	for _, r in ScoreService.ranked() do
		local e = r.entry
		table.insert(payload, {
			participantId = e.participantId,
			name = e.displayName,
			isBot = e.isBot,
			score = e.score,
			count = e.collectedCount,
			rank = r.rank,
		})
	end
	return payload
end

function ScoreService.broadcastStandings()
	Remotes.get("ScoreUpdated"):FireAllClients(ScoreService.standingsPayload())
end

-- 결과 화면용 (기획서 10.4절)
function ScoreService.resultPayload()
	local ranked = ScoreService.ranked()
	local winners = Ranking.winners(ranked, ScoreService.humanCount(), GameConfig.MIN_HUMANS_FOR_WIN)
	local winnerSet = {}
	for _, id in winners do
		winnerSet[id] = true
	end
	local rows = {}
	for _, r in ranked do
		local e = r.entry
		table.insert(rows, {
			participantId = e.participantId,
			name = e.displayName,
			isBot = e.isBot,
			rank = r.rank,
			score = e.score,
			count = e.collectedCount,
			normal = e.normalCount,
			golden = e.goldenCount,
			special = e.specialCount,
			event = e.eventCount,
			dud = e.dudCount,
			isWinner = winnerSet[e.participantId] == true,
		})
	end
	return {
		rows = rows,
		winnerCount = #winners,
		winsCounted = ScoreService.humanCount() >= GameConfig.MIN_HUMANS_FOR_WIN,
	},
		winnerSet
end

function ScoreService.init()
	Players.PlayerRemoving:Connect(ScoreService.markLeft)
end

return ScoreService
