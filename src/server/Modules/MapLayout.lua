--!strict
-- MapLayout: 공원과 대기실의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- MapBuilder(파트 생성)와 SpawnPlan(보물 후보 지점 계산)이 같은 값을 쓰도록 한 곳에 모았다.
-- 좌표 단위는 스터드. 공원 바닥 윗면이 y = 0.

local MapLayout = {}

-- 맵 정보 (MapRegistry가 읽는다)
MapLayout.ID = "PicnicPark"
MapLayout.NAME_KEY = "Map.PicnicPark"
MapLayout.ID_PREFIX = "PP" -- 보물 후보 지점 ID 앞머리
MapLayout.ORIGIN = Vector3.zero -- 맵 중심의 월드 위치
MapLayout.SEED = 101 -- 소품 배치 난수 씨앗
MapLayout.LAYOUT_COUNT = 4

MapLayout.PARK_HALF_SIZE = 150 -- 공원은 300 x 300
MapLayout.HALF_SIZE = MapLayout.PARK_HALF_SIZE
MapLayout.LOBBY_CENTER = Vector3.new(0, 0, 450) -- 공원 경계에서 약 240스터드 (보물 표시 반경 60보다 훨씬 멀리)
MapLayout.LOBBY_HALF_SIZE = 70
MapLayout.START_LINE_Z = 120

-- 구역 6개 (기획서 4.4절 "약 6구역")
MapLayout.ZONES = {
	Pond = Vector3.new(-75, 0, -65),
	Playground = Vector3.new(75, 0, -65),
	Hill = Vector3.new(0, 0, -115),
	Picnic = Vector3.new(-75, 0, 60),
	Flowers = Vector3.new(75, 0, 60),
	Camp = Vector3.new(-125, 0, -10),
}
MapLayout.ZONE_ORDER = { "Pond", "Playground", "Hill", "Picnic", "Flowers", "Camp" }

-- 연못
MapLayout.POND_DIAMETER = 46
MapLayout.POND_ROCK_RADIUS = 25

-- 언덕: 큰 공을 묻어서 만든다
MapLayout.HILL_BALL_RADIUS = 30
MapLayout.HILL_BALL_CENTER_Y = -20

-- 놀이터 세부 위치 (구역 중심 기준 오프셋)
MapLayout.PLAYGROUND_TOWER = Vector3.new(-8, 0, 5)
MapLayout.PLAYGROUND_SWING = Vector3.new(10, 0, -8)
MapLayout.PLAYGROUND_GYM = Vector3.new(8, 0, 10)
MapLayout.PLAYGROUND_SANDBOX_HALF = 20

-- 소풍존
MapLayout.PICNIC_MATS = { Vector3.new(-12, 0, -8), Vector3.new(6, 0, -10), Vector3.new(-4, 0, 10) }
MapLayout.PICNIC_BENCHES = { Vector3.new(16, 0, 4), Vector3.new(16, 0, 14) }

-- 꽃밭: 화단 4개 (구역 중심 기준)
MapLayout.FLOWER_BEDS = {
	Vector3.new(-10, 0, -7),
	Vector3.new(-10, 0, 7),
	Vector3.new(10, 0, -7),
	Vector3.new(10, 0, 7),
}
MapLayout.FLOWER_BED_SIZE = Vector3.new(14, 0.8, 8)

-- 캠핑존
MapLayout.CAMP_TENT = Vector3.new(0, 0, -8)
MapLayout.CAMP_FIRE = Vector3.new(0, 0, 6)

-- 가로등 8개
function MapLayout.lampSpots(): { Vector3 }
	local spots = {}
	for _, d in { -90, -45, 45, 90 } do
		table.insert(spots, Vector3.new(7, 0, d))
		table.insert(spots, Vector3.new(d, 0, 7))
	end
	return spots
end

-- 땅 높이 (언덕 위에서는 구면 높이)
function MapLayout.groundHeight(x: number, z: number): number
	local hill = MapLayout.ZONES.Hill
	local dx, dz = x - hill.X, z - hill.Z
	local d2 = dx * dx + dz * dz
	local r = MapLayout.HILL_BALL_RADIUS
	local h = MapLayout.HILL_BALL_CENTER_Y
	if d2 < r * r then
		local y = h + math.sqrt(r * r - d2)
		if y > 0 then
			return y
		end
	end
	return 0
end

-- 가장 가까운 구역 이름
function MapLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Pond", math.huge
	for _, name in MapLayout.ZONE_ORDER do
		local c = MapLayout.ZONES[name]
		local d = (Vector3.new(position.X, 0, position.Z) - c).Magnitude
		if d < bestDist then
			best, bestDist = name, d
		end
	end
	return best
end

-- 꾸밈 NPC (기획서 v1.6, 4.7절). 로컬 좌표. lookAt = 바라보는 곳. 힌트를 주는 NPC는 라운드마다 무작위로 고른다.
-- 보물 후보 지점과 NPC_CLEARANCE 이상 떨어지게 둔다 (tests/npc.spec.luau가 확인)
MapLayout.NPCS = {
	{ id = "PP_Teacher1", role = "Teacher", position = Vector3.new(-57, 0, -41), lookAt = Vector3.new(0, 0, 60) },
	{ id = "PP_Teacher2", role = "Teacher", position = Vector3.new(55, 0, -65), lookAt = Vector3.new(75, 0, -65) },
	{ id = "PP_Teacher3", role = "Teacher", position = Vector3.new(-62, 0, 58), lookAt = Vector3.new(0, 0, 60) },
	{ id = "PP_Teacher4", role = "Teacher", position = Vector3.new(-118, 0, -8), lookAt = Vector3.new(-125, 0, -4) },
	{ id = "PP_Mom", role = "Mom", position = Vector3.new(-80, 0, 71), lookAt = Vector3.new(-77.5, 0, 69) },
	{ id = "PP_Kid", role = "Kid", position = Vector3.new(-77.5, 0, 69), lookAt = Vector3.new(-80, 0, 71) },
	{ id = "PP_Dad", role = "Dad", position = Vector3.new(-68, 0, 49), lookAt = Vector3.new(-78, 0, 70) },
}

-- 소품(나무, 바위 등)을 두면 안 되는 곳인지 (고정 구조, 길, 출발선, 가장자리)
function MapLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = MapLayout.PARK_HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge then
		return true
	end
	-- 산책로 (남북 길 |x|<5, 동서 길 |z|<5, 여유 4)
	if math.abs(x) < 9 and z > -130 and z < 130 then
		return true
	end
	if math.abs(z) < 9 and x > -115 and x < 115 then
		return true
	end
	-- 출발선 주변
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
	local zones = MapLayout.ZONES
	if near(zones.Pond, 33) or near(zones.Hill, 27) or near(zones.Picnic, 24) or near(zones.Camp, 16) then
		return true
	end
	if inBox(zones.Playground, 25, 25) or inBox(zones.Flowers, 22, 16) then
		return true
	end
	for _, lamp in MapLayout.lampSpots() do
		if near(lamp, 5) then
			return true
		end
	end
	return false
end

-- 소품 배치(Layout)에 쓰는 소품 종류 (여러 번 넣으면 더 자주 나옴)
MapLayout.PROP_KINDS = { "Tree", "Tree", "Tree", "Bush", "Bush", "Rock", "Rock", "Bench", "Stump" }

-- 소품 종류별 보물 지점 (소품 중심에서의 거리, 개수)
MapLayout.PROP_POINTS = {
	Tree = { distance = 2.2, count = 2 }, -- 나무 뿌리 근처
	Bush = { distance = 3.8, count = 1 }, -- 덤불 옆
	Rock = { distance = 3.0, count = 1 },
	Bench = { distance = 0, count = 1 }, -- 벤치 아래
	Stump = { distance = 1.8, count = 1 },
}

-- 고정 구조 주변 보물 후보 지점 (SpawnPlan이 부른다)
--   add(zone, 로컬 위치, 힌트용 장소 이름?), onGround(x, z) → 땅 위 로컬 위치, polar(중심, 반지름, 각도)
function MapLayout.fixedPoints(add, onGround, polar)
	local Z = MapLayout.ZONES

	-- 연못: 돌 바깥쪽 10곳 + 돌 사이 5곳
	for i = 1, 10 do
		add("Pond", polar(Z.Pond, MapLayout.POND_ROCK_RADIUS + 3.5, i * 36))
	end
	for i = 1, 5 do
		add("Pond", polar(Z.Pond, MapLayout.POND_ROCK_RADIUS + 1.5, i * 72 + 18))
	end

	-- 놀이터
	local tower = Z.Playground + MapLayout.PLAYGROUND_TOWER
	add("Playground", onGround(tower.X, tower.Z), "Slide") -- 미끄럼틀 탑 아래
	add("Playground", onGround(tower.X + 3.5, tower.Z - 18), "Slide") -- 미끄럼틀 끝 옆
	add("Playground", onGround(tower.X - 3.5, tower.Z + 9), "Slide") -- 계단 옆
	local swing = Z.Playground + MapLayout.PLAYGROUND_SWING
	add("Playground", onGround(swing.X - 3, swing.Z - 2.5), "Swing") -- 그네 아래
	add("Playground", onGround(swing.X + 3, swing.Z + 2.5), "Swing")
	add("Playground", onGround(swing.X - 7.5, swing.Z), "Swing") -- 그네 기둥 옆
	local gym = Z.Playground + MapLayout.PLAYGROUND_GYM
	add("Playground", onGround(gym.X, gym.Z)) -- 놀이대 아래
	add("Playground", onGround(gym.X + 5, gym.Z + 5))
	local s = MapLayout.PLAYGROUND_SANDBOX_HALF - 2
	for _, corner in { Vector3.new(-s, 0, -s), Vector3.new(s, 0, -s), Vector3.new(-s, 0, s), Vector3.new(s, 0, s) } do
		add("Playground", onGround(Z.Playground.X + corner.X, Z.Playground.Z + corner.Z), "Sandbox")
	end

	-- 언덕: 꼭대기, 중턱, 기슭
	add("Hill", onGround(Z.Hill.X, Z.Hill.Z))
	for i = 1, 4 do
		add("Hill", polar(Z.Hill, 10, i * 90 + 45))
	end
	for i = 1, 6 do
		add("Hill", polar(Z.Hill, 18, i * 60))
	end
	for i = 1, 4 do
		add("Hill", polar(Z.Hill, 25, i * 90))
	end

	-- 소풍존: 돗자리 모서리, 바구니, 벤치 아래·뒤
	for _, mat in MapLayout.PICNIC_MATS do
		local c = Z.Picnic + mat
		add("Picnic", onGround(c.X + 4, c.Z + 4), "Mat")
		add("Picnic", onGround(c.X - 4, c.Z - 4), "Mat")
	end
	add("Picnic", onGround(Z.Picnic.X - 9.5, Z.Picnic.Z - 8), "Basket") -- 바구니 옆
	for _, bench in MapLayout.PICNIC_BENCHES do
		local c = Z.Picnic + bench
		add("Picnic", onGround(c.X, c.Z), "Bench") -- 벤치 아래
		add("Picnic", onGround(c.X + 2.5, c.Z), "Bench") -- 벤치 뒤
	end

	-- 꽃밭: 화단 양 끝 + 가운데
	for _, bed in MapLayout.FLOWER_BEDS do
		local c = Z.Flowers + bed
		local half = MapLayout.FLOWER_BED_SIZE.X / 2 + 1.2
		add("Flowers", onGround(c.X - half, c.Z))
		add("Flowers", onGround(c.X + half, c.Z))
	end
	add("Flowers", onGround(Z.Flowers.X, Z.Flowers.Z))

	-- 캠핑존: 텐트 안, 텐트 옆, 통나무 의자 뒤
	local tent = Z.Camp + MapLayout.CAMP_TENT
	add("Camp", onGround(tent.X, tent.Z), "Tent")
	add("Camp", onGround(tent.X, tent.Z - 5.5), "Tent")
	add("Camp", onGround(tent.X + 5.5, tent.Z + 2), "Tent")
	local fire = Z.Camp + MapLayout.CAMP_FIRE
	add("Camp", onGround(fire.X + 6, fire.Z + 2), "Campfire")
	add("Camp", onGround(fire.X - 6, fire.Z + 2), "Campfire")
	add("Camp", onGround(fire.X, fire.Z + 5), "Campfire")

	-- 가로등 기둥 아래
	for _, lamp in MapLayout.lampSpots() do
		local p = onGround(lamp.X + 1.5, lamp.Z + 1.5)
		add(MapLayout.nearestZone(p), p, "Lamp")
	end
end

return MapLayout
