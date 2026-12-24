--!strict
-- TreasurePlacement: 라운드 보물 위치 선정 (순수 로직, 기획서 4.4절, 9.1절)
--
-- select: 후보 지점 중 33개를 골라 일반 24 / 황금 5 / 특별 1 / 꽝 3을 배정한다.
--   * 구역당 상한(zoneCap)으로 한 구역에 몰리지 않게
--   * 보물 사이 최소 거리. 못 채우면 거리를 단계적으로 줄여 다시 뽑음
--   * 특별 쪽지는 직전 라운드와 다른 구역 (가능하면)
-- selectEventPoints: 이번 라운드에 안 쓴 지점 중, 참가자들과 멀리 떨어진 곳을 우선

export type Candidate = {
	id: string,
	zone: string,
	position: Vector3,
	search: boolean?, -- 뒤져 봐야 나오는 자리 (4.10절)
	indoor: boolean?, -- 건물 안 (과자집)
}

export type Assignment = {
	candidate: Candidate,
	treasureType: string,
}

export type Rng = {
	next: () -> number, -- [0, 1)
}

local TreasurePlacement = {}

local function shuffled<T>(list: { T }, rng: Rng): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = math.min(i, 1 + math.floor(rng.next() * i))
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end
TreasurePlacement.shuffled = shuffled

-- hiddenCount가 있으면 뒤지는 자리에서 정확히 그만큼, 나머지는 보이는 자리에서 고른다
local function tryPick(
	candidates: { Candidate },
	total: number,
	zoneCap: number,
	minDistance: number,
	hiddenCount: number?,
	outdoorCap: number?
): { Candidate }?
	local picked: { Candidate } = {}
	local hiddenLeft = hiddenCount or total
	local openLeft = if hiddenCount then total - hiddenCount else total
	local outdoorLeft = outdoorCap or total
	local perZone: { [string]: number } = {}
	for _, c in candidates do
		local left = if c.search then hiddenLeft else openLeft
		if not c.indoor and outdoorLeft <= 0 then
			continue
		end
		if left > 0 and (perZone[c.zone] or 0) < zoneCap then
			local ok = true
			for _, p in picked do
				if (p.position - c.position).Magnitude < minDistance then
					ok = false
					break
				end
			end
			if ok then
				table.insert(picked, c)
				if c.search then
					hiddenLeft -= 1
				else
					openLeft -= 1
				end
				if not c.indoor then
					outdoorLeft -= 1
				end
				perZone[c.zone] = (perZone[c.zone] or 0) + 1
				if #picked == total then
					return picked
				end
			end
		end
	end
	return nil
end

export type SelectOptions = {
	counts: { [string]: number }, -- 예: { Normal = 24, Golden = 5, Special = 1, Dud = 3 }
	zoneCap: number,
	minDistances: { number }, -- 큰 값부터. 예: { 24, 18, 12, 8, 4, 0 }
	attemptsPerDistance: number?,
	avoidSpecialZone: string?,
	hiddenCount: number?, -- 뒤지는 자리에 숨길 수. 없으면 자리를 구분하지 않는다
	outdoorCap: number?, -- 건물 밖에 둘 최대 수 (집 안을 뒤지는 맵). 없으면 제한 없음
}

function TreasurePlacement.select(candidates: { Candidate }, options: SelectOptions, rng: Rng): { Assignment }
	local total = 0
	for _, n in options.counts do
		total += n
	end
	assert(#candidates >= total, ("후보 지점이 부족함: %d < %d"):format(#candidates, total))

	-- 뒤지는 자리·보이는 자리가 모자라면 있는 만큼만
	local hiddenCount = options.hiddenCount
	if hiddenCount then
		local searchable = 0
		for _, c in candidates do
			if c.search then
				searchable += 1
			end
		end
		hiddenCount = math.max(math.min(hiddenCount, searchable), total - (#candidates - searchable))
	end

	local picked: { Candidate }? = nil
	local attempts = options.attemptsPerDistance or 4
	for _, minDistance in options.minDistances do
		for _ = 1, attempts do
			picked =
				tryPick(shuffled(candidates, rng), total, options.zoneCap, minDistance, hiddenCount, options.outdoorCap)
			if picked then
				break
			end
		end
		if picked then
			break
		end
	end
	if not picked then
		-- 최후 수단: 구역 상한 해제
		picked = tryPick(shuffled(candidates, rng), total, math.huge, 0, hiddenCount)
	end
	assert(picked, "보물 위치를 고르지 못함")

	-- 종류 배정: 특별 → 황금 → 꽝 → 일반
	local pool = shuffled(picked, rng)
	local result: { Assignment } = {}
	local specialCount = options.counts.Special or 0
	for _ = 1, specialCount do
		local index = 1
		for i, c in pool do
			if c.zone ~= options.avoidSpecialZone then
				index = i
				break
			end
		end
		table.insert(result, { candidate = table.remove(pool, index) :: Candidate, treasureType = "Special" })
	end
	for _, typeName in { "Golden", "Dud", "Normal" } do
		for _ = 1, options.counts[typeName] or 0 do
			table.insert(result, { candidate = table.remove(pool, 1) :: Candidate, treasureType = typeName })
		end
	end
	return result
end

-- 마지막 30초 반짝 쪽지 위치
function TreasurePlacement.selectEventPoints(
	candidates: { Candidate },
	usedIds: { [string]: boolean },
	participantPositions: { Vector3 },
	count: number,
	minDistanceFromParticipants: number,
	minDistanceBetween: number,
	rng: Rng
): { Candidate }
	local scored = {}
	for _, c in shuffled(candidates, rng) do
		-- 뒤지는 자리는 뺀다: 이미 뒤져 본 자리에 새로 생기면 억울하다 (4.10절)
		if not usedIds[c.id] and not c.search then
			local nearest = math.huge
			for _, p in participantPositions do
				nearest = math.min(nearest, (p - c.position).Magnitude)
			end
			table.insert(scored, { candidate = c, nearest = nearest })
		end
	end
	-- 멀리 떨어진 곳 우선: 기준 거리 이상인 곳은 무작위 순서 유지, 나머지는 먼 순서
	local far, near = {}, {}
	for _, s in scored do
		if s.nearest >= minDistanceFromParticipants then
			table.insert(far, s)
		else
			table.insert(near, s)
		end
	end
	table.sort(near, function(a, b)
		return a.nearest > b.nearest
	end)
	local ordered = far
	for _, s in near do
		table.insert(ordered, s)
	end

	local chosen: { Candidate } = {}
	for _, spacing in { minDistanceBetween, 0 } do
		for _, s in ordered do
			if #chosen >= count then
				break
			end
			local ok = not table.find(chosen, s.candidate)
			if ok then
				for _, c in chosen do
					if (c.position - s.candidate.position).Magnitude < spacing then
						ok = false
						break
					end
				end
			end
			if ok then
				table.insert(chosen, s.candidate)
			end
		end
	end
	return chosen
end

return TreasurePlacement
