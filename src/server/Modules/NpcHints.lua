--!strict
-- NpcHints: 힌트 NPC 규칙 (순수 로직, 기획서 v1.6 4.7절)
--
--   * chooseGivers: 라운드마다 이번 맵 NPC 중 몇 명을 힌트 NPC로 고른다
--   * pickTarget:  라운드 시작 때 숨긴 쪽지 중 하나를 무작위로 고른다
--                  이미 주운 쪽지도 고를 수 있다 (헛걸음 가능). 꽝 쪽지와 반짝 쪽지는 고르지 않는다.
--                  같은 사람에게 이미 알려 준 쪽지는 되도록 피한다.
--   * describe:    쪽지 위치를 말로만 바꾼다 (구역 키 + 장소 키). 좌표는 절대 보내지 않는다.

local NpcHints = {}

-- 힌트 대상에서 빼는 종류
NpcHints.EXCLUDED_TYPES = {
	Dud = true, -- 꽝 쪽지로 안내하면 NPC를 믿을 이유가 없어진다
	Event = true, -- 반짝 쪽지는 라운드 시작 때 숨긴 쪽지가 아니다
}

type Rng = { next: () -> number }

local function shuffled<T>(list: { T }, rng: Rng): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = math.min(i, 1 + math.floor(rng.next() * i))
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- ids 중 count명을 고른다 (순서 무작위)
function NpcHints.chooseGivers(ids: { string }, count: number, rng: Rng): { [string]: boolean }
	local chosen = {}
	for i, id in shuffled(ids, rng) do
		if i > count then
			break
		end
		chosen[id] = true
	end
	return chosen
end

-- treasures: { id, type, zone, spot?, status } 목록. alreadyHinted: 이 사람에게 알려 준 보물 ID
function NpcHints.pickTarget(treasures, alreadyHinted: { [string]: boolean }?, rng: Rng)
	local fresh, all = {}, {}
	for _, t in treasures do
		if not NpcHints.EXCLUDED_TYPES[t.type] then
			table.insert(all, t)
			if not (alreadyHinted and alreadyHinted[t.id]) then
				table.insert(fresh, t)
			end
		end
	end
	local pool = if #fresh > 0 then fresh else all
	if #pool == 0 then
		return nil
	end
	return pool[math.min(#pool, 1 + math.floor(rng.next() * #pool))]
end

-- 클라이언트에 보낼 말 정보 (번역 키만)
function NpcHints.describe(t): { zoneKey: string, spotKey: string? }
	return {
		zoneKey = "Hint.Zone." .. tostring(t.zone),
		spotKey = if t.spot then "Hint.Spot." .. tostring(t.spot) else nil,
	}
end

return NpcHints
