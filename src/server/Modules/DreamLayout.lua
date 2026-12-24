--!strict
-- DreamLayout: 세 번째 맵 "꿈나라 놀이공원"의 좌표 기준 (순수 데이터, Roblox 서비스 사용 안 함)
-- 좌표는 맵 중심(ORIGIN) 기준 로컬 좌표. 남쪽(+Z)에 출발선과 정문, 북쪽(-Z) 끝에 동화 성.
-- MapLayout(소풍 공원)·BeachLayout(햇살 해변)과 같은 형태라 SpawnPlan·LayoutBuilder·BotService가 그대로 쓴다.
--
-- 기획서 v1.9 (4.3절): 440 x 440 놀이공원
--   * 정문(매표소, 풍선 수레) → 벽돌 큰길(삼각 깃발 줄) → 분수 → 회전목마 광장 → 동화 성
--   * 서북쪽 대관람차, 동북쪽 롤러코스터(기차가 트랙을 돈다), 동쪽 커피잔, 서쪽 먹거리 광장,
--     동남쪽 오리배 호수(선착장), 서남쪽 울타리 미로
--   * 놀이기구는 움직이는 모습만 보여 주고 탈 수는 없다 (클라이언트가 돌린다, LobbyController)

local TerrainShape = require(script.Parent.TerrainShape)

local smoothstep, lerp, bump = TerrainShape.smoothstep, TerrainShape.lerp, TerrainShape.bump

local DreamLayout = {}

DreamLayout.ID = "DreamLand"
DreamLayout.NAME_KEY = "Map.DreamLand"
DreamLayout.ID_PREFIX = "DL"
DreamLayout.ORIGIN = Vector3.new(-1200, 0, 0) -- 공원(0)·해변(+1200)·대기실과 멀리 떨어진 곳 (4의 배수)
DreamLayout.SEED = 911
DreamLayout.LAYOUT_COUNT = 4
DreamLayout.PROPS_PER_LAYOUT = 56
DreamLayout.VERSION = 2

DreamLayout.HALF_SIZE = 220 -- 440 x 440
DreamLayout.START_LINE_Z = 190
DreamLayout.WATER_LEVEL = -1
DreamLayout.DRY_MARGIN = 0.25

DreamLayout.TERRAIN = { minX = -300, maxX = 300, minZ = -300, maxZ = 300, minY = -12, maxY = 36 }

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- 구역 8개
DreamLayout.ZONES = {
	FerrisWheel = v(-130, -120), -- 대관람차
	Castle = v(0, -178), -- 동화 성
	Coaster = v(140, -120), -- 롤러코스터
	Carousel = v(0, -30), -- 회전목마 광장
	FoodCourt = v(-130, 22), -- 먹거리 광장
	Teacups = v(135, 20), -- 커피잔
	Lake = v(105, 135), -- 오리배 호수
	Maze = v(-125, 132), -- 울타리 미로
}
DreamLayout.ZONE_ORDER = { "FerrisWheel", "Castle", "Coaster", "Carousel", "FoodCourt", "Teacups", "Lake", "Maze" }

local Z = DreamLayout.ZONES

-- 길: 큰길은 붉은 벽돌, 나머지는 보도블록
DreamLayout.PATHS = {
	{ name = "Main", width = 10, material = "Brick", points = { v(0, 232), v(0, -2) } },
	{ name = "North", width = 9, material = "Brick", points = { v(0, -58), v(0, -158) } },
	{ name = "Cross", width = 7, material = "Pavement", points = { v(-104, 18), v(114, 18) } },
	{
		name = "Upper",
		width = 7,
		material = "Pavement",
		points = { v(-130, -96), v(-130, -80), v(72, -80), v(72, -46), v(112, -46) },
	},
	{ name = "Lake", width = 6, material = "Pavement", points = { v(0, 118), v(64, 124) } },
	{ name = "Maze", width = 6, material = "Pavement", points = { v(0, 118), v(-104, 126) } },
}

-- 평평한 광장: 중심, 반지름, 재질
DreamLayout.PLAZAS = {
	{ center = Z.Carousel, radius = 26, material = "Pavement" },
	{ center = v(0, 88), radius = 15, material = "Pavement" }, -- 분수 광장
	{ center = Z.FoodCourt, radius = 30, material = "Pavement" },
	{ center = Z.Teacups, radius = 22, material = "Pavement" },
	{ center = v(-130, -104), radius = 16, material = "Pavement" }, -- 대관람차 타는 곳
	{ center = v(0, -150), radius = 18, material = "Cobblestone" }, -- 성 앞마당
	{ center = v(0, 160), radius = 20, material = "Brick" }, -- 정문
}

DreamLayout.FOUNTAIN = v(0, 88)
DreamLayout.FOUNTAIN_RADIUS = 7

-- 대관람차: 바퀴는 X-Y 평면 (남쪽에서 정면으로 보인다), Z축으로 돈다
DreamLayout.WHEEL = { axleHeight = 34, radius = 25, gondolas = 12, halfDepth = 2.6 }

-- 회전목마
DreamLayout.CAROUSEL_RADIUS = 13

-- 회전그네와 기념품 가게 (회전목마 광장 양옆)
DreamLayout.SWING_RIDE = v(62, -28)
DreamLayout.SWING_RADIUS = 9
DreamLayout.GIFT_SHOP = v(-62, -32)
DreamLayout.GIFT_SHOP_SIZE = Vector3.new(16, 9, 10)

-- 길가 벤치 (앉는 쪽이 길을 본다): 위치, 바라보는 방향(yaw, 라디안)
DreamLayout.BENCHES = {
	{ position = v(-40, 24.5), yaw = 0 },
	{ position = v(40, 24.5), yaw = 0 },
	{ position = v(-80, 11.5), yaw = math.pi },
	{ position = v(80, 11.5), yaw = math.pi },
	{ position = v(-60, -73.5), yaw = 0 },
	{ position = v(30, -86.5), yaw = math.pi },
	{ position = v(-13, 45), yaw = -math.pi / 2 },
	{ position = v(13, 105), yaw = math.pi / 2 },
}

-- 커피잔
DreamLayout.TEACUPS_RADIUS = 15
DreamLayout.TEACUPS_FENCE = 18.5

-- 동화 성: 본관 크기 (X 폭, Z 깊이)
DreamLayout.CASTLE_SIZE = Vector3.new(40, 16, 18)
DreamLayout.CASTLE_TOWER_RADIUS = 5

-- 먹거리 가게 3곳 (구역 중심 기준, 남쪽을 본다)과 파라솔 탁자
DreamLayout.STALLS = { v(-20, -20), v(0, -22), v(20, -20) }
DreamLayout.TABLES = { v(-16, 0), v(0, 2), v(16, 0), v(-10, 15), v(10, 15) }

-- 호수 (타원): 중심, X 반지름, Z 반지름
DreamLayout.LAKE_RX = 40
DreamLayout.LAKE_RZ = 27
DreamLayout.DOCK = { fromX = 58, toX = 80, z = 135, width = 6, deckTop = 1.1 }
DreamLayout.BRIDGES = {} -- 다리 없음 (호수는 둘러 간다)
DreamLayout.BOATS = { v(92, 128), v(98, 142), v(116, 124), v(124, 146) }

-- 울타리 미로: 5 x 5 칸, 칸 크기 7
DreamLayout.MAZE_CELLS = 5
DreamLayout.MAZE_CELL = 7
DreamLayout.MAZE_HEDGE_HEIGHT = 6

-- 롤러코스터 트랙 중심선 (로컬, Y = 땅에서의 높이). 정거장은 남쪽 직선 구간
local COASTER_NODES = {
	Vector3.new(96, 4, -58),
	Vector3.new(136, 4, -58),
	Vector3.new(162, 7, -62),
	Vector3.new(184, 20, -72),
	Vector3.new(197, 29, -90),
	Vector3.new(199, 29, -106),
	Vector3.new(194, 8, -130),
	Vector3.new(180, 5, -150),
	Vector3.new(160, 16, -168),
	Vector3.new(136, 19, -181),
	Vector3.new(111, 8, -182),
	Vector3.new(93, 6, -165),
	Vector3.new(87, 14, -140),
	Vector3.new(88, 10, -112),
	Vector3.new(90, 5, -84),
	Vector3.new(91, 4, -66),
}
DreamLayout.COASTER_NODES = COASTER_NODES
DreamLayout.COASTER_STATION = { center = v(116, -52), length = 34, depth = 6, top = 2.2 }

-- 닫힌 곡선 (Catmull-Rom)으로 부드럽게 만든 트랙 점 목록
local coasterCache: { Vector3 }? = nil
function DreamLayout.coasterPath(): { Vector3 }
	if coasterCache then
		return coasterCache
	end
	local list = {}
	local n = #COASTER_NODES
	local steps = 6
	for i = 1, n do
		local p0 = COASTER_NODES[(i - 2) % n + 1]
		local p1 = COASTER_NODES[i]
		local p2 = COASTER_NODES[i % n + 1]
		local p3 = COASTER_NODES[(i + 1) % n + 1]
		for s = 0, steps - 1 do
			local t = s / steps
			local t2, t3 = t * t, t * t * t
			table.insert(
				list,
				(p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
			)
		end
	end
	coasterCache = list
	return list
end

local coasterFlat: { Vector3 }? = nil
local function coasterDistance(x: number, z: number): number
	if not coasterFlat then
		local flat = {}
		for _, p in DreamLayout.coasterPath() do
			table.insert(flat, v(p.X, p.Z))
		end
		table.insert(flat, flat[1])
		coasterFlat = flat
	end
	return TerrainShape.polylineDistance(x, z, coasterFlat :: { Vector3 })
end
DreamLayout.coasterDistance = coasterDistance

---------------------------------------------------------------------------
-- 미로 (결정적으로 만든 길). walls = 남은 벽 목록 (로컬 좌표 선분)
---------------------------------------------------------------------------
local mazeCache = nil
function DreamLayout.maze()
	if mazeCache then
		return mazeCache
	end
	local n, cell = DreamLayout.MAZE_CELLS, DreamLayout.MAZE_CELL
	local rng = TerrainShape.rng(DreamLayout.SEED * 17 + 3)
	local visited = {}
	-- 칸 사이 벽: east[i][j] = (i,j)와 (i+1,j) 사이, south[i][j] = (i,j)와 (i,j+1) 사이
	local east, south = {}, {}
	for i = 1, n do
		visited[i], east[i], south[i] = {}, {}, {}
		for j = 1, n do
			east[i][j], south[i][j] = true, true
		end
	end
	local stack = { { 1, 1 } }
	visited[1][1] = true
	while #stack > 0 do
		local top = stack[#stack]
		local i, j = top[1], top[2]
		local options = {}
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local a, b = i + d[1], j + d[2]
			if a >= 1 and a <= n and b >= 1 and b <= n and not visited[a][b] then
				table.insert(options, { a, b })
			end
		end
		if #options == 0 then
			table.remove(stack)
		else
			local pick = options[1 + math.floor(rng.next() * #options) % #options]
			local a, b = pick[1], pick[2]
			if a ~= i then
				east[math.min(a, i)][j] = false
			else
				south[i][math.min(b, j)] = false
			end
			visited[a][b] = true
			table.insert(stack, pick)
		end
	end
	local c = Z.Maze
	local half = n * cell / 2
	local x0, z0 = c.X - half, c.Z - half
	local function cellCenter(i: number, j: number): Vector3
		return v(x0 + (i - 0.5) * cell, z0 + (j - 0.5) * cell)
	end
	local walls = {}
	local entryRow, exitRow = 3, 2 -- 동쪽 입구, 서쪽 출구 (칸 번호 j)
	for i = 1, n do
		for j = 1, n do
			if i < n and east[i][j] then
				table.insert(walls, { a = v(x0 + i * cell, z0 + (j - 1) * cell), b = v(x0 + i * cell, z0 + j * cell) })
			end
			if j < n and south[i][j] then
				table.insert(walls, { a = v(x0 + (i - 1) * cell, z0 + j * cell), b = v(x0 + i * cell, z0 + j * cell) })
			end
		end
	end
	-- 바깥 벽 (입구·출구 칸은 비움)
	for k = 1, n do
		table.insert(walls, { a = v(x0 + (k - 1) * cell, z0), b = v(x0 + k * cell, z0) })
		table.insert(walls, { a = v(x0 + (k - 1) * cell, z0 + n * cell), b = v(x0 + k * cell, z0 + n * cell) })
		if k ~= exitRow then
			table.insert(walls, { a = v(x0, z0 + (k - 1) * cell), b = v(x0, z0 + k * cell) })
		end
		if k ~= entryRow then
			table.insert(walls, { a = v(x0 + n * cell, z0 + (k - 1) * cell), b = v(x0 + n * cell, z0 + k * cell) })
		end
	end
	-- 막다른 칸 (벽이 3개) = 쪽지 숨기기 좋은 곳
	local deadEnds = {}
	for i = 1, n do
		for j = 1, n do
			local open = 0
			if i < n and not east[i][j] then
				open += 1
			end
			if i > 1 and not east[i - 1][j] then
				open += 1
			end
			if j < n and not south[i][j] then
				open += 1
			end
			if j > 1 and not south[i][j - 1] then
				open += 1
			end
			if (i == n and j == entryRow) or (i == 1 and j == exitRow) then
				open += 1
			end
			if open == 1 then
				table.insert(deadEnds, cellCenter(i, j))
			end
		end
	end
	mazeCache = {
		walls = walls,
		deadEnds = deadEnds,
		cellCenter = cellCenter,
		half = half,
		entry = v(c.X + half, z0 + (entryRow - 0.5) * cell),
		exit = v(c.X - half, z0 + (exitRow - 0.5) * cell),
	}
	return mazeCache
end

---------------------------------------------------------------------------
-- 지형 높이
---------------------------------------------------------------------------
local function pathDistance(x: number, z: number): number
	return TerrainShape.pathsDistance(x, z, DreamLayout.PATHS)
end
DreamLayout.pathDistance = pathDistance

local function lakeRatio(x: number, z: number): number
	local dx, dz = (x - Z.Lake.X) / DreamLayout.LAKE_RX, (z - Z.Lake.Z) / DreamLayout.LAKE_RZ
	return math.sqrt(dx * dx + dz * dz)
end
DreamLayout.lakeRatio = lakeRatio

local HILLS = {
	{ center = v(-190, -190), radius = 46, height = 9 },
	{ center = v(-200, -40), radius = 30, height = 5 },
	{ center = v(195, 190), radius = 34, height = 6 },
	{ center = v(-195, 205), radius = 30, height = 5 },
}

-- 놀이기구 자리는 완전히 평평하게
local PADS = {
	{ center = v(0, 195), radius = 40, height = 0 }, -- 출발선
	{ center = v(140, -118), radius = 80, height = 0 }, -- 롤러코스터
	{ center = Z.FerrisWheel, radius = 40, height = 0 },
	{ center = Z.Castle, radius = 34, height = 0 },
	{ center = Z.Maze, radius = 28, height = 0 },
}

local function rawHeight(_x: number, _z: number): number
	return 0
end

function DreamLayout.groundHeight(x: number, z: number): number
	local p = Vector3.new(x, 0, z)
	local h = 0
	-- 잔디밭의 완만한 굴곡 (길·광장에서는 평평)
	local flat = smoothstep(4, 14, pathDistance(x, z))
	for _, plaza in DreamLayout.PLAZAS do
		flat *= smoothstep(plaza.radius, plaza.radius + 10, (p - plaza.center).Magnitude)
	end
	h += 0.7 * math.sin(x / 23) * math.cos(z / 19) * flat
	for _, hill in HILLS do
		h += bump((p - hill.center).Magnitude, hill.radius, hill.height)
	end
	local e = math.max(math.abs(x), math.abs(z)) - DreamLayout.HALF_SIZE
	if e > 6 then
		h += 14 * smoothstep(6, 55, e)
	end
	h = TerrainShape.applyPads(x, z, h, PADS, rawHeight)
	-- 호수
	local r = lakeRatio(x, z)
	if r < 1.15 then
		h = lerp(-4.5, h, smoothstep(0.72, 1.12, r))
	end
	return h
end

function DreamLayout.isWater(x: number, z: number): boolean
	return DreamLayout.groundHeight(x, z) < DreamLayout.WATER_LEVEL + 0.1
end

function DreamLayout.terrainMaterial(x: number, z: number, h: number, slope: number): string
	local p = Vector3.new(x, 0, z)
	if h < DreamLayout.WATER_LEVEL + 0.5 and lakeRatio(x, z) < 1.2 then
		return "Sand"
	end
	if slope > 1.1 then
		return "Rock"
	end
	for _, path in DreamLayout.PATHS do
		if TerrainShape.polylineDistance(x, z, path.points) < path.width / 2 then
			return path.material
		end
	end
	for _, plaza in DreamLayout.PLAZAS do
		if (p - plaza.center).Magnitude < plaza.radius then
			return plaza.material
		end
	end
	if math.abs(x - 116) < 22 and math.abs(z + 52) < 6 then
		return "Pavement" -- 롤러코스터 타는 곳
	end
	if math.max(math.abs(x), math.abs(z)) > DreamLayout.HALF_SIZE + 8 then
		return "LeafyGrass"
	end
	return "Grass"
end

-- 밤에 켜지는 가로등 (길 옆)
function DreamLayout.lampSpots(): { Vector3 }
	return {
		v(7, 140),
		v(-7, 110),
		v(7, 60),
		v(-7, 30),
		v(-7, -70),
		v(7, -110),
		v(-60, 23),
		v(60, 23),
		v(-100, -75),
		v(-30, -75),
		v(40, -85),
		v(30, 127),
		v(-50, 128),
	}
end

-- 큰길 위 삼각 깃발 줄 (Z 위치)
DreamLayout.BUNTING_Z = { 140, 110, 75, 40, 12, -70, -100, -130 }

function DreamLayout.nearestZone(position: Vector3): string
	local best, bestDist = "Carousel", math.huge
	for _, name in DreamLayout.ZONE_ORDER do
		local c = DreamLayout.ZONES[name]
		local d = (Vector3.new(position.X, 0, position.Z) - c).Magnitude
		if d < bestDist then
			best, bestDist = name, d
		end
	end
	return best
end

---------------------------------------------------------------------------
-- 소품을 둘 수 없는 곳
---------------------------------------------------------------------------
local function near(x: number, z: number, center: Vector3, radius: number): boolean
	local dx, dz = x - center.X, z - center.Z
	return dx * dx + dz * dz < radius * radius
end

local function inBox(x: number, z: number, center: Vector3, hx: number, hz: number): boolean
	return math.abs(x - center.X) < hx and math.abs(z - center.Z) < hz
end

local function isDry(x: number, z: number): boolean
	return DreamLayout.groundHeight(x, z) > DreamLayout.WATER_LEVEL + DreamLayout.DRY_MARGIN
end
DreamLayout.isDry = isDry

-- 구조물 자리 (보물 후보 지점·장식 나무·NPC가 들어가면 안 되는 곳)
local function inStructure(x: number, z: number): boolean
	local W = DreamLayout.WHEEL
	if inBox(x, z, Z.FerrisWheel, W.radius + 6, 9) then
		return true
	end
	if inBox(x, z, v(-130, -108.5), 9, 5) then
		return true -- 타는 곳 발판
	end
	if near(x, z, Z.Carousel, DreamLayout.CAROUSEL_RADIUS + 2) then
		return true
	end
	if near(x, z, Z.Teacups, DreamLayout.TEACUPS_FENCE + 1) then
		return true
	end
	local cs = DreamLayout.CASTLE_SIZE
	if inBox(x, z, Z.Castle, cs.X / 2 + 7, cs.Z / 2 + 7) then
		return true
	end
	if near(x, z, DreamLayout.FOUNTAIN, DreamLayout.FOUNTAIN_RADIUS + 1.5) then
		return true
	end
	if near(x, z, DreamLayout.SWING_RIDE, 4) then
		return true -- 회전그네 기둥 (그네는 머리 위를 돈다)
	end
	local gs = DreamLayout.GIFT_SHOP_SIZE
	if inBox(x, z, DreamLayout.GIFT_SHOP, gs.X / 2 + 1.5, gs.Z / 2 + 1.5) then
		return true
	end
	for _, b in DreamLayout.BENCHES do
		if near(x, z, b.position, 3.6) then
			return true
		end
	end
	for _, stall in DreamLayout.STALLS do
		if inBox(x, z, Z.FoodCourt + stall, 6, 5) then
			return true
		end
	end
	if coasterDistance(x, z) < 3 then
		return true
	end
	local st = DreamLayout.COASTER_STATION
	if inBox(x, z, st.center, st.length / 2 + 1, st.depth / 2 + 1) then
		return true
	end
	local d = DreamLayout.DOCK
	if inBox(x, z, v((d.fromX + d.toX) / 2, d.z), (d.toX - d.fromX) / 2 + 1, d.width / 2 + 1) then
		return true
	end
	-- 정문 기둥·매표소
	if inBox(x, z, v(0, 160), 28, 4) and math.abs(x) > 5 then
		return true
	end
	return false
end
DreamLayout.inStructure = inStructure

local function isBlockedBase(x: number, z: number): boolean
	if not isDry(x, z) or lakeRatio(x, z) < 1.15 then
		return true
	end
	if pathDistance(x, z) < 5 then
		return true
	end
	if z > 150 and math.abs(x) < 40 then
		return true -- 출발선·정문
	end
	if inBox(x, z, Z.Maze, DreamLayout.maze().half + 5, DreamLayout.maze().half + 5) then
		return true
	end
	if inStructure(x, z) then
		return true
	end
	-- 놀이기구 둘레는 비워 둔다
	if near(x, z, Z.Carousel, 28) or near(x, z, Z.FoodCourt, 32) or near(x, z, Z.Teacups, 24) then
		return true
	end
	if inBox(x, z, Z.FerrisWheel, 36, 20) or coasterDistance(x, z) < 9 then
		return true
	end
	if inBox(x, z, Z.Castle, 30, 24) or near(x, z, DreamLayout.FOUNTAIN, 17) then
		return true
	end
	if near(x, z, DreamLayout.SWING_RIDE, DreamLayout.SWING_RADIUS + 9) or near(x, z, DreamLayout.GIFT_SHOP, 16) then
		return true
	end
	for _, b in DreamLayout.BENCHES do
		if near(x, z, b.position, 7) then
			return true
		end
	end
	for _, lamp in DreamLayout.lampSpots() do
		if near(x, z, lamp, 5) then
			return true
		end
	end
	if TerrainShape.slope(DreamLayout.groundHeight, x, z) > 0.6 then
		return true
	end
	return false
end

-- 장식 나무 (고정)
local sceneryCache: { { position: Vector3, scale: number, inside: boolean } }? = nil
local GROVES = {
	{ center = v(-180, -170), radius = 34, count = 9 },
	{ center = v(-185, -50), radius = 26, count = 6 },
	{ center = v(185, 40), radius = 26, count = 6 },
	{ center = v(-60, -130), radius = 22, count = 4 },
	{ center = v(55, -130), radius = 18, count = 3 },
	{ center = v(-60, 60), radius = 22, count = 5 },
	{ center = v(55, 60), radius = 22, count = 5 },
	{ center = v(165, 120), radius = 24, count = 5 },
	{ center = v(-180, 185), radius = 26, count = 5 },
	{ center = v(185, 190), radius = 24, count = 4 },
}
function DreamLayout.sceneryTrees()
	if sceneryCache then
		return sceneryCache
	end
	local rng = TerrainShape.rng(DreamLayout.SEED * 31 + 7)
	local list = {}
	local function farFromOthers(p: Vector3, gap: number): boolean
		for _, t in list do
			if (t.position - p).Magnitude < gap then
				return false
			end
		end
		return true
	end
	local edge = DreamLayout.HALF_SIZE - 6
	for _, grove in GROVES do
		local placed, tries = 0, 0
		while placed < grove.count and tries < grove.count * 30 do
			tries += 1
			local a, r = rng.range(0, math.pi * 2), grove.radius * math.sqrt(rng.next())
			local x, z = grove.center.X + math.cos(a) * r, grove.center.Z + math.sin(a) * r
			local p = Vector3.new(x, 0, z)
			if math.abs(x) < edge and math.abs(z) < edge and not isBlockedBase(x, z) and farFromOthers(p, 11) then
				table.insert(list, { position = p, scale = rng.range(0.95, 1.35), inside = true })
				placed += 1
			end
		end
	end
	-- 울타리 밖 나무
	local half = DreamLayout.HALF_SIZE
	for _, offset in { 14, 34 } do
		local d = -half - offset
		while d <= half + offset do
			for _, p in { v(-half - offset, d), v(half + offset, d), v(d, half + offset), v(d, -half - offset) } do
				local at = p + Vector3.new(rng.range(-5, 5), 0, rng.range(-5, 5))
				if not (math.abs(at.X) < 30 and at.Z > 0) then
					table.insert(list, { position = at, scale = rng.range(1.1, 1.5), inside = false })
				end
			end
			d += 22
		end
	end
	sceneryCache = list
	return list
end

function DreamLayout.isBlockedForProp(x: number, z: number): boolean
	local edge = DreamLayout.HALF_SIZE - 10
	if math.abs(x) > edge or math.abs(z) > edge then
		return true
	end
	if isBlockedBase(x, z) then
		return true
	end
	for _, t in DreamLayout.sceneryTrees() do
		if t.inside and near(x, z, t.position, 8) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 꾸밈 NPC (4.7절). 로컬 좌표
---------------------------------------------------------------------------
local FC = Z.FoodCourt
DreamLayout.NPCS = {
	{ id = "DL_Staff1", role = "Staff", position = v(-111, -98), lookAt = v(-125, -90) },
	{ id = "DL_Staff2", role = "Staff", position = v(112, 30), lookAt = v(100, 22) },
	{ id = "DL_Staff3", role = "Staff", position = v(138, -44), lookAt = v(120, -44) },
	{ id = "DL_Mom", role = "Mom", position = FC + v(-27, 8), lookAt = FC + v(-24, 12) },
	{ id = "DL_Kid", role = "Kid", position = FC + v(-24, 12), lookAt = FC + v(-27, 8) },
	{ id = "DL_Dad", role = "Dad", position = v(52, 147), lookAt = v(80, 135) },
	{ id = "DL_Teacher", role = "Teacher", position = v(30, -8), lookAt = v(10, -25) },
	{ id = "DL_Kid2", role = "Kid", position = v(-92, 140), lookAt = v(-100, 130) },
}

-- 소품 배치에 쓰는 소품
DreamLayout.PROP_KINDS = {
	"Tree",
	"Tree",
	"Bush",
	"Bush",
	"Bush",
	"Bench",
	"Planter",
	"Planter",
	"Bin",
	"Bin",
	"Crate",
	"GiftBox",
	"GiftBox",
}

DreamLayout.PROP_SPOTS = {
	Tree = {
		{
			pose = "Branch",
			offset = Vector3.new(1.6, 5.05, 0),
			approach = Vector3.new(2.8, 0, 1.4),
			spot = "TreeBranch",
		},
		{ pose = "Ground", offset = Vector3.new(-2.2, 0, 0.4), spot = "Tree" },
	},
	Bench = {
		{
			pose = "Seat",
			offset = Vector3.new(1.3, 2.32, -0.25),
			approach = Vector3.new(1.3, 0, -2.6),
			spot = "BenchSeat",
			unscaled = true,
		},
		{ pose = "Ground", offset = Vector3.new(-1, 0, 0.1), approach = Vector3.new(-1, 0, -2.6), unscaled = true },
	},
	-- 뒤져 보는 소품 (4.10절): 돋보기가 뜨고, 찾아보기 전에는 쪽지가 있는지 알 수 없다
	Bush = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 2.7, 0),
			approach = Vector3.new(3.2, 0, 1.6),
			spot = "BushIn",
		},
	},
	Planter = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 2.6, 0),
			approach = Vector3.new(3.4, 0, 0),
			spot = "PlanterIn",
			unscaled = true,
		},
	},
	Bin = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 3.1, 0),
			approach = Vector3.new(0, 0, 3),
			spot = "BinIn",
			unscaled = true,
		},
	},
	Crate = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 2.1, 0),
			approach = Vector3.new(0, 0, -3),
			spot = "CrateIn",
			unscaled = true,
		},
	},
	GiftBox = {
		{
			search = true,
			pose = "Seat",
			offset = Vector3.new(0, 2.2, 0),
			approach = Vector3.new(0, 0, -3),
			spot = "GiftBoxIn",
			unscaled = true,
		},
	},
}

---------------------------------------------------------------------------
-- 고정 구조 주변 보물 후보 지점
---------------------------------------------------------------------------
function DreamLayout.fixedPoints(add, onGround, _polar)
	local function addAt(zone: string?, x: number, z: number, spot: string?)
		if isDry(x, z) and pathDistance(x, z) > 1 and not inStructure(x, z) then
			local p = onGround(x, z)
			add(zone or DreamLayout.nearestZone(p), p, spot)
		end
	end

	-- 대관람차: 다리 발치, 타는 곳 옆, 바퀴 뒤
	local w = Z.FerrisWheel
	for _, dx in { -16, -8, 8, 16 } do
		addAt("FerrisWheel", w.X + dx, w.Z - 11, "Wheel")
	end
	for _, dx in { -20, 20 } do
		addAt("FerrisWheel", w.X + dx, w.Z + 11, "Wheel")
	end
	addAt("FerrisWheel", w.X - 12, w.Z + 16, "Wheel")
	addAt("FerrisWheel", w.X + 12, w.Z + 17, "TicketBooth")
	addAt("FerrisWheel", w.X + 30, w.Z - 4, "Wheel")
	addAt("FerrisWheel", w.X - 33, w.Z + 2, "Wheel")

	-- 동화 성: 탑 발치, 정문 옆, 성 뒤
	local c = Z.Castle
	local cs = DreamLayout.CASTLE_SIZE
	for _, dx in { -1, 1 } do
		addAt("Castle", c.X + dx * (cs.X / 2 + 8), c.Z + cs.Z / 2 + 3, "CastleTower")
		addAt("Castle", c.X + dx * (cs.X / 2 + 8), c.Z - cs.Z / 2 - 3, "CastleTower")
		addAt("Castle", c.X + dx * 8, c.Z + cs.Z / 2 + 7.5, "CastleGate")
		addAt("Castle", c.X + dx * 16, c.Z - cs.Z / 2 - 7.5, "Castle")
		addAt("Castle", c.X + dx * (cs.X / 2 + 9), c.Z, "Castle")
	end
	addAt("Castle", c.X, c.Z - cs.Z / 2 - 8, "Castle")

	-- 회전목마: 받침 둘레 (길 쪽은 비움)
	for k = 0, 9 do
		local a = math.rad(k * 36 + 18)
		local r = DreamLayout.CAROUSEL_RADIUS + 4
		addAt("Carousel", Z.Carousel.X + math.cos(a) * r, Z.Carousel.Z + math.sin(a) * r, "Carousel")
	end

	-- 회전그네 둘레, 기념품 가게 옆, 길가 벤치 옆
	for k = 0, 7 do
		local a = math.rad(k * 45 + 22)
		local r = DreamLayout.SWING_RADIUS + 5
		addAt(nil, DreamLayout.SWING_RIDE.X + math.cos(a) * r, DreamLayout.SWING_RIDE.Z + math.sin(a) * r, "SwingRide")
	end
	local g, gs = DreamLayout.GIFT_SHOP, DreamLayout.GIFT_SHOP_SIZE
	addAt(nil, g.X - gs.X / 2 - 2.5, g.Z, "GiftShop")
	addAt(nil, g.X + gs.X / 2 + 2.5, g.Z - 2, "GiftShop")
	addAt(nil, g.X - 4, g.Z - gs.Z / 2 - 2.5, "GiftShop")
	addAt(nil, g.X + 5, g.Z + gs.Z / 2 + 3, "GiftShop")
	for _, b in DreamLayout.BENCHES do
		local side = Vector3.new(math.cos(b.yaw), 0, -math.sin(b.yaw))
		local p = b.position + side * 4.4
		addAt(nil, p.X, p.Z, "Bench")
	end

	-- 분수 둘레
	for k = 0, 5 do
		local a = math.rad(k * 60 + 30)
		local r = DreamLayout.FOUNTAIN_RADIUS + 3.5
		addAt(nil, DreamLayout.FOUNTAIN.X + math.cos(a) * r, DreamLayout.FOUNTAIN.Z + math.sin(a) * r, "Fountain")
	end

	-- 롤러코스터: 트랙 기둥 옆 (기둥은 트랙 점마다)
	local path = DreamLayout.coasterPath()
	for i = 1, #path, 4 do
		local p = path[i]
		local nextP = path[i % #path + 1]
		local dir = (Vector3.new(nextP.X - p.X, 0, nextP.Z - p.Z)).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local s = if i % 8 == 1 then 4.5 else -4.5
		local at = Vector3.new(p.X, 0, p.Z) + side * s
		if p.Y > 7 and coasterDistance(at.X, at.Z) > 3.5 then
			addAt("Coaster", at.X, at.Z, "CoasterPost")
		end
	end
	local st = DreamLayout.COASTER_STATION
	addAt("Coaster", st.center.X - st.length / 2 - 3, st.center.Z + 1, "CoasterStation")
	addAt("Coaster", st.center.X + st.length / 2 + 3, st.center.Z + 1, "CoasterStation")

	-- 커피잔: 울타리 바깥 둘레 (서쪽 입구는 비움)
	for k = 0, 9 do
		local a = math.rad(k * 30 + 15 - 135)
		local r = DreamLayout.TEACUPS_FENCE + 2.5
		addAt("Teacups", Z.Teacups.X + math.cos(a) * r, Z.Teacups.Z + math.sin(a) * r, "Teacup")
	end

	-- 먹거리 광장: 가게 옆, 탁자 밑
	for _, stall in DreamLayout.STALLS do
		local s = FC + stall
		addAt("FoodCourt", s.X - 7, s.Z + 1, "FoodStand")
		addAt("FoodCourt", s.X + 7, s.Z - 2, "FoodStand")
	end
	for _, t in DreamLayout.TABLES do
		addAt("FoodCourt", FC.X + t.X + 0.6, FC.Z + t.Z + 0.4, "Table")
	end

	-- 호수: 물가 둘레, 선착장
	for k = 0, 11 do
		local a = math.rad(k * 30 + 8)
		local x = Z.Lake.X + math.cos(a) * DreamLayout.LAKE_RX * 1.22
		local zz = Z.Lake.Z + math.sin(a) * DreamLayout.LAKE_RZ * 1.25
		addAt("Lake", x, zz, "Lake")
	end
	local d = DreamLayout.DOCK
	add("Lake", Vector3.new(d.toX - 1.5, d.deckTop + 0.12, d.z + 1.6), "Dock", true)
	add("Lake", Vector3.new(d.toX - 7, d.deckTop + 0.12, d.z - 1.8), "Dock", true)

	-- 미로: 막다른 곳, 입구·출구 옆
	local maze = DreamLayout.maze()
	for _, p in maze.deadEnds do
		add("Maze", onGround(p.X + 1.2, p.Z - 1), "MazeEnd")
	end
	add("Maze", onGround(maze.entry.X + 4, maze.entry.Z + 6), "Maze")
	add("Maze", onGround(maze.exit.X - 4, maze.exit.Z - 6), "Maze")

	-- 정문: 매표소 옆
	for _, dx in { -1, 1 } do
		addAt(nil, dx * 34, 156, "TicketBooth")
		addAt(nil, dx * 30, 166, "TicketBooth")
	end

	-- 가로등 아래
	for _, lamp in DreamLayout.lampSpots() do
		addAt(nil, lamp.X + 1.5, lamp.Z + 1.5, "Lamp")
	end

	-- 장식 나무 밑동
	local n = 0
	for i, tree in DreamLayout.sceneryTrees() do
		if tree.inside and i % 2 == 1 then
			local a = math.rad(i * 67)
			local x, z = tree.position.X + math.cos(a) * 2.6, tree.position.Z + math.sin(a) * 2.6
			if not isBlockedBase(x, z) then
				addAt(nil, x, z, "Tree")
				n += 1
			end
		end
		if n >= 6 then
			break
		end
	end
end

return DreamLayout
