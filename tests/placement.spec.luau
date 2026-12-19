local SpawnPlan = T.load("src/server/Modules/SpawnPlan")
local MapLayout = T.load("src/server/Modules/MapLayout")
local TreasurePlacement = T.load("src/server/Modules/TreasurePlacement")
local GameConfig = T.load("src/shared/GameConfig")

local function candidatesFor(layoutIndex)
	local list = table.clone(SpawnPlan.fixedPoints())
	for _, p in SpawnPlan.layout(layoutIndex).points do
		table.insert(list, p)
	end
	return list
end

local function options(avoid)
	return {
		counts = { Normal = 24, Golden = 5, Special = 1 },
		zoneCap = GameConfig.TREASURE_ZONE_CAP,
		minDistances = GameConfig.TREASURE_MIN_DISTANCES,
		avoidSpecialZone = avoid,
	}
end

T.describe("SpawnPlan", function()
	T.it("배치마다 후보 지점 약 100개, ID 중복 없음", function()
		for i = 1, SpawnPlan.LAYOUT_COUNT do
			local list = candidatesFor(i)
			T.ok(#list >= 90 and #list <= 130, ("배치 %d 후보 %d개"):format(i, #list))
			local seen = {}
			for _, c in list do
				T.ok(not seen[c.id], "중복 ID " .. c.id)
				seen[c.id] = true
			end
		end
	end)
	T.it("모든 구역(6)에 후보가 있다", function()
		local zones = {}
		for _, c in candidatesFor(1) do
			zones[c.zone] = true
		end
		for _, z in MapLayout.ZONE_ORDER do
			T.ok(zones[z], "구역 없음: " .. z)
		end
	end)
	T.it("후보는 공원 안, 땅 위 (높이 0~11)", function()
		for i = 1, SpawnPlan.LAYOUT_COUNT do
			for _, c in candidatesFor(i) do
				local p = c.position
				T.ok(math.abs(p.X) < 145 and math.abs(p.Z) < 145, c.id .. " 공원 밖")
				T.ok(p.Y > 0 and p.Y < 11, c.id .. " 높이 " .. p.Y)
				T.ok(not (p.Z > 110 and math.abs(p.X) < 30), c.id .. " 출발선 근처")
			end
		end
	end)
	T.it("배치 지점은 고정 구조 안쪽(연못 물 위)에 없다", function()
		for i = 1, SpawnPlan.LAYOUT_COUNT do
			for _, c in SpawnPlan.layout(i).points do
				local d = (Vector3.new(c.position.X, 0, c.position.Z) - MapLayout.ZONES.Pond).Magnitude
				T.ok(d > MapLayout.POND_DIAMETER / 2, c.id .. " 연못 안")
			end
		end
	end)
	T.it("같은 번호는 항상 같은 배치, 번호가 다르면 다른 배치", function()
		local a, b = SpawnPlan.layout(2), SpawnPlan.layout(2)
		T.eq(a.props[1].position, b.props[1].position)
		T.ok(SpawnPlan.layout(1).props[1].position ~= SpawnPlan.layout(3).props[1].position, "배치 1과 3이 같음")
	end)
end)

T.describe("TreasurePlacement", function()
	local rng = SpawnPlan.makeRng(12345)
	T.it("1000라운드: 항상 30개, 종류 수, 구역 상한, 최소 거리", function()
		local minSeen = math.huge
		for round = 1, 1000 do
			local layout = (round % SpawnPlan.LAYOUT_COUNT) + 1
			local result = TreasurePlacement.select(candidatesFor(layout), options(nil), rng)
			T.eq(#result, 30, "개수")
			local byType, perZone, ids = {}, {}, {}
			for _, a in result do
				byType[a.treasureType] = (byType[a.treasureType] or 0) + 1
				perZone[a.candidate.zone] = (perZone[a.candidate.zone] or 0) + 1
				T.ok(not ids[a.candidate.id], "같은 지점 두 번")
				ids[a.candidate.id] = true
			end
			T.eq(byType.Normal, 24)
			T.eq(byType.Golden, 5)
			T.eq(byType.Special, 1)
			for zone, n in perZone do
				T.ok(n <= GameConfig.TREASURE_ZONE_CAP, zone .. " 상한 초과 " .. n)
			end
			for i = 1, #result do
				for j = i + 1, #result do
					minSeen = math.min(minSeen, (result[i].candidate.position - result[j].candidate.position).Magnitude)
				end
			end
		end
		print(("    (1000라운드 중 보물 사이 최소 거리: %.1f 스터드)"):format(minSeen))
		T.ok(minSeen >= 8, "보물이 너무 붙음: " .. minSeen)
	end)
	T.it("특별 쪽지는 직전 라운드와 다른 구역", function()
		local prev = nil
		for _ = 1, 300 do
			local result = TreasurePlacement.select(candidatesFor(1), options(prev), rng)
			local zone
			for _, a in result do
				if a.treasureType == "Special" then
					zone = a.candidate.zone
				end
			end
			T.ok(zone ~= prev, "특별 쪽지 같은 구역 연속: " .. tostring(zone))
			prev = zone
		end
	end)
	T.it("반짝 쪽지: 안 쓴 지점, 참가자와 멀리, 3개", function()
		local cands = candidatesFor(1)
		local result = TreasurePlacement.select(cands, options(nil), rng)
		local used = {}
		for _, a in result do
			used[a.candidate.id] = true
		end
		local players = { Vector3.new(0, 3, 0), Vector3.new(-75, 3, -65) }
		local ev = TreasurePlacement.selectEventPoints(cands, used, players, 3, 40, 20, rng)
		T.eq(#ev, 3)
		for _, c in ev do
			T.ok(not used[c.id], "이미 쓴 지점")
			for _, p in players do
				T.ok((p - c.position).Magnitude >= 40, "참가자와 너무 가까움")
			end
		end
	end)
end)
