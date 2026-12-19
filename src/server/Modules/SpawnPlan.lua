--!strict
-- SpawnPlan: 보물 후보 지점과 소품 배치(Layout)를 "계산"만 하는 순수 모듈 (기획서 4.3, 4.4절)
-- 파트는 만들지 않는다. LayoutBuilder가 이 결과로 ServerStorage에 파트를 만든다.
-- 같은 번호의 배치는 항상 같은 결과가 나오도록 자체 난수(LCG)를 쓴다.
--
--   SpawnPlan.fixedPoints()   → 고정 구조 주변 후보 지점 (모든 라운드에서 사용)
--   SpawnPlan.layout(index)   → { props = {...}, points = {...} } 배치별 소품과 후보 지점

local MapLayout = require(script.Parent.MapLayout)

export type SpawnPoint = {
	id: string,
	zone: string,
	position: Vector3,
}

export type PropPlan = {
	kind: string, -- "Tree" | "Bush" | "Rock" | "Bench" | "Stump"
	position: Vector3, -- 바닥 중심
	yaw: number, -- 라디안
	scale: number,
}

export type LayoutPlan = {
	index: number,
	props: { PropPlan },
	points: { SpawnPoint },
}

local SpawnPlan = {}

SpawnPlan.LAYOUT_COUNT = 4
SpawnPlan.PROPS_PER_LAYOUT = 32
SpawnPlan.POINT_LIFT = 0.35 -- 쪽지가 땅에서 떠 있는 높이

-- 간단한 결정적 난수 (Roblox와 테스트 환경에서 같은 결과)
local function makeRng(seed: number)
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local rng = {}
	function rng.next(): number -- [0, 1)
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
	function rng.range(a: number, b: number): number
		return a + (b - a) * rng.next()
	end
	function rng.int(a: number, b: number): number
		return math.min(b, a + math.floor(rng.next() * (b - a + 1)))
	end
	return rng
end
SpawnPlan.makeRng = makeRng

local function onGround(x: number, z: number): Vector3
	return Vector3.new(x, MapLayout.groundHeight(x, z) + SpawnPlan.POINT_LIFT, z)
end

local function polar(center: Vector3, radius: number, degrees: number): Vector3
	local a = math.rad(degrees)
	return onGround(center.X + math.cos(a) * radius, center.Z + math.sin(a) * radius)
end

-- 고정 구조 주변 지점. 모두 걸어서 닿는 땅 위(또는 낮은 구조 아래)다.
function SpawnPlan.fixedPoints(): { SpawnPoint }
	local points: { SpawnPoint } = {}
	local function add(zone: string, position: Vector3)
		table.insert(points, {
			id = ("SP_F%03d"):format(#points + 1),
			zone = zone,
			position = position,
		})
	end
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
	add("Playground", onGround(tower.X, tower.Z)) -- 미끄럼틀 탑 아래
	add("Playground", onGround(tower.X + 3.5, tower.Z - 18)) -- 미끄럼틀 끝 옆
	add("Playground", onGround(tower.X - 3.5, tower.Z + 9)) -- 계단 옆
	local swing = Z.Playground + MapLayout.PLAYGROUND_SWING
	add("Playground", onGround(swing.X - 3, swing.Z - 2.5)) -- 그네 아래
	add("Playground", onGround(swing.X + 3, swing.Z + 2.5))
	add("Playground", onGround(swing.X - 7.5, swing.Z)) -- 그네 기둥 옆
	local gym = Z.Playground + MapLayout.PLAYGROUND_GYM
	add("Playground", onGround(gym.X, gym.Z)) -- 놀이대 아래
	add("Playground", onGround(gym.X + 5, gym.Z + 5))
	local s = MapLayout.PLAYGROUND_SANDBOX_HALF - 2
	for _, corner in { Vector3.new(-s, 0, -s), Vector3.new(s, 0, -s), Vector3.new(-s, 0, s), Vector3.new(s, 0, s) } do
		add("Playground", onGround(Z.Playground.X + corner.X, Z.Playground.Z + corner.Z))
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
		add("Picnic", onGround(c.X + 4, c.Z + 4))
		add("Picnic", onGround(c.X - 4, c.Z - 4))
	end
	add("Picnic", onGround(Z.Picnic.X - 9.5, Z.Picnic.Z - 8)) -- 바구니 옆
	for _, bench in MapLayout.PICNIC_BENCHES do
		local c = Z.Picnic + bench
		add("Picnic", onGround(c.X, c.Z)) -- 벤치 아래
		add("Picnic", onGround(c.X + 2.5, c.Z)) -- 벤치 뒤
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
	add("Camp", onGround(tent.X, tent.Z))
	add("Camp", onGround(tent.X, tent.Z - 5.5))
	add("Camp", onGround(tent.X + 5.5, tent.Z + 2))
	local fire = Z.Camp + MapLayout.CAMP_FIRE
	add("Camp", onGround(fire.X + 6, fire.Z + 2))
	add("Camp", onGround(fire.X - 6, fire.Z + 2))
	add("Camp", onGround(fire.X, fire.Z + 5))

	-- 가로등 기둥 아래
	for _, lamp in MapLayout.lampSpots() do
		local p = onGround(lamp.X + 1.5, lamp.Z + 1.5)
		add(MapLayout.nearestZone(p), p)
	end

	return points
end

-- 소품을 둘 수 있는 자리 후보 (격자 + 흔들기). 배치마다 다른 흔들기와 순서를 쓴다.
local function propSites(rng): { Vector3 }
	local sites = {}
	local step = 17
	local half = MapLayout.PARK_HALF_SIZE - 12
	local x = -half
	while x <= half do
		local z = -half
		while z <= half do
			local px = x + rng.range(-4, 4)
			local pz = z + rng.range(-4, 4)
			if not MapLayout.isBlockedForProp(px, pz) then
				table.insert(sites, Vector3.new(px, 0, pz))
			end
			z += step
		end
		x += step
	end
	-- 섞기
	for i = #sites, 2, -1 do
		local j = rng.int(1, i)
		sites[i], sites[j] = sites[j], sites[i]
	end
	return sites
end

local PROP_KINDS = { "Tree", "Tree", "Tree", "Bush", "Bush", "Rock", "Rock", "Bench", "Stump" }

-- 소품 종류별 보물 지점 (소품 중심 기준 거리, 개수)
local PROP_POINTS = {
	Tree = { distance = 2.2, count = 2 }, -- 나무 뿌리 근처
	Bush = { distance = 3.8, count = 1 }, -- 덤불 옆
	Rock = { distance = 3.0, count = 1 },
	Bench = { distance = 0, count = 1 }, -- 벤치 아래
	Stump = { distance = 1.8, count = 1 },
}

function SpawnPlan.layout(index: number): LayoutPlan
	local rng = makeRng(7919 * index + 101)
	local sites = propSites(rng)
	local props: { PropPlan } = {}
	local points: { SpawnPoint } = {}
	local count = math.min(SpawnPlan.PROPS_PER_LAYOUT, #sites)
	for i = 1, count do
		local site = sites[i]
		local kind = PROP_KINDS[rng.int(1, #PROP_KINDS)]
		local yaw = rng.range(0, math.pi * 2)
		table.insert(props, {
			kind = kind,
			position = Vector3.new(site.X, MapLayout.groundHeight(site.X, site.Z), site.Z),
			yaw = yaw,
			scale = rng.range(0.85, 1.2),
		})
		local rule = PROP_POINTS[kind]
		for k = 1, rule.count do
			local angle = yaw + (k - 1) * math.pi
			local px = site.X + math.cos(angle) * rule.distance
			local pz = site.Z + math.sin(angle) * rule.distance
			local position = onGround(px, pz)
			table.insert(points, {
				id = ("SP_L%d_%03d"):format(index, #points + 1),
				zone = MapLayout.nearestZone(position),
				position = position,
			})
		end
	end
	return { index = index, props = props, points = points }
end

return SpawnPlan
