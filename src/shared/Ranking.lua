--!strict
-- Ranking: 순위 계산과 우승 인정 (순수 로직, 기획서 10.2, 10.3절)
--
-- 순위 기준
--   1. 총점 (높을수록)  2. 특별 쪽지 수  3. 총 보물 수  4. 마지막 획득 시각 (이를수록)
-- 모든 기준이 같으면 공동 순위 (1, 1, 3 방식). 0점끼리는 공동 순위.
-- 우승: 사람이 minHumans명 이상 참가 중이고 1위 점수가 1점 이상일 때, 1위인 "사람"만 우승.

export type Entry = {
	participantId: string,
	isBot: boolean,
	score: number,
	specialCount: number,
	collectedCount: number,
	lastCollectTime: number?,
	[string]: any,
}

local Ranking = {}

local function compare(a: Entry, b: Entry): number
	-- 음수면 a가 앞, 양수면 b가 앞, 0이면 동률
	if a.score ~= b.score then
		return if a.score > b.score then -1 else 1
	end
	if a.score == 0 then
		return 0 -- 0점끼리는 공동 순위
	end
	if a.specialCount ~= b.specialCount then
		return if a.specialCount > b.specialCount then -1 else 1
	end
	if a.collectedCount ~= b.collectedCount then
		return if a.collectedCount > b.collectedCount then -1 else 1
	end
	local ta = a.lastCollectTime or math.huge
	local tb = b.lastCollectTime or math.huge
	if ta ~= tb then
		return if ta < tb then -1 else 1
	end
	return 0
end
Ranking.compare = compare

export type Ranked = { entry: Entry, rank: number }

-- 정렬된 목록과 순위를 돌려준다. 같은 동률 묶음 안에서는 참가자 ID 순으로 고정.
function Ranking.rank(entries: { Entry }): { Ranked }
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		local c = compare(a, b)
		if c ~= 0 then
			return c < 0
		end
		return a.participantId < b.participantId
	end)
	local result: { Ranked } = {}
	for i, entry in sorted do
		local rank = i
		if i > 1 and compare(sorted[i - 1], entry) == 0 then
			rank = result[i - 1].rank
		end
		table.insert(result, { entry = entry, rank = rank })
	end
	return result
end

-- 우승자 participantId 목록 (사람만)
function Ranking.winners(ranked: { Ranked }, humanCount: number, minHumans: number): { string }
	local winners = {}
	if humanCount < minHumans then
		return winners
	end
	for _, r in ranked do
		if r.rank == 1 and r.entry.score >= 1 and not r.entry.isBot then
			table.insert(winners, r.entry.participantId)
		end
	end
	return winners
end

return Ranking
