--[[
	겹친 면 찾기 (깜빡임 검사). 맵 점검들이 함께 쓴다.
	  local flickers = require("./flicker")
	  flickers(파트 목록, { [파트] = 배치 이름 }, function(y) return 그 높이의 밑면은 안 보이는가 end)
	겹친 두 면의 이름을 목록으로 돌려준다.
]]

local roblox = require("@lune/roblox")

-- 색이 다른 두 면이 같은 자리에 겹치면 보는 각도에 따라 번갈아 보인다 (깜빡임). 0.08스터드보다 가까우면 실패
-- 평평한 면끼리와, 축이 같은 원기둥 옆면끼리를 본다. 바닥이나 땅에 닿은 밑면은 보이지 않으니 뺀다
local FLICKER_GAP = 0.08
local function flickers(parts, layoutOf, hiddenDown)
	local found, buckets, columns = {}, {}, {}
	local function bucketKey(n, d)
		return ("%d,%d,%d,%d"):format(math.round(n.X * 50), math.round(n.Y * 50), math.round(n.Z * 50), d)
	end
	local function sameLook(a, b)
		return a.Color == b.Color and a.Transparency == b.Transparency
	end
	-- 다른 배치의 소품끼리는 함께 나오지 않는다
	local function apart(a, b)
		local x, y = layoutOf[a], layoutOf[b]
		return x ~= nil and y ~= nil and x ~= y
	end
	local function name(part)
		return part.Parent.Name .. "." .. part.Name
	end
	local function overlap(f, g): number
		local small, big = f, g
		if f.hu * f.hv > g.hu * g.hv then
			small, big = g, f
		end
		local hit = 0
		for x = -9, 9, 2 do
			for y = -9, 9, 2 do
				if small.round and x * x + y * y > 100 then
					continue
				end
				local q = small.c + small.u * (small.hu * x / 10) + small.v * (small.hv * y / 10) - big.c
				local inside = math.abs(q:Dot(big.u)) < big.hu and math.abs(q:Dot(big.v)) < big.hv
				if inside and not (big.round and q.Magnitude > big.hu) then
					hit += 1
				end
			end
		end
		return hit / 100 * 4 * small.hu * small.hv
	end
	local function addFace(face)
		local d = math.floor(face.c:Dot(face.n) / 0.5)
		local y = face.c.Y
		if face.n.Y < -0.9 and (layoutOf[face.part] or hiddenDown(y)) then
			return
		end
		for k = d - 1, d + 1 do
			for _, other in buckets[bucketKey(face.n, k)] or {} do
				if
					other.part ~= face.part
					and not sameLook(other.part, face.part)
					and not apart(other.part, face.part)
					and other.n:Dot(face.n) > 0.9999
					and math.abs((other.c - face.c):Dot(face.n)) < FLICKER_GAP
					and overlap(face, other) > 0.05
				then
					table.insert(found, name(face.part) .. " ↔ " .. name(other.part))
				end
			end
		end
		local key = bucketKey(face.n, d)
		buckets[key] = buckets[key] or {}
		table.insert(buckets[key], face)
	end
	for _, part in parts do
		local isPart = part:IsA("Part")
		local shape = if isPart then part.Shape else nil
		if
			part.Transparency >= 1
			or part:FindFirstChildOfClass("SpecialMesh")
			or shape == roblox.Enum.PartType.Ball
		then
			continue
		end
		local cf, s = part.CFrame, part.Size / 2
		local isRound = shape == roblox.Enum.PartType.Cylinder
		local axes = {
			{ cf.RightVector, s.X, cf.UpVector, s.Y, cf.LookVector, s.Z },
			{ cf.UpVector, s.Y, cf.RightVector, s.X, cf.LookVector, s.Z },
			{ cf.LookVector, s.Z, cf.RightVector, s.X, cf.UpVector, s.Y },
		}
		for i, a in axes do
			if i > 1 and (isRound or not isPart) then
				break -- 원기둥은 양 끝, 쐐기는 양 옆만 평평하게 본다
			end
			for _, sign in { -1, 1 } do
				local n = a[1] * sign
				addFace({
					part = part,
					n = n,
					c = cf.Position + n * a[2],
					u = a[3],
					hu = a[4],
					v = a[5],
					hv = a[6],
					round = isRound,
				})
			end
		end
		if isRound then
			local axis, p = cf.RightVector, cf.Position
			local cell = ("%d,%d"):format(math.floor(p.X / 8), math.floor(p.Z / 8))
			columns[cell] = columns[cell] or {}
			for _, other in columns[cell] do
				local o = other.CFrame.Position - p
				local along = math.abs(o:Dot(axis))
				local radius = math.abs(other.Size.Y - part.Size.Y) / 2
				if
					not sameLook(other, part)
					and not apart(other, part)
					and math.abs(other.CFrame.RightVector:Dot(axis)) > 0.9999
					and (o - axis * o:Dot(axis)).Magnitude < 0.05
					and radius < 0.07
					and along < s.X + other.Size.X / 2 - 0.05
				then
					table.insert(found, name(part) .. " ↔ " .. name(other) .. " (옆면)")
				end
			end
			table.insert(columns[cell], part)
		end
	end
	return found
end

return flickers
