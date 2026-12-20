--!strict
-- TerrainShape: 맵 지형(높이·재질)을 계산할 때 쓰는 수학 도우미 (순수 모듈, Roblox 서비스 사용 안 함)
-- MapLayout(소풍 공원)과 BeachLayout(햇살 해변)이 같이 쓴다.

local TerrainShape = {}

function TerrainShape.clamp01(t: number): number
	return math.clamp(t, 0, 1)
end

-- a에서 b로 갈 때 0 → 1로 부드럽게 바뀌는 값 (a > b 도 됨)
function TerrainShape.smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

function TerrainShape.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- 둥근 언덕: 중심 거리 d, 반지름 r, 높이 h, 꼭대기 평지 반지름 flat
function TerrainShape.bump(d: number, r: number, h: number, flat: number?): number
	local f = flat or 0
	if d >= r then
		return 0
	end
	local t = math.max(0, d - f) / (r - f)
	return h * 0.5 * (1 + math.cos(math.pi * t))
end

-- 점 (px, pz)에서 선분 (ax, az)-(bx, bz)까지 거리
function TerrainShape.segmentDistance(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1) else 0
	local cx, cz = ax + dx * t - px, az + dz * t - pz
	return math.sqrt(cx * cx + cz * cz)
end

-- 꺾은선 길(Vector3 목록, Y 무시)까지 거리
function TerrainShape.polylineDistance(px: number, pz: number, points: { Vector3 }): number
	local best = math.huge
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local d = TerrainShape.segmentDistance(px, pz, a.X, a.Z, b.X, b.Z)
		if d < best then
			best = d
		end
	end
	return best
end

-- 여러 길 중 가장 가까운 길까지 거리
function TerrainShape.pathsDistance(px: number, pz: number, paths: { { points: { Vector3 }, width: number } }): number
	local best = math.huge
	for _, path in paths do
		local d = TerrainShape.polylineDistance(px, pz, path.points) - path.width / 2
		if d < best then
			best = d
		end
	end
	return best
end

-- 평평하게 다진 곳(광장, 놀이터 등)에 맞춰 높이를 섞는다.
-- pads: { center, radius, height? } — height가 없으면 rawHeight(center)를 쓴다
function TerrainShape.applyPads(x: number, z: number, h: number, pads, rawHeight: (number, number) -> number): number
	for _, pad in pads do
		local dx, dz = x - pad.center.X, z - pad.center.Z
		local d = math.sqrt(dx * dx + dz * dz)
		local blend = pad.blend or 14
		if d < pad.radius + blend then
			local target = pad.height
			if target == nil then
				target = rawHeight(pad.center.X, pad.center.Z)
			end
			local t = TerrainShape.smoothstep(pad.radius + blend, pad.radius, d)
			h = TerrainShape.lerp(h, target, t)
		end
	end
	return h
end

-- 높이 함수의 기울기 (경사가 급한 곳에는 소품·보물을 두지 않는다)
function TerrainShape.slope(height: (number, number) -> number, x: number, z: number): number
	local e = 1.5
	local gx = (height(x + e, z) - height(x - e, z)) / (2 * e)
	local gz = (height(x, z + e) - height(x, z - e)) / (2 * e)
	return math.sqrt(gx * gx + gz * gz)
end

-- 결정적 난수 (SpawnPlan과 같은 방식) — 장식 나무 위치 등에 쓴다
function TerrainShape.rng(seed: number)
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local rng = {}
	function rng.next(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
	function rng.range(a: number, b: number): number
		return a + (b - a) * rng.next()
	end
	return rng
end

return TerrainShape
