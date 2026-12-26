local SpawnPlan = T.load("src/server/Modules/SpawnPlan")
local MapLayout = T.load("src/server/Modules/MapLayout")
local TreasurePlacement = T.load("src/server/Modules/TreasurePlacement")
local GameConfig = T.load("src/shared/GameConfig")

local BeachLayout = T.load("src/server/Modules/BeachLayout")
local TerrainShape = T.load("src/server/Modules/TerrainShape")
local TerrainBuilder = T.load("src/server/Modules/TerrainBuilder")
local DreamLayout = T.load("src/server/Modules/DreamLayout")
local SweetsLayout = T.load("src/server/Modules/SweetsLayout")
local JungleLayout = T.load("src/server/Modules/JungleLayout")
local MAPS = { MapLayout, BeachLayout, DreamLayout, SweetsLayout, JungleLayout }

local function candidatesFor(layoutIndex, def)
	def = def or MapLayout
	local list = table.clone(SpawnPlan.fixedPoints(def))
	for _, p in SpawnPlan.layout(def, layoutIndex).points do
		table.insert(list, p)
	end
	return list
end

local function options(avoid, def)
	return {
		counts = { Normal = 24, Golden = 5, Special = 1, Dud = 3 },
		zoneCap = GameConfig.TREASURE_ZONE_CAP,
		minDistances = GameConfig.TREASURE_MIN_DISTANCES,
		avoidSpecialZone = avoid,
		hiddenCount = GameConfig.SEARCH.HIDDEN_COUNT,
		outdoorCap = def and def.OUTDOOR_NOTES,
	}
end

for _, def in MAPS do
	T.describe("SpawnPlan " .. def.ID, function()
		T.it("배치마다 후보 지점 약 150~200개, ID 중복 없음", function()
			for i = 1, def.LAYOUT_COUNT do
				local list = candidatesFor(i, def)
				T.ok(#list >= 140 and #list <= 210, ("배치 %d 후보 %d개"):format(i, #list))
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
		T.it("후보는 맵 안, 마른 땅 위, 완만한 곳, 출발선에서 떨어짐", function()
			local o = def.ORIGIN
			local edge = def.HALF_SIZE - 5
			for i = 1, def.LAYOUT_COUNT do
				for _, c in candidatesFor(i, def) do
					local p = c.position - o
					T.ok(math.abs(p.X) < edge and math.abs(p.Z) < edge, c.id .. " 맵 밖")
					-- 땅 높이 상한 + 손이 닿는 높이 (산이 중심인 맵은 상한이 높다)
					T.ok(p.Y < (def.MAX_NOTE_GROUND or 23.5) + 6.5, c.id .. " 높이 " .. p.Y)
					T.ok(not (p.Z > def.START_LINE_Z - 10 and math.abs(p.X) < 30), c.id .. " 출발선 근처")
					if c.liftFrom then
						-- 소품 위·속에 숨긴 쪽지: 손이 닿는 높이, 봇·사람이 설 자리는 마른 땅이고 줍기 거리 안
						local base = c.liftFrom - o
						-- 건물 안 가구는 층 바닥에서 잰다 (바닥이 정말 있는지는 tests/sim/sweets.luau가 본다)
						local floor = if c.indoor then base.Y else def.groundHeight(base.X, base.Z)
						local height = p.Y - floor
						T.ok(not c.indoor or math.abs(c.approach.Y - c.liftFrom.Y) < 0.01, c.id .. " 다른 층에 섬")
						T.ok(height > 0 and height < 6.5, ("%s 높이 %.2f"):format(c.id, height))
						local a = c.approach - o
						local flat = Vector3.new(a.X - p.X, 0, a.Z - p.Z).Magnitude
						local reach = if c.search then GameConfig.SEARCH.DISTANCE else GameConfig.COLLECT_DISTANCE
						T.ok(flat < reach - 0.5, ("%s 설 자리가 멂 %.2f"):format(c.id, flat))
						T.ok(
							math.abs(a.Y + 3 - p.Y) < GameConfig.COLLECT_MAX_HEIGHT_DIFF - 1,
							c.id .. " 손이 안 닿음"
						)
						T.ok(a.Y > def.WATER_LEVEL + 0.2, c.id .. " 설 자리가 물속")
						T.ok(TerrainShape.slope(def.groundHeight, a.X, a.Z) < 0.7, c.id .. " 설 자리 급경사")
					elseif not c.onPart then
						local ground = def.groundHeight(p.X, p.Z)
						T.ok(math.abs(p.Y - SpawnPlan.POINT_LIFT - ground) < 0.01, c.id .. " 땅에서 뜸")
						T.ok(ground > def.WATER_LEVEL + 0.2, ("%s 물속 (땅 %.2f)"):format(c.id, ground))
						T.ok(TerrainShape.slope(def.groundHeight, p.X, p.Z) < 0.7, c.id .. " 급경사")
					end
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
						local d = plan.props[a].position - plan.props[b].position
						if math.abs(d.Y) > 12 then
							continue -- 위아래 층
						end
						d *= Vector3.new(1, 0, 1)
						T.ok(d.Magnitude > 6, ("배치 %d 소품 %d·%d 겹침"):format(i, a, b))
					end
				end
			end
		end)
	end)
end

T.describe("SpawnPlan 맵 구조", function()
	T.it("해변 후보는 오두막 안·부두 데크 밑에 없다", function()
		local Z = BeachLayout.ZONES
		for i = 1, BeachLayout.LAYOUT_COUNT do
			for _, c in candidatesFor(i, BeachLayout) do
				local p = c.position - BeachLayout.ORIGIN
				for _, hut in BeachLayout.HUTS do
					local h = Z.Huts + hut
					local inside = math.abs(p.X - h.X) < 2.6 and math.abs(p.Z - h.Z) < 3.1
					T.ok(not inside, c.id .. " 오두막 안")
				end
				local underDeck = math.abs(p.X - BeachLayout.PIER_X) < BeachLayout.PIER_WIDTH / 2
					and p.Z < BeachLayout.PIER_SOUTH_Z
					and p.Z > BeachLayout.PIER_NORTH_Z
				if underDeck then
					T.ok(c.onPart and p.Y > BeachLayout.PIER_DECK_TOP, c.id .. " 부두 데크 밑")
				end
			end
		end
	end)
	T.it("길이 물을 지나는 곳에는 반드시 다리가 있다 (걸어서 어디든 갈 수 있음)", function()
		for _, def in MAPS do
			for _, path in def.PATHS do
				for k = 1, #path.points - 1 do
					local a, b = path.points[k], path.points[k + 1]
					local steps = math.ceil((b - a).Magnitude)
					for s = 0, steps do
						local q = a:Lerp(b, s / steps)
						local inside = math.abs(q.X) < def.HALF_SIZE and math.abs(q.Z) < def.HALF_SIZE
						if inside and def.isWater(q.X, q.Z) then
							local covered = false
							for _, bridge in def.BRIDGES do
								local yaw = bridge.yaw or 0
								local dx, dz = q.X - bridge.center.X, q.Z - bridge.center.Z
								-- 다리 좌표계로 돌려서 (길이 방향 = 로컬 Z)
								local along = dx * math.sin(yaw) + dz * math.cos(yaw)
								local across = dx * math.cos(yaw) - dz * math.sin(yaw)
								if math.abs(along) < bridge.length / 2 and math.abs(across) < bridge.width / 2 + 2 then
									covered = true
								end
							end
							T.ok(
								covered,
								("%s %s 길이 (%.0f, %.0f)에서 다리 없이 물을 지남"):format(
									def.ID,
									path.name,
									q.X,
									q.Z
								)
							)
						end
					end
				end
			end
		end
	end)
	T.it("다리 양 끝은 물 밖 땅", function()
		for _, def in MAPS do
			for _, bridge in def.BRIDGES do
				local yaw = bridge.yaw or 0
				for _, dir in { -1, 1 } do
					local x = bridge.center.X + math.sin(yaw) * dir * bridge.length / 2
					local z = bridge.center.Z + math.cos(yaw) * dir * bridge.length / 2
					T.ok(def.groundHeight(x, z) > -0.3, bridge.id .. " 끝이 물속")
				end
			end
		end
	end)
	T.it("출발선과 안전 지점 주변은 평평한 땅 (높이 0)", function()
		for _, def in MAPS do
			for x = -25, 25, 5 do
				for _, z in { def.START_LINE_Z, def.START_LINE_Z + 4, def.START_LINE_Z + 15 } do
					T.ok(math.abs(def.groundHeight(x, z)) < 0.01, ("%s 출발선 (%d, %d)"):format(def.ID, x, z))
				end
			end
		end
	end)
	T.it("맵이 충분히 넓고 언덕과 물이 있다", function()
		for _, def in MAPS do
			-- 과자 나라는 집 안(2층 집 6채)이 넓어서 바깥은 조금 작다
			local smallest = if def.HOUSES then 340 else 400
			T.ok(def.HALF_SIZE * 2 >= smallest, def.ID .. " 크기")
			local high, wet = -math.huge, 0
			for x = -def.HALF_SIZE, def.HALF_SIZE, 8 do
				for z = -def.HALF_SIZE, def.HALF_SIZE, 8 do
					high = math.max(high, def.groundHeight(x, z))
					if def.isWater(x, z) then
						wet += 1
					end
				end
			end
			T.ok(high >= 8, def.ID .. " 언덕 높이 " .. high)
			T.ok(wet > 50, def.ID .. " 물 칸 " .. wet)
		end
	end)
	T.it("지형 칸 채움 값: 0~4 높이를 0~1로 고르게", function()
		T.eq(TerrainBuilder.occupancyFor(0), 0)
		T.eq(TerrainBuilder.occupancyFor(2), 0.5)
		T.eq(TerrainBuilder.occupancyFor(4), 1)
		local prev = -1
		for s = 0, 4, 0.25 do
			local o = TerrainBuilder.occupancyFor(s)
			T.ok(o >= prev and o >= 0 and o <= 1, "단조 증가 " .. s)
			prev = o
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
			local result = TreasurePlacement.select(candidatesFor(layout, def), options(nil, def), rng)
			T.eq(#result, 33, "개수")
			local byType, perZone, ids = {}, {}, {}
			local hidden, outdoor = 0, 0
			for _, a in result do
				outdoor += if a.candidate.indoor then 0 else 1
				byType[a.treasureType] = (byType[a.treasureType] or 0) + 1
				perZone[a.candidate.zone] = (perZone[a.candidate.zone] or 0) + 1
				hidden += if a.candidate.search then 1 else 0
				T.ok(not ids[a.candidate.id], "같은 지점 두 번")
				ids[a.candidate.id] = true
			end
			T.eq(hidden, GameConfig.SEARCH.HIDDEN_COUNT, "뒤져야 나오는 쪽지 수")
			T.ok(outdoor <= (def.OUTDOOR_NOTES or 33), def.ID .. " 집 밖 쪽지 " .. outdoor)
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
	T.it("배치마다 뒤져 볼 소품이 쪽지보다 넉넉하다 (빈 곳도 있어야 함)", function()
		for _, def in MAPS do
			for i = 1, def.LAYOUT_COUNT do
				local n, kinds = 0, {}
				for _, c in candidatesFor(i, def) do
					if c.search then
						n += 1
						kinds[c.spot] = true
						T.ok(c.prop ~= nil and c.approach ~= nil, c.id .. " 소품·설 자리 없음")
					end
				end
				local kindCount = 0
				for _ in kinds do
					kindCount += 1
				end
				T.ok(n >= GameConfig.SEARCH.HIDDEN_COUNT + 10, ("%s 배치 %d: %d곳"):format(def.ID, i, n))
				T.ok(kindCount >= 3, def.ID .. " 종류 " .. kindCount)
			end
		end
	end)
	T.it("뒤지는 자리가 모자라면 있는 만큼만 숨긴다", function()
		local cands = {}
		for i = 1, 60 do
			table.insert(cands, {
				id = "x" .. i,
				zone = "Z" .. (i % 7),
				position = Vector3.new(i * 30, 0, 0),
				search = i <= 5,
			})
		end
		local result = TreasurePlacement.select(cands, options(nil), rng)
		local hidden = 0
		for _, a in result do
			hidden += if a.candidate.search then 1 else 0
		end
		T.eq(#result, 33)
		T.eq(hidden, 5)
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
			T.ok(not c.search, "반짝 쪽지는 뒤지는 자리에 두지 않는다")
			for _, p in players do
				T.ok((p - c.position).Magnitude >= 40, "참가자와 너무 가까움")
			end
		end
	end)
end)
