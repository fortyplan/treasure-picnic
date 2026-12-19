--!strict
-- MapLayout: 공원과 대기실의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- MapBuilder(파트 생성)와 SpawnPlan(보물 후보 지점 계산)이 같은 값을 쓰도록 한 곳에 모았다.
-- 좌표 단위는 스터드. 공원 바닥 윗면이 y = 0.

local MapLayout = {}

MapLayout.PARK_HALF_SIZE = 150 -- 공원은 300 x 300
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

return MapLayout
