--!strict
-- SpawnPlan: 보물 후보 지점과 소품 배치(Layout)를 "계산"만 하는 순수 모듈 (기획서 4.3, 4.4절)
-- 파트는 만들지 않는다. LayoutBuilder가 이 결과로 ServerStorage에 파트를 만든다.
-- 같은 번호의 배치는 항상 같은 결과가 나오도록 자체 난수(LCG)를 쓴다.
--
--   SpawnPlan.fixedPoints(def)      → 고정 구조 주변 후보 지점 (그 맵의 모든 라운드에서 사용)
--   SpawnPlan.layout(def, index)    → { props = {...}, points = {...} } 배치별 소품과 후보 지점
-- def는 맵 정의 모듈(MapLayout = 소풍 공원, BeachLayout = 햇살 해변). 결과 좌표는 월드 좌표.

local MapLayout = require(script.Parent.MapLayout)

export type SpawnPoint = {
	id: string,
	zone: string,
	position: Vector3,
	spot: string?, -- 힌트 NPC가 말하는 장소 이름 키 (Hint.Spot.<spot>), 없으면 구역만 말한다
	onPart: boolean?, -- 지형이 아니라 파트(부두 데크 등) 위의 지점. 땅 높이에 맞추지 않는다
	-- 숨긴 모양 (쪽지를 어떻게 놓을지, 클라이언트가 그린다): Ground(땅에 놓임) | Tuck(바위 밑에 반쯤 밀어 넣음)
	--   | Wedge(틈·줄기·양동이에 세워 끼움) | Branch(가지·덤불 위에 비스듬히) | Seat(의자·그루터기 위)
	pose: string?,
	yaw: number?, -- 쪽지 방향 (라디안)
	lift: number?, -- liftFrom 지점의 땅 높이에서 이만큼 위 (소품 위에 올린 쪽지)
	liftFrom: Vector3?, -- 높이 기준이 되는 소품 바닥 중심 (월드 좌표)
	approach: Vector3?, -- 봇이 걸어가서 서는 땅 위치 (월드 좌표). 없으면 position
	search: boolean?, -- 뒤져 봐야 나오는 자리 (4.10절). 쪽지가 있어도 찾아보기 전에는 아무에게도 안 보인다
	indoor: boolean?, -- 건물 안 바닥 위 (과자집). position과 approach를 땅 높이에 맞추지 않는다
	prop: number?, -- 이 지점이 붙은 소품 번호 (LayoutPlan.props의 순서)
}

-- 소품 하나에 숨길 자리 (def.PROP_SPOTS[kind]의 항목)
export type PropSpot = {
	pose: string,
	offset: Vector3, -- 소품 바닥 중심 기준 로컬 위치 (Y = 높이). unscaled가 아니면 소품 크기를 곱한다
	approach: Vector3?, -- 봇이 서는 로컬 위치 (Y 무시)
	yawOffset: number?,
	spot: string?, -- 힌트 장소 키 (없으면 소품 종류)
	unscaled: boolean?, -- 벤치·의자처럼 크기가 바뀌지 않는 소품
	search: boolean?, -- 뒤지는 소품: offset은 돋보기가 뜨고 쪽지가 튀어나오는 자리
}

export type PropPlan = {
	kind: string, -- "Tree" | "Bush" | "Rock" | "Crate" 등 (LayoutBuilder.PROP_BUILDERS)
	position: Vector3, -- 바닥 중심
	yaw: number, -- 라디안
	scale: number,
	indoor: boolean?, -- 건물 안 바닥에 놓는다 (position.Y = 바닥 높이, 땅에 맞추거나 묻지 않는다)
	room: { min: Vector3, max: Vector3 }?, -- 건물 안이면 그 방의 범위 (월드 좌표)
}

export type LayoutPlan = {
	index: number,
	props: { PropPlan },
	points: { SpawnPoint },
}

local SpawnPlan = {}

SpawnPlan.LAYOUT_COUNT = 4 -- 맵마다 def.LAYOUT_COUNT가 우선
SpawnPlan.PROPS_PER_LAYOUT = 32 -- 맵마다 def.PROPS_PER_LAYOUT가 우선
SpawnPlan.POINT_LIFT = 0.12 -- 땅에 놓인 쪽지 중심의 높이 (쪽지 두께의 절반쯤)
SpawnPlan.PROP_SINK = 0.2 -- LayoutBuilder가 소품을 땅에 살짝 묻는 깊이
SpawnPlan.NPC_POINT_CLEARANCE = 4 -- 보물 후보 지점은 NPC와 이만큼 떨어진다 (4.7절)
SpawnPlan.NPC_PROP_CLEARANCE = 6 -- 소품도 NPC와 겹치지 않게
SpawnPlan.DRY_MARGIN = 0.3 -- 보물 지점은 수면보다 이만큼 높은 땅에만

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

-- 맵 정의(def)를 받아 로컬 좌표 도우미를 만든다
local function helpers(def)
	local function onGround(x: number, z: number): Vector3
		return Vector3.new(x, def.groundHeight(x, z) + SpawnPlan.POINT_LIFT, z)
	end
	local function polar(center: Vector3, radius: number, degrees: number): Vector3
		local a = math.rad(degrees)
		return onGround(center.X + math.cos(a) * radius, center.Z + math.sin(a) * radius)
	end
	return onGround, polar
end

-- 고정 구조 주변 지점 (월드 좌표). 모두 걸어서 닿는 땅 위(또는 낮은 구조 아래)다.
function SpawnPlan.fixedPoints(def): { SpawnPoint }
	def = def or MapLayout
	local points: { SpawnPoint } = {}
	local function add(zone: string, localPosition: Vector3, spot: string?, onPart: boolean?, approach: Vector3?)
		table.insert(points, {
			id = ("%s_F%03d"):format(def.ID_PREFIX, #points + 1),
			zone = zone,
			position = def.ORIGIN + localPosition,
			spot = spot,
			onPart = onPart,
			indoor = if def.isIndoors then def.isIndoors(localPosition.X, localPosition.Z) else nil,
			approach = if approach then def.ORIGIN + approach else nil,
		})
	end
	local onGround, polar = helpers(def)
	def.fixedPoints(add, onGround, polar)
	return points
end

-- 꾸밈 NPC 위치 (월드 좌표, 발 높이). NPC가 없는 맵이면 빈 목록
function SpawnPlan.npcs(def): { { id: string, role: string, position: Vector3, lookAt: Vector3 } }
	local list = {}
	for _, npc in def.NPCS or {} do
		local p = npc.position
		table.insert(list, {
			id = npc.id,
			role = npc.role,
			position = def.ORIGIN + Vector3.new(p.X, def.groundHeight(p.X, p.Z), p.Z),
			lookAt = def.ORIGIN + Vector3.new(npc.lookAt.X, def.groundHeight(p.X, p.Z), npc.lookAt.Z),
		})
	end
	return list
end

-- 로컬 좌표 (x, z)가 NPC와 radius 안인지
local function nearNpc(def, x: number, z: number, radius: number): boolean
	for _, npc in def.NPCS or {} do
		local dx, dz = x - npc.position.X, z - npc.position.Z
		if dx * dx + dz * dz < radius * radius then
			return true
		end
	end
	return false
end

-- 소품을 둘 수 있는 자리 후보 (격자 + 흔들기). 배치마다 다른 흔들기와 순서를 쓴다.
local function propSites(def, rng): { Vector3 }
	local sites = {}
	local step = 17
	local half = def.HALF_SIZE - 12
	local x = -half
	while x <= half do
		local z = -half
		while z <= half do
			local px = x + rng.range(-4, 4)
			local pz = z + rng.range(-4, 4)
			if not def.isBlockedForProp(px, pz) and not nearNpc(def, px, pz, SpawnPlan.NPC_PROP_CLEARANCE) then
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

-- 맵 def의 index번 소품 배치 (월드 좌표)
function SpawnPlan.layout(def, index: number): LayoutPlan
	if type(def) == "number" then
		-- 예전 호출 방식 SpawnPlan.layout(index) 지원 (공원)
		def, index = MapLayout, def
	end
	local rng = makeRng(7919 * index + def.SEED)
	local onGround = helpers(def)
	local sites = propSites(def, rng)
	local props: { PropPlan } = {}
	local points: { SpawnPoint } = {}
	local count = math.min(def.PROPS_PER_LAYOUT or SpawnPlan.PROPS_PER_LAYOUT, #sites)
	-- 소품 하나와 거기 딸린 쪽지 자리를 더한다. zone이 있으면 건물 안 가구 (site.Y = 바닥 높이)
	local function place(kind: string, site: Vector3, yaw: number, scale: number, zone: string?, floor: number?)
		local siteGround = if zone then site.Y else def.groundHeight(site.X, site.Z)
		table.insert(props, {
			kind = kind,
			position = def.ORIGIN + Vector3.new(site.X, siteGround, site.Z),
			yaw = yaw,
			scale = scale,
			indoor = zone ~= nil,
		})
		local i = #props
		local cosY, sinY = math.cos(yaw), math.sin(yaw)
		-- 소품 로컬 (x, z) → 맵 로컬 (x, z). CFrame.Angles(0, yaw, 0)과 같은 회전
		local function toMap(o: Vector3, k: number): (number, number)
			return site.X + (o.X * cosY + o.Z * sinY) * k, site.Z + (-o.X * sinY + o.Z * cosY) * k
		end
		for _, spec: PropSpot in def.PROP_SPOTS[kind] do
			local k = if spec.unscaled then 1 else scale
			local px, pz = toMap(spec.offset, k)
			if not zone and nearNpc(def, px, pz, SpawnPlan.NPC_POINT_CLEARANCE) then
				continue
			end
			local ax, az = px, pz
			if spec.approach then
				ax, az = toMap(spec.approach, k)
			end
			if zone then
				-- 건물 안 가구: 바닥 높이가 정해져 있다
				local lift = spec.offset.Y * k
				table.insert(points, {
					id = ("%s_L%d_%03d"):format(def.ID_PREFIX, index, #points + 1),
					zone = zone,
					position = def.ORIGIN + Vector3.new(px, siteGround + lift, pz),
					spot = (spec.spot or kind) .. (if floor == 2 then "2F" else ""),
					pose = spec.pose,
					yaw = yaw + (spec.yawOffset or 0),
					lift = lift,
					liftFrom = def.ORIGIN + Vector3.new(site.X, siteGround, site.Z),
					approach = def.ORIGIN + Vector3.new(ax, siteGround, az),
					search = spec.search,
					indoor = true,
					prop = i,
				})
				continue
			end
			local approach = Vector3.new(ax, def.groundHeight(ax, az), az)
			if def.WATER_LEVEL and approach.Y < def.WATER_LEVEL + SpawnPlan.DRY_MARGIN then
				continue -- 물가에 너무 붙은 지점
			end
			if def.isWater and def.isWater(ax, az) then
				continue
			end
			local onTerrain = spec.pose == "Ground" or spec.pose == "Tuck"
			local position, lift, liftFrom
			if onTerrain then
				position = onGround(px, pz)
				if def.WATER_LEVEL and position.Y - SpawnPlan.POINT_LIFT < def.WATER_LEVEL + SpawnPlan.DRY_MARGIN then
					continue
				end
			else
				-- 소품 위·속: 소품 바닥(묻힌 깊이 포함)에서 offset.Y만큼 위
				lift = spec.offset.Y * k - SpawnPlan.PROP_SINK
				position = Vector3.new(px, siteGround + lift, pz)
				liftFrom = def.ORIGIN + Vector3.new(site.X, siteGround, site.Z)
			end
			table.insert(points, {
				id = ("%s_L%d_%03d"):format(def.ID_PREFIX, index, #points + 1),
				zone = def.nearestZone(position),
				position = def.ORIGIN + position,
				spot = spec.spot or kind,
				pose = spec.pose,
				yaw = yaw + (spec.yawOffset or 0),
				lift = lift,
				liftFrom = liftFrom,
				approach = def.ORIGIN + approach,
				search = spec.search,
				prop = i,
			})
		end
	end
	for i = 1, count do
		local kind = def.PROP_KINDS[rng.int(1, #def.PROP_KINDS)]
		local yaw = rng.range(0, math.pi * 2)
		place(kind, sites[i], yaw, rng.range(0.85, 1.2))
	end
	if def.indoorProps then
		for _, item in def.indoorProps(rng) do
			place(item.kind, item.position, item.yaw, item.scale, item.zone, item.floor)
			if item.room then
				props[#props].room = { min = def.ORIGIN + item.room.min, max = def.ORIGIN + item.room.max }
			end
		end
	end
	return { index = index, props = props, points = points }
end

return SpawnPlan
