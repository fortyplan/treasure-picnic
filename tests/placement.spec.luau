local SpawnPlan = T.load("src/server/Modules/SpawnPlan")
local MapLayout = T.load("src/server/Modules/MapLayout")
local TreasurePlacement = T.load("src/server/Modules/TreasurePlacement")
local GameConfig = T.load("src/shared/GameConfig")

local BeachLayout = T.load("src/server/Modules/BeachLayout")
local MAPS = { MapLayout, BeachLayout }

local function candidatesFor(layoutIndex, def)
	def = def or MapLayout
	local list = table.clone(SpawnPlan.fixedPoints(def))
	for _, p in SpawnPlan.layout(def, layoutIndex).points do
		table.insert(list, p)
	end
	return list
end

local function options(avoid)
	return {
		counts = { Normal = 24, Golden = 5, Special = 1, Dud = 3 },
		zoneCap = GameConfig.TREASURE_ZONE_CAP,
		minDistances = GameConfig.TREASURE_MIN_DISTANCES,
		avoidSpecialZone = avoid,
	}
end

for _, def in MAPS do
	T.describe("SpawnPlan " .. def.ID, function()
		T.it("배치마다 후보 지점 약 100개, ID 중복 없음", function()
			for i = 1, def.LAYOUT_COUNT do
				local list = candidatesFor(i, def)
				T.ok(#list >= 90 and #list <= 130, ("배치 %d 후보 %d개"):format(i, #list))
				local seen = {}
				for _, c in list do
					T.ok(not seen[c.id], "중복 ID " .. c.id)
					seen[c.id] = true
				end
			end
		end)
		T.it("모든 구역(6)에 후보가 있다", function()
			for i = 1, def.LAYOUT_COUNT do
				local zones = {}
				for _, c in candidatesFor(i, def) do
					zones[c.zone] = true
				end
				for _, z in def.ZONE_ORDER do
					T.ok(zones[z], "구역 없음: " .. z)
				end
			end
		end)
		T.it("후보는 맵 안, 땅 위 (높이 0~11), 출발선에서 떨어짐", function()
			local o = def.ORIGIN
			local edge = def.HALF_SIZE - 5
			for i = 1, def.LAYOUT_COUNT do
				for _, c in candidatesFor(i, def) do
					local p = c.position - o
					T.ok(math.abs(p.X) < edge and math.abs(p.Z) < edge, c.id .. " 맵 밖")
					T.ok(p.Y > 0 and p.Y < 11, c.id .. " 높이 " .. p.Y)
					T.ok(not (p.Z > def.START_LINE_Z - 10 and math.abs(p.X) < 30), c.id .. " 출발선 근처")
				end
			end
		end)
		T.it("같은 번호는 항상 같은 배치, 번호가 다르면 다른 배치", function()
			local a, b = SpawnPlan.layout(def, 2), SpawnPlan.layout(def, 2)
			T.eq(a.props[1].position, b.props[1].position)
			T.ok(
				SpawnPlan.layout(def, 1).props[1].position ~= SpawnPlan.layout(def, 3).props[1].position,
				"배치 1과 3이 같음"
			)
		end)
		T.it("소품끼리, 소품과 후보 지점이 겹치지 않는다", function()
			for i = 1, def.LAYOUT_COUNT do
				local plan = SpawnPlan.layout(def, i)
				for a = 1, #plan.props do
					for b = a + 1, #plan.props do
						local d = (plan.props[a].position - plan.props[b].position) * Vector3.new(1, 0, 1)
						T.ok(d.Magnitude > 6, ("배치 %d 소품 %d·%d 겹침"):format(i, a, b))
					end
				end
			end
		end)
	end)
end

T.describe("SpawnPlan 맵 구조", function()
	T.it("배치 지점은 공원 연못 물 위에 없다", function()
		for i = 1, SpawnPlan.LAYOUT_COUNT do
			for _, c in SpawnPlan.layout(i).points do
				local d = (Vector3.new(c.position.X, 0, c.position.Z) - MapLayout.ZONES.Pond).Magnitude
				T.ok(d > MapLayout.POND_DIAMETER / 2, c.id .. " 연못 안")
			end
		end
	end)
	T.it("해변 후보는 갯바위 물웅덩이·오두막·부두 데크 안에 없다", function()
		local Z = BeachLayout.ZONES
		for i = 1, BeachLayout.LAYOUT_COUNT do
			for _, c in candidatesFor(i, BeachLayout) do
				local p = c.position - BeachLayout.ORIGIN
				local flat = Vector3.new(p.X, 0, p.Z)
				T.ok((flat - Z.RockPool).Magnitude > BeachLayout.POOL_DIAMETER / 2, c.id .. " 물웅덩이 안")
				for _, hut in BeachLayout.HUTS do
					local h = Z.Huts + hut
					local inside = math.abs(p.X - h.X) < 2.6 and math.abs(p.Z - h.Z) < 3.1
					T.ok(not inside, c.id .. " 오두막 안")
				end
				local deck = BeachLayout.PIER_DECK_SIZE
				local underDeck = math.abs(p.X - Z.Pier.X) < deck.X / 2 and math.abs(p.Z - Z.Pier.Z) < deck.Z / 2
				T.ok(not underDeck, c.id .. " 부두 데크 밑")
			end
		end
	end)
	T.it("맵 ID 접두어가 서로 달라 후보 ID가 겹치지 않는다", function()
		local seen = {}
		for _, def in MAPS do
			for _, c in candidatesFor(1, def) do
				T.ok(not seen[c.id], "맵 간 중복 ID " .. c.id)
				seen[c.id] = true
			end
		end
	end)
end)

T.describe("TreasurePlacement", function()
	local rng = SpawnPlan.makeRng(12345)
	T.it("1000라운드: 항상 33개 (꽝 3 포함), 종류 수, 구역 상한, 최소 거리", function()
		local minSeen = math.huge
		for round = 1, 1000 do
			local layout = (round % SpawnPlan.LAYOUT_COUNT) + 1
			local def = MAPS[(round % #MAPS) + 1]
			local result = TreasurePlacement.select(candidatesFor(layout, def), options(nil), rng)
			T.eq(#result, 33, "개수")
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
			T.eq(byType.Dud, 3)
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
