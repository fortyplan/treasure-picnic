--!strict
-- Reach: 줍기·찾아보기 버튼을 띄울 대상 하나 고르기 (순수 로직, 기획서 6.2·6.3절)
--   * 거리와 높이 안에서 가장 가까운 것
--   * 이미 잡은 대상은 조금 더 멀어져도(EDGE) 유지한다. 경계에서 버튼이 깜빡이지 않게
--   * 옆에서 점프해 높이만 벗어난 동안은 LINGER초까지 버튼을 남긴다 (reachable = false).
--     그때 누른 것은 PickupController가 기억했다가 손이 닿으면 보낸다

local Reach = {}

Reach.EDGE = 1 -- 서버 여유(COLLECT_SERVER_TOLERANCE)보다 작아야 한다
Reach.LINGER = 0.5 -- 제자리 점프로 높이를 벗어나는 시간(약 0.4초)보다 조금 길게

export type Candidate = { id: string, position: Vector3 }
export type Target = { id: string, reachable: boolean, reachedAt: number }

function Reach.pick(
	candidates: { Candidate },
	here: Vector3,
	distance: number,
	maxHeight: number,
	previous: Target?,
	now: number
): Target?
	local best: string? = nil
	local bestFlat = math.huge
	local lingering = false
	for _, c in candidates do
		local p = c.position
		local flat = math.sqrt((p.X - here.X) ^ 2 + (p.Z - here.Z) ^ 2)
		local kept = previous ~= nil and previous.id == c.id
		if flat > (if kept then distance + Reach.EDGE else distance) then
			continue
		end
		if math.abs(p.Y - here.Y) <= maxHeight then
			if flat < bestFlat then
				best, bestFlat = c.id, flat
			end
		elseif kept then
			lingering = true
		end
	end
	if best then
		return { id = best, reachable = true, reachedAt = now }
	end
	if previous and lingering and now - previous.reachedAt <= Reach.LINGER then
		return { id = previous.id, reachable = false, reachedAt = previous.reachedAt }
	end
	return nil
end

-- 방 안(상자)에 있는지. 벽 너머 바깥이나 다른 층에서 집 안 가구를 뒤지지 못하게 (과자 나라)
function Reach.inRoom(here: Vector3, min: Vector3, max: Vector3): boolean
	return here.X >= min.X
		and here.X <= max.X
		and here.Y >= min.Y
		and here.Y <= max.Y
		and here.Z >= min.Z
		and here.Z <= max.Z
end

return Reach
