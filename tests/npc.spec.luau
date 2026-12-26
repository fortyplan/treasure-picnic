-- 힌트 NPC (기획서 v1.6, 4.7절)
local SpawnPlan = T.load("src/server/Modules/SpawnPlan")
local NpcHints = T.load("src/server/Modules/NpcHints")
local GameConfig = T.load("src/shared/GameConfig")
local Strings = T.load("src/shared/Strings")
local maps = {
	T.load("src/server/Modules/MapLayout"),
	T.load("src/server/Modules/BeachLayout"),
	T.load("src/server/Modules/DreamLayout"),
	T.load("src/server/Modules/SweetsLayout"),
	T.load("src/server/Modules/JungleLayout"),
}

local function seq(values)
	local i = 0
	return {
		next = function()
			i += 1
			return values[(i - 1) % #values + 1]
		end,
	}
end

local function flat(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

T.describe("NPC 배치", function()
	T.it("맵마다 힌트 NPC 수보다 NPC가 많다", function()
		for _, def in maps do
			T.ok(#SpawnPlan.npcs(def) > GameConfig.NPC.HINT_GIVERS, def.ID)
		end
	end)
	T.it("NPC ID가 겹치지 않는다", function()
		local seen = {}
		for _, def in maps do
			for _, npc in SpawnPlan.npcs(def) do
				T.ok(not seen[npc.id], "중복 " .. npc.id)
				seen[npc.id] = true
			end
		end
	end)
	T.it("NPC가 보물 후보 지점·출발선과 떨어져 있다", function()
		local fixedClearance = 3.5
		for _, def in maps do
			local fixed = SpawnPlan.fixedPoints(def)
			for _, npc in SpawnPlan.npcs(def) do
				local localPos = npc.position - def.ORIGIN
				T.ok(
					math.abs(localPos.X) < def.HALF_SIZE - 10 and math.abs(localPos.Z) < def.HALF_SIZE - 10,
					npc.id .. " 맵 안"
				)
				T.ok(
					not (localPos.Z > def.START_LINE_Z - 20 and math.abs(localPos.X) < 38),
					npc.id .. " 출발선 근처"
				)
				T.ok(not def.isWater(localPos.X, localPos.Z), npc.id .. " 물속")
				T.ok(def.pathDistance(localPos.X, localPos.Z) > 1, npc.id .. " 길 한가운데")
				for _, p in fixed do
					local d = flat(npc.position, p.position)
					T.ok(d >= fixedClearance, ("%s ↔ %s %.1f"):format(npc.id, p.id, d))
				end
				for i = 1, def.LAYOUT_COUNT do
					local layout = SpawnPlan.layout(def, i)
					for _, p in layout.points do
						local d = flat(npc.position, p.position)
						T.ok(d >= SpawnPlan.NPC_POINT_CLEARANCE, ("%s ↔ %s %.1f"):format(npc.id, p.id, d))
					end
					for _, prop in layout.props do
						local d = flat(npc.position, prop.position)
						T.ok(d >= SpawnPlan.NPC_PROP_CLEARANCE - 0.01, ("%s ↔ 소품 %.1f"):format(npc.id, d))
					end
				end
			end
		end
	end)
	T.it("모든 후보 지점의 구역·장소 이름이 번역 표에 있다", function()
		for _, def in maps do
			local points = SpawnPlan.fixedPoints(def)
			for i = 1, def.LAYOUT_COUNT do
				for _, p in SpawnPlan.layout(def, i).points do
					table.insert(points, p)
				end
			end
			for _, p in points do
				local words = NpcHints.describe(p)
				T.ok(Strings[words.zoneKey], words.zoneKey)
				if words.spotKey then
					T.ok(Strings[words.spotKey], words.spotKey)
				end
			end
		end
	end)
	T.it("역할 이름과 대사가 번역 표에 있다", function()
		for _, def in maps do
			for _, npc in SpawnPlan.npcs(def) do
				T.ok(Strings["Npc.Role." .. npc.role], "Npc.Role." .. npc.role)
			end
		end
		for _, key in GameConfig.NPC.HINT_LINES do
			T.ok(Strings[key] and string.find(Strings[key].ko, "{place}", 1, true), key)
		end
		for _, key in GameConfig.NPC.CHAT_LINES do
			T.ok(Strings[key], key)
		end
		for role, lines in GameConfig.NPC.ROLE_LINES do
			for _, key in lines do
				T.ok(Strings[key], role .. " " .. key)
			end
		end
		for _, key in GameConfig.NPC.SANTA_LINES do
			T.ok(Strings[key], key)
		end
		T.ok(Strings["Npc.Role.Santa"], "Npc.Role.Santa")
	end)
end)

T.describe("NpcHints", function()
	local treasures = {
		{ id = "A", type = "Normal", zone = "Pond", spot = "Bush", status = "Available" },
		{ id = "B", type = "Dud", zone = "Hill", status = "Available" },
		{ id = "C", type = "Golden", zone = "Camp", spot = nil, status = "Removed" },
		{ id = "D", type = "Event", zone = "Flowers", status = "Available" },
	}
	T.it("힌트 NPC는 정한 수만큼", function()
		local chosen = NpcHints.chooseGivers({ "a", "b", "c", "d", "e" }, 3, seq({ 0.1, 0.7, 0.4, 0.9 }))
		local n = 0
		for _ in chosen do
			n += 1
		end
		T.eq(n, 3)
		local few = NpcHints.chooseGivers({ "a", "b" }, 3, seq({ 0.5 }))
		T.ok(few.a and few.b, "NPC가 적으면 전부")
	end)
	T.it("꽝 쪽지와 반짝 쪽지는 힌트로 알려 주지 않는다", function()
		for i = 0, 99 do
			local t = NpcHints.pickTarget(treasures, nil, seq({ i / 100 }))
			T.ok(t.type ~= "Dud" and t.type ~= "Event", t.id)
		end
	end)
	T.it("이미 주운 쪽지도 고를 수 있다 (헛걸음)", function()
		local seen = {}
		for i = 0, 9 do
			seen[NpcHints.pickTarget(treasures, nil, seq({ i / 10 })).id] = true
		end
		T.ok(seen.A and seen.C, "A와 C 모두 나옴")
	end)
	T.it("같은 사람에게 알려 준 쪽지는 피한다", function()
		for i = 0, 9 do
			T.eq(NpcHints.pickTarget(treasures, { A = true }, seq({ i / 10 })).id, "C")
		end
		-- 다 알려 줬으면 다시 고른다
		T.ok(NpcHints.pickTarget(treasures, { A = true, C = true }, seq({ 0.3 })) ~= nil, "다 알려 줬을 때")
	end)
	T.it("고를 쪽지가 없으면 nil", function()
		T.eq(NpcHints.pickTarget({ treasures[2], treasures[4] }, nil, seq({ 0.5 })), nil)
	end)
	T.it("말에는 좌표 없이 번역 키만", function()
		local words = NpcHints.describe(treasures[1])
		T.eq(words.zoneKey, "Hint.Zone.Pond")
		T.eq(words.spotKey, "Hint.Spot.Bush")
		T.eq(NpcHints.describe(treasures[3]).spotKey, nil)
		for _, v in words do
			T.ok(type(v) == "string", "문자열만")
		end
	end)
end)
