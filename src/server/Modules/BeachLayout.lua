--!strict
-- BeachLayout: 두 번째 맵 "햇살 해변"의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- 좌표는 맵 중심(ORIGIN) 기준 로컬 좌표. 모래 바닥 윗면이 y = 0. 북쪽(-Z) 너머가 바다.
-- MapLayout(소풍 공원)과 같은 형태를 갖춰서 SpawnPlan·LayoutBuilder·BotService가 그대로 쓴다.

local BeachLayout = {}

BeachLayout.ID = "SunnyBeach"
BeachLayout.NAME_KEY = "Map.SunnyBeach"
BeachLayout.ID_PREFIX = "SB"
BeachLayout.ORIGIN = Vector3.new(1000, 0, 0) -- 공원·대기실과 멀리 떨어진 곳
BeachLayout.SEED = 577
BeachLayout.LAYOUT_COUNT = 4

BeachLayout.HALF_SIZE = 150 -- 300 x 300
BeachLayout.START_LINE_Z = 120

-- 구역 6개
BeachLayout.ZONES = {
	Pier = Vector3.new(-80, 0, -110), -- 나무 부두
	Lifeguard = Vector3.new(80, 0, -100), -- 안전요원 망루
	Dunes = Vector3.new(0, 0, -95), -- 모래 언덕
	Sandcastles = Vector3.new(-80, 0, 55), -- 모래성 마당
	Huts = Vector3.new(85, 0, 55), -- 알록달록 탈의실 오두막
	RockPool = Vector3.new(-125, 0, -15), -- 갯바위 웅덩이
}
BeachLayout.ZONE_ORDER = { "Pier", "Lifeguard", "Dunes", "Sandcastles", "Huts", "RockPool" }

-- 부두: 바다 쪽으로 뻗은 데크 (구역 중심 기준)
BeachLayout.PIER_DECK_SIZE = Vector3.new(16, 1, 40)
BeachLayout.PIER_DECK_TOP = 2.5
BeachLayout.PIER_LEG_OFFSETS = {
	Vector3.new(-7, 0, -18),
	Vector3.new(7, 0, -18),
	Vector3.new(-7, 0, -6),
	Vector3.new(7, 0, -6),
	Vector3.new(-7, 0, 6),
	Vector3.new(7, 0, 6),
	Vector3.new(-7, 0, 18),
	Vector3.new(7, 0, 18),
}

-- 망루
BeachLayout.TOWER_HALF = 4 -- 기둥 사이 절반 거리
BeachLayout.TOWER_HEIGHT = 9

-- 모래 언덕 2개 (큰 공을 묻어서 만든다)
BeachLayout.DUNES = {
	{ center = Vector3.new(-14, 0, -95), radius = 24, centerY = -16 },
	{ center = Vector3.new(16, 0, -100), radius = 20, centerY = -14 },
}

-- 모래성 5개 (구역 중심 기준)
BeachLayout.CASTLES = {
	Vector3.new(-12, 0, -8),
	Vector3.new(6, 0, -12),
	Vector3.new(-4, 0, 10),
	Vector3.new(14, 0, 6),
	Vector3.new(-18, 0, 12),
}

-- 오두막 4채 (구역 중심 기준, x 방향으로 한 줄)
BeachLayout.HUTS = { Vector3.new(-18, 0, 0), Vector3.new(-6, 0, 0), Vector3.new(6, 0, 0), Vector3.new(18, 0, 0) }
BeachLayout.HUT_SIZE = Vector3.new(8, 9, 8)

-- 갯바위 웅덩이
BeachLayout.POOL_DIAMETER = 16
BeachLayout.POOL_ROCK_RADIUS = 10

-- 횃불 8개 (밤에 켜짐, 공원 가로등과 같은 자리)
function BeachLayout.lampSpots(): { Vector3 }
	local spots = {}
	for _, d in { -90, -45, 45, 90 } do
		table.insert(spots, Vector3.new(7, 0, d))
		table.insert(spots, Vector3.new(d, 0, 7))
	end
	return spots
end

function BeachLayout.groundHeight(x: number, z: number): number
	local best = 0
	for _, dune in BeachLayout.DUNES do
		local dx, dz = x - dune.center.X, z - dune.center.Z
		local d2 = dx * dx + dz * dz
		local r = dune.radius
		if d2 < r * r then
			local y = dune.centerY + math.sqrt(r * r - d2)
			if y > best then
				best = y
			end
		end
	end
	return best
end

function BeachLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Pier", math.huge
	for _, name in BeachLayout.ZONE_ORDER do
		local c = BeachLayout.ZONES[name]
		local d = (Vector3.new(position.X, 0, position.Z) - c).Magnitude
		if d < bestDist then
			best, bestDist = name, d
		end
	end
	return best
end

-- 꾸밈 NPC (기획서 v1.6, 4.7절). 로컬 좌표. 북쪽(-Z)이 바다.
BeachLayout.NPCS = {
	{
		id = "SB_Lifeguard",
		role = "Lifeguard",
		position = Vector3.new(70, 0, -100),
		lookAt = Vector3.new(70, 0, -150),
	},
	{ id = "SB_Kid", role = "Kid", position = Vector3.new(-80, 0, 52), lookAt = Vector3.new(-78, 0, 57) },
	{ id = "SB_Mom", role = "Mom", position = Vector3.new(-70, 0, 52), lookAt = Vector3.new(-80, 0, 52) },
	{ id = "SB_Beachgoer1", role = "Beachgoer", position = Vector3.new(85, 0, 66), lookAt = Vector3.new(85, 0, 90) },
	{
		id = "SB_Beachgoer2",
		role = "Beachgoer",
		position = Vector3.new(-110, 0, -9),
		lookAt = Vector3.new(-125, 0, -15),
	},
}

function BeachLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = BeachLayout.HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge then
		return true
	end
	-- 나무 데크 길 (남북 |x|<4, 동서 |z|<4, 여유 4)
	if math.abs(x) < 8 and z > -130 and z < 130 then
		return true
	end
	if math.abs(z) < 8 and x > -115 and x < 115 then
		return true
	end
	if z > 100 and math.abs(x) < 38 then
		return true
	end
	local function near(center: Vector3, radius: number)
		local dx, dz = x - center.X, z - center.Z
		return dx * dx + dz * dz < radius * radius
	end
	local function inBox(center: Vector3, hx: number, hz: number)
		return math.abs(x - center.X) < hx and math.abs(z - center.Z) < hz
	end
	local zones = BeachLayout.ZONES
	if inBox(zones.Pier, 14, 28) or inBox(zones.Lifeguard, 12, 12) or inBox(zones.Huts, 28, 10) then
		return true
	end
	if near(zones.Sandcastles, 26) or near(zones.RockPool, 17) then
		return true
	end
	for _, dune in BeachLayout.DUNES do
		if near(dune.center, dune.radius + 3) then
			return true
		end
	end
	for _, lamp in BeachLayout.lampSpots() do
		if near(lamp, 5) then
			return true
		end
	end
	return false
end

-- 소품 배치에 쓰는 해변 소품
BeachLayout.PROP_KINDS = { "Palm", "Palm", "Palm", "Umbrella", "Umbrella", "Chair", "Rock", "Rock", "Bucket" }

BeachLayout.PROP_POINTS = {
	Palm = { distance = 2.4, count = 2 }, -- 야자나무 밑동
	Umbrella = { distance = 1.8, count = 1 }, -- 파라솔 그늘 아래 (기둥 옆)
	Chair = { distance = 3.0, count = 1 }, -- 비치 의자 옆
	Rock = { distance = 3.0, count = 1 },
	Bucket = { distance = 1.6, count = 1 }, -- 모래 양동이 옆
}

-- 고정 구조 주변 보물 후보 지점
function BeachLayout.fixedPoints(add, onGround, polar)
	local Z = BeachLayout.ZONES

	-- 부두: 다리 기둥 바깥쪽 + 데크 끝
	for _, leg in BeachLayout.PIER_LEG_OFFSETS do
		local side = if leg.X < 0 then -2 else 2
		add("Pier", onGround(Z.Pier.X + leg.X + side, Z.Pier.Z + leg.Z))
	end
	add("Pier", onGround(Z.Pier.X - 7, Z.Pier.Z + 24)) -- 데크로 오르는 계단 옆
	add("Pier", onGround(Z.Pier.X + 11, Z.Pier.Z + 22))

	-- 망루: 아래, 기둥 옆, 사다리 옆
	local t = Z.Lifeguard
	local h = BeachLayout.TOWER_HALF
	add("Lifeguard", onGround(t.X, t.Z))
	add("Lifeguard", onGround(t.X - h - 1.5, t.Z - h - 1.5))
	add("Lifeguard", onGround(t.X + h + 1.5, t.Z - h - 1.5))
	add("Lifeguard", onGround(t.X + h + 1.5, t.Z + h + 1.5))
	add("Lifeguard", onGround(t.X - 2.5, t.Z + h + 3))
	add("Lifeguard", onGround(t.X + 9, t.Z + 2)) -- 구명 부표 옆

	-- 모래 언덕: 꼭대기, 중턱, 기슭
	for _, dune in BeachLayout.DUNES do
		add("Dunes", onGround(dune.center.X, dune.center.Z))
		for i = 1, 4 do
			add("Dunes", polar(dune.center, dune.radius * 0.45, i * 90 + 30))
		end
		for i = 1, 3 do
			add("Dunes", polar(dune.center, dune.radius * 0.9, i * 120 + 10))
		end
	end

	-- 모래성: 성마다 양옆
	for _, castle in BeachLayout.CASTLES do
		local c = Z.Sandcastles + castle
		add("Sandcastles", onGround(c.X + 4, c.Z + 1))
		add("Sandcastles", onGround(c.X - 3, c.Z - 3.5))
	end
	add("Sandcastles", onGround(Z.Sandcastles.X + 2, Z.Sandcastles.Z + 2)) -- 마당 가운데 삽 옆

	-- 오두막: 앞, 사이, 뒤
	for i, hut in BeachLayout.HUTS do
		local c = Z.Huts + hut
		add("Huts", onGround(c.X, c.Z + 6.5)) -- 문 앞
		if i < #BeachLayout.HUTS then
			add("Huts", onGround(c.X + 6, c.Z)) -- 오두막 사이 틈
		end
	end
	add("Huts", onGround(Z.Huts.X - 24, Z.Huts.Z - 6))
	add("Huts", onGround(Z.Huts.X + 24, Z.Huts.Z - 6))

	-- 갯바위: 바위 바깥쪽
	for i = 1, 8 do
		add("RockPool", polar(Z.RockPool, BeachLayout.POOL_ROCK_RADIUS + 3.2, i * 45))
	end
	add("RockPool", polar(Z.RockPool, BeachLayout.POOL_DIAMETER / 2 + 0.5, 0)) -- 물가

	-- 횃불 아래
	for _, lamp in BeachLayout.lampSpots() do
		local p = onGround(lamp.X + 1.5, lamp.Z + 1.5)
		add(BeachLayout.nearestZone(p), p, "Torch")
	end
end

return BeachLayout
