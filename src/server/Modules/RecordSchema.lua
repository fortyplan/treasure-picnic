--!strict
-- RecordSchema: 플레이어 누적 기록의 형태와 계산 (순수 로직, 기획서 12절)
-- DataService가 DataStore에 저장할 때 이 모듈로 기본값 채우기, 라운드 결과 더하기를 한다.

export type Record = {
	schemaVersion: number,
	roundsPlayed: number,
	wins: number,
	totalCollected: number,
	normalFound: number,
	goldenFound: number,
	specialFound: number,
	eventFound: number,
	bestScore: number,
	cosmetics: { string }, -- MVP에서는 빈 목록
	rivalLevel: number, -- 라이벌 봇 세기 0~1 (8.3절). 화면에는 보이지 않는다
}

-- 한 라운드(또는 여러 라운드를 합친) 변화량
export type Delta = {
	roundsPlayed: number,
	wins: number,
	totalCollected: number,
	normalFound: number,
	goldenFound: number,
	specialFound: number,
	eventFound: number,
	bestScore: number, -- 합치지 않고 최댓값
	rivalLevel: number?, -- 합치지 않고 가장 최근 값. nil이면 그대로
}

local RecordSchema = {}

RecordSchema.VERSION = 1

local COUNTERS =
	{ "roundsPlayed", "wins", "totalCollected", "normalFound", "goldenFound", "specialFound", "eventFound" }
RecordSchema.COUNTERS = COUNTERS

function RecordSchema.default(): Record
	return {
		schemaVersion = RecordSchema.VERSION,
		roundsPlayed = 0,
		wins = 0,
		totalCollected = 0,
		normalFound = 0,
		goldenFound = 0,
		specialFound = 0,
		eventFound = 0,
		bestScore = 0,
		cosmetics = {},
		rivalLevel = 0,
	}
end

-- 저장된 값(없거나 옛 버전일 수 있음)을 현재 형태로 맞춘다
function RecordSchema.migrate(data: any): Record
	local record = RecordSchema.default()
	if type(data) ~= "table" then
		return record
	end
	for _, key in COUNTERS do
		if type(data[key]) == "number" then
			(record :: any)[key] = math.max(0, math.floor(data[key]))
		end
	end
	if type(data.bestScore) == "number" then
		record.bestScore = math.max(0, data.bestScore)
	end
	if type(data.cosmetics) == "table" then
		record.cosmetics = table.clone(data.cosmetics)
	end
	if type(data.rivalLevel) == "number" and data.rivalLevel == data.rivalLevel then
		record.rivalLevel = math.clamp(data.rivalLevel, 0, 1)
	end
	record.schemaVersion = RecordSchema.VERSION
	return record
end

function RecordSchema.emptyDelta(): Delta
	return {
		roundsPlayed = 0,
		wins = 0,
		totalCollected = 0,
		normalFound = 0,
		goldenFound = 0,
		specialFound = 0,
		eventFound = 0,
		bestScore = 0,
	}
end

-- 라운드 하나의 결과로 변화량을 만든다
function RecordSchema.deltaFromRound(participant: any, isWinner: boolean): Delta
	local delta = RecordSchema.emptyDelta()
	delta.roundsPlayed = 1
	delta.wins = if isWinner then 1 else 0
	delta.totalCollected = participant.collectedCount
	delta.normalFound = participant.normalCount
	delta.goldenFound = participant.goldenCount
	delta.specialFound = participant.specialCount
	delta.eventFound = participant.eventCount
	delta.bestScore = participant.score
	return delta
end

function RecordSchema.mergeDelta(a: Delta, b: Delta): Delta
	local merged = RecordSchema.emptyDelta()
	for _, key in COUNTERS do
		(merged :: any)[key] = (a :: any)[key] + (b :: any)[key]
	end
	merged.bestScore = math.max(a.bestScore, b.bestScore)
	merged.rivalLevel = if b.rivalLevel ~= nil then b.rivalLevel else a.rivalLevel
	return merged
end

function RecordSchema.apply(record: Record, delta: Delta): Record
	local result = RecordSchema.migrate(record)
	for _, key in COUNTERS do
		(result :: any)[key] += (delta :: any)[key]
	end
	result.bestScore = math.max(result.bestScore, delta.bestScore)
	if delta.rivalLevel ~= nil then
		result.rivalLevel = math.clamp(delta.rivalLevel, 0, 1)
	end
	return result
end

function RecordSchema.isEmpty(delta: Delta): boolean
	for _, key in COUNTERS do
		if (delta :: any)[key] ~= 0 then
			return false
		end
	end
	return delta.bestScore == 0
end

return RecordSchema
