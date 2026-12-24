-- BeachBuilder: 두 번째 맵 "햇살 해변"을 코드로 만든다.
--
-- 만든 결과
--   Workspace.Terrain                      해변 지형 (바다, 모래사장, 모래 언덕, 갯바위·물웅덩이, 개울, 데크 길, 잔디밭)
--   Workspace/Maps/SunnyBeach/Geometry/   부두, 망루, 모래성, 오두막, 매점, 개울 다리, 횃불, 야자수, 부표, 돛단배
--   Workspace/Maps/SunnyBeach/Geometry/Details/  꾸밈 (파라솔·조개·배구장·등대·갈매기 등) — BeachDetails
--   Workspace/Maps/SunnyBeach/Boundary/   보이지 않는 경계벽 + 땅을 따라가는 울타리 (바다 쪽은 벽만)
--   Workspace/Maps/SunnyBeach/StartLine/  출발선, 출발 위치 10개, 안전 지점
--   Workspace/Maps/SunnyBeach/ActiveLayout/  라운드마다 고른 소품 배치
--
-- 좌표 기준은 BeachLayout에 있다. 이미 같은 이름의 폴더가 Workspace에 있으면 만들지 않는다.

local CollectionService = game:GetService("CollectionService")

local BeachDetails = require(script.Parent.BeachDetails)
local BeachLayout = require(script.Parent.BeachLayout)
local NatureKit = require(script.Parent.NatureKit)
local MapBuilder = require(script.Parent.MapBuilder)
local TerrainBuilder = require(script.Parent.TerrainBuilder)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign

local BeachBuilder = {}

local O = BeachLayout.ORIGIN
local Z = BeachLayout.ZONES

local WOOD = Color3.fromRGB(170, 125, 80)

local function at(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

-- 땅 위 월드 위치
local function ground(x: number, z: number): Vector3
	return O + Vector3.new(x, BeachLayout.groundHeight(x, z), z)
end

-- 야자수: 휘어 오른 마디 줄기 + 늘어진 잎 7장(두 마디) + 코코넛
-- simple=true면 울타리 밖 야자수처럼 파트를 아낀 모양
local function palm(parent: Instance, name: string, pos: Vector3, scale: number, simple: boolean?)
	local model = Instance.new("Model")
	model.Name = name
	local bark = Color3.fromRGB(150, 110, 70)
	local seed = math.floor(math.abs(pos.X * 3 + pos.Z * 5)) % 360
	local lean = math.rad(seed)
	local leanDir = Vector3.new(math.cos(lean), 0, math.sin(lean))
	local top
	if simple then
		block(model, "Trunk", {
			Size = Vector3.new(1.4, 11, 1.4) * scale,
			CFrame = CFrame.new(pos + Vector3.new(0, 5.5 * scale, 0)) * CFrame.Angles(0, 0, math.rad(6)),
			Color = bark,
			Material = Enum.Material.Wood,
		})
		top = pos + Vector3.new(0, 11 * scale, 0)
	else
		-- 마디 4개, 위로 갈수록 기울고 가늘어진다
		local at = pos
		for i, w in { 1.5, 1.25, 1.02, 0.78 } do
			local bend = (i - 1) * 0.11
			local dir = (Vector3.new(0, 1, 0) + leanDir * bend).Unit
			local length = 3 * scale
			local nextAt = at + dir * length
			block(model, "Trunk" .. i, {
				Size = Vector3.new(w, w, length + 0.3) * Vector3.new(scale, scale, 1),
				CFrame = CFrame.lookAt((at + nextAt) / 2, nextAt),
				Color = if i % 2 == 0 then bark else bark:Lerp(Color3.fromRGB(120, 85, 55), 0.5),
				Material = Enum.Material.Wood,
			})
			at = nextAt
		end
		top = at
		for i = 1, 3 do
			local a = math.rad(i * 120 + seed)
			ball(model, "Coconut" .. i, {
				Size = Vector3.one * 0.9 * scale,
				CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 0.6, -0.6, math.sin(a) * 0.6) * scale),
				Color = Color3.fromRGB(110, 80, 45),
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	local leaves = if simple then 5 else 7
	for i = 1, leaves do
		local angle = math.rad(i * 360 / leaves + seed)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local green = if i % 2 == 0 then Color3.fromRGB(70, 160, 70) else Color3.fromRGB(60, 140, 60)
		if simple then
			block(model, "Leaf" .. i, {
				Size = Vector3.new(1, 0.3, 6) * scale,
				CFrame = CFrame.lookAt(top + dir * 2.6 * scale, top + Vector3.new(0, -1, 0) * scale + dir * 6 * scale),
				Color = green,
				Material = Enum.Material.Grass,
				CanCollide = false,
			})
		else
			-- 안쪽 마디는 위로 살짝, 바깥 마디는 아래로 늘어진다
			local a0 = top
			local a1 = top + (dir * 3.2 + Vector3.new(0, 0.9, 0)) * scale
			local a2 = a1 + (dir * 3.4 + Vector3.new(0, -2.2, 0)) * scale
			block(model, "Leaf" .. i, {
				Size = Vector3.new(1.5 * scale, 0.2, (a1 - a0).Magnitude + 0.2),
				CFrame = CFrame.lookAt((a0 + a1) / 2, a1),
				Color = green,
				Material = Enum.Material.Grass,
				CanCollide = false,
				CastShadow = i % 2 == 0,
			})
			block(model, "LeafTip" .. i, {
				Size = Vector3.new(1.1 * scale, 0.2, (a2 - a1).Magnitude + 0.2),
				CFrame = CFrame.lookAt((a1 + a2) / 2, a2),
				Color = green,
				Material = Enum.Material.Grass,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	model.Parent = parent
end

local function buildPier(geometry: Instance)
	local zone = folder(geometry, "Pier")
	local x = BeachLayout.PIER_X
	local south, north = BeachLayout.PIER_SOUTH_Z, BeachLayout.PIER_NORTH_Z
	local top = BeachLayout.PIER_DECK_TOP
	local width = BeachLayout.PIER_WIDTH
	local length = south - north
	block(zone, "Deck", {
		Size = Vector3.new(width, 0.8, length),
		CFrame = CFrame.new(at(x, top - 0.4, (south + north) / 2)),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	})
	-- 남쪽 경사로 (모래 → 데크). WedgePart는 +Z 쪽이 높아서 뒤집는다
	local rampLength = 10
	local g = BeachLayout.groundHeight(x, south + rampLength / 2)
	local bottom = g - 0.6
	make("WedgePart", zone, "Ramp", {
		Size = Vector3.new(width - 2, top - bottom, rampLength),
		CFrame = CFrame.new(at(x, bottom + (top - bottom) / 2, south + rampLength / 2)) * CFrame.Angles(0, math.pi, 0),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	})
	-- 기둥 (바다 밑까지)
	local z = south - 4
	while z > north do
		for _, side in { -1, 1 } do
			local floor = BeachLayout.groundHeight(x + side * (width / 2 - 0.7), z)
			local height = top - 0.4 - floor + 1 -- 데크 속에서 끝난다
			block(zone, "Leg", {
				Size = Vector3.new(1.2, height, 1.2),
				CFrame = CFrame.new(at(x + side * (width / 2 - 0.7), floor - 1 + height / 2, z)),
				Color = Color3.fromRGB(110, 80, 55),
				Material = Enum.Material.Wood,
			})
		end
		z -= 10
	end
	-- 난간 (경사로 쪽은 비움)
	for _, side in { -1, 1 } do
		block(zone, "Rail", {
			Size = Vector3.new(0.4, 0.4, length - 4),
			CFrame = CFrame.new(at(x + side * (width / 2 - 0.3), top + 2.6, (south + north) / 2 - 2)),
			Color = Color3.fromRGB(240, 240, 235),
			Material = Enum.Material.Wood,
		})
		local pz = south - 4
		while pz >= north do
			block(zone, "RailPost", {
				Size = Vector3.new(0.4, 2.6, 0.4),
				CFrame = CFrame.new(at(x + side * (width / 2 - 0.3), top + 1.3, pz)),
				Color = Color3.fromRGB(240, 240, 235),
				Material = Enum.Material.Wood,
			})
			pz -= 6
		end
	end
	block(zone, "RailEnd", {
		Size = Vector3.new(width, 0.4, 0.4),
		CFrame = CFrame.new(at(x, top + 2.6, north + 0.3)),
		Color = Color3.fromRGB(240, 240, 235),
		Material = Enum.Material.Wood,
	})
	-- 나무 상자, 낚싯대, 구명 튜브
	for i, crate in BeachLayout.PIER_CRATES do
		block(zone, "Crate" .. i, {
			Size = Vector3.new(3, 2.4, 3),
			CFrame = CFrame.new(at(x + crate.X, top + 1.2, crate.Z)) * CFrame.Angles(0, math.rad(i * 17), 0),
			Color = Color3.fromRGB(175, 130, 80),
			Material = Enum.Material.WoodPlanks,
		})
	end
	block(zone, "FishingRod", {
		Size = Vector3.new(0.15, 7, 0.15),
		CFrame = CFrame.new(at(x + 5, top + 3, north + 4)) * CFrame.Angles(math.rad(-40), 0, 0),
		Color = Color3.fromRGB(60, 60, 60),
		CanCollide = false,
	})
	disc(zone, "LifeRing", at(x - width / 2 - 0.1, top + 1.4, north + 10), 2.6, 0.5, {
		Color = Color3.fromRGB(255, 90, 60),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
end

local function buildDunes(geometry: Instance)
	local zone = folder(geometry, "Dunes")
	-- 모래 언덕 위 바닷가 풀 (부딪히지 않음)
	for i, dune in BeachLayout.DUNES do
		for j = 1, 6 do
			local a = math.rad(j * 60 + i * 23)
			local r = dune.radius * (0.25 + (j % 3) * 0.2)
			local x, z = dune.center.X + math.cos(a) * r, dune.center.Z + math.sin(a) * r
			if BeachLayout.pathDistance(x, z) > 4 and BeachLayout.creekDistance(x, z) > 12 then
				local base = ground(x, z)
				for k = 1, 4 do
					local ka = math.rad(k * 90 + j * 10)
					block(zone, ("Grass%d_%d_%d"):format(i, j, k), {
						Size = Vector3.new(0.2, 2.2 + (k % 2) * 0.6, 0.2),
						CFrame = CFrame.new(base + Vector3.new(math.cos(ka) * 0.6, 1, math.sin(ka) * 0.6))
							* CFrame.Angles(math.cos(ka) * 0.25, 0, math.sin(ka) * 0.25),
						Color = Color3.fromRGB(150, 175, 90),
						Material = Enum.Material.Grass,
						CanCollide = false,
						CastShadow = false,
					})
				end
			end
		end
	end
end

local function buildRockPool(geometry: Instance)
	local zone = folder(geometry, "RockPool")
	for i, pool in BeachLayout.POOLS do
		for k = 1, 3 do
			local a = math.rad(k * 120 + i * 40)
			local r = pool.radius + 1
			local p = ground(pool.center.X + math.cos(a) * r, pool.center.Z + math.sin(a) * r)
			local rock = ball(zone, ("Rock%d_%d"):format(i, k), {
				Size = Vector3.new(3.5 + k, 2.2, 3),
				CFrame = CFrame.new(p + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, a, 0.15),
				Color = Color3.fromRGB(110, 105, 100),
				Material = Enum.Material.Slate,
			})
			if NatureKit.on(BeachLayout.ID) then
				NatureKit.coverRock(rock, i + k)
			end
		end
	end
	-- 불가사리와 게
	local first = BeachLayout.POOLS[1]
	local water = BeachLayout.WATER_LEVEL
	block(zone, "Starfish", {
		Size = Vector3.new(1.2, 0.2, 1.2),
		CFrame = CFrame.new(at(first.center.X + 2, water - 0.6, first.center.Z + 1))
			* CFrame.Angles(0, math.rad(30), 0),
		Color = Color3.fromRGB(255, 140, 90),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local crabAt = ground(first.center.X - first.radius - 4, first.center.Z + 3) + Vector3.new(0, 0.4, 0)
	ball(zone, "Crab", {
		Size = Vector3.new(1.4, 0.7, 1),
		CFrame = CFrame.new(crabAt),
		Color = Color3.fromRGB(230, 80, 60),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
end

local function buildBridges(geometry: Instance)
	local bridges = folder(geometry, "Bridges")
	for _, bridge in BeachLayout.BRIDGES do
		H.buildBridge(bridges, O, bridge, BeachLayout.groundHeight)
	end
end

-- 야자수 숲의 매점 (줄무늬 차양)
local function buildKiosk(geometry: Instance)
	local zone = folder(geometry, "Palms")
	local k = BeachLayout.KIOSK
	local c = ground(k.X, k.Z)
	block(zone, "KioskBody", {
		Size = Vector3.new(8, 5, 6),
		CFrame = CFrame.new(c + Vector3.new(0, 2.5, 0)),
		Color = Color3.fromRGB(250, 245, 230),
		Material = Enum.Material.WoodPlanks,
	})
	block(zone, "Counter", {
		Size = Vector3.new(8.4, 0.4, 1.4),
		CFrame = CFrame.new(c + Vector3.new(0, 3.2, 3.6)),
		Color = Color3.fromRGB(170, 125, 80),
		Material = Enum.Material.Wood,
	})
	for i = 1, 4 do
		block(zone, "Awning" .. i, {
			Size = Vector3.new(2.2, 0.3, 4),
			CFrame = CFrame.new(c + Vector3.new(-3.3 + (i - 1) * 2.2, 6.4, 3.4)) * CFrame.Angles(math.rad(-18), 0, 0),
			Color = if i % 2 == 0 then Color3.fromRGB(240, 90, 90) else Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end
	for i, dx in { -5, 5 } do
		local t = c + Vector3.new(dx, 0, 9)
		disc(zone, "Table" .. i, t + Vector3.new(0, 2.6, 0), 3, 0.3, {
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.SmoothPlastic,
		})
		block(zone, "TableLeg" .. i, {
			Size = Vector3.new(0.3, 2.5, 0.3),
			CFrame = CFrame.new(t + Vector3.new(0, 1.25, 0)),
			Color = Color3.fromRGB(200, 200, 200),
			Material = Enum.Material.Metal,
		})
	end
end

-- 바다 장식: 수영 구역 부표, 멀리 돛단배
local function buildSea(geometry: Instance)
	local zone = folder(geometry, "Sea")
	local water = BeachLayout.WATER_LEVEL
	for i = 1, 9 do
		local x = -40 + (i - 1) * 25
		disc(zone, "Buoy" .. i, at(x, water + 0.3, -205), 1.6, 1.2, {
			Color = if i % 2 == 0 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 120, 40),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	local boat = Instance.new("Model")
	boat.Name = "Sailboat"
	local b = at(-60, water, -340)
	block(boat, "Hull", {
		Size = Vector3.new(6, 2.4, 18),
		CFrame = CFrame.new(b + Vector3.new(0, 0.6, 0)),
		Color = Color3.fromRGB(250, 250, 250),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
	})
	block(boat, "Mast", {
		Size = Vector3.new(0.6, 18, 0.6),
		CFrame = CFrame.new(b + Vector3.new(0, 10.5, -1)),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	make("WedgePart", boat, "Sail", {
		Size = Vector3.new(0.2, 15, 10),
		CFrame = CFrame.new(b + Vector3.new(0, 10, 4.5)),
		Color = Color3.fromRGB(255, 245, 225),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	boat.Parent = zone
end

local function buildLifeguard(geometry: Instance)
	local zone = folder(geometry, "Lifeguard")
	local c = ground(Z.Lifeguard.X, Z.Lifeguard.Z)
	local h = BeachLayout.TOWER_HALF
	local height = BeachLayout.TOWER_HEIGHT
	for i, offset in { Vector3.new(-h, 0, -h), Vector3.new(h, 0, -h), Vector3.new(-h, 0, h), Vector3.new(h, 0, h) } do
		block(zone, "Post" .. i, {
			Size = Vector3.new(1, height, 1),
			CFrame = CFrame.new(c + offset + Vector3.new(0, height / 2, 0)),
			Color = Color3.fromRGB(245, 245, 245),
			Material = Enum.Material.Wood,
		})
	end
	block(zone, "Platform", {
		Size = Vector3.new(h * 2 + 2, 1, h * 2 + 2),
		CFrame = CFrame.new(c + Vector3.new(0, height, 0)),
		Color = Color3.fromRGB(220, 60, 50),
		Material = Enum.Material.Wood,
	})
	block(zone, "Roof", {
		Size = Vector3.new(h * 2 + 3, 0.6, h * 2 + 3),
		CFrame = CFrame.new(c + Vector3.new(0, height + 6, 0)),
		Color = Color3.fromRGB(250, 250, 250),
		Material = Enum.Material.Fabric,
	})
	-- 남쪽 사다리
	make("TrussPart", zone, "Ladder", {
		Size = Vector3.new(2, height, 2),
		CFrame = CFrame.new(c + Vector3.new(-2.5, height / 2, h + 1)),
		Color = Color3.fromRGB(245, 245, 245),
	})
	-- 구명 부표 (모래 위에 눕힘)
	disc(zone, "Buoy", c + Vector3.new(8, 0.4, 0), 3, 0.8, {
		Color = Color3.fromRGB(255, 90, 60),
		Material = Enum.Material.SmoothPlastic,
	})
	local board = block(zone, "Board", {
		Size = Vector3.new(6, 2, 0.3),
		CFrame = CFrame.new(c + Vector3.new(0, height + 2.5, h + 1.2)),
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.SmoothPlastic,
	})
	sign(board, "Map.SunnyBeach", "Sunny Beach")
end

local function buildSandcastles(geometry: Instance)
	local zone = folder(geometry, "Sandcastles")
	local c = ground(Z.Sandcastles.X, Z.Sandcastles.Z)
	for i, offset in BeachLayout.CASTLES do
		local p = ground(Z.Sandcastles.X + offset.X, Z.Sandcastles.Z + offset.Z)
		local castle = Instance.new("Model")
		castle.Name = "Castle" .. i
		block(castle, "Base", {
			Size = Vector3.new(4, 2, 4),
			CFrame = CFrame.new(p + Vector3.new(0, 1, 0)),
			Color = Color3.fromRGB(225, 195, 135),
			Material = Enum.Material.Sand,
		})
		block(castle, "Tower", {
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.new(p + Vector3.new(0, 3, 0)),
			Color = Color3.fromRGB(225, 195, 135),
			Material = Enum.Material.Sand,
		})
		block(castle, "Flag", {
			Size = Vector3.new(0.1, 0.8, 1),
			CFrame = CFrame.new(p + Vector3.new(0, 4.6, 0.5)),
			Color = Color3.fromRGB(255, 80 + i * 30, 80),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		castle.Parent = zone
	end
	-- 마당 가운데 꽂힌 삽
	block(zone, "Shovel", {
		Size = Vector3.new(0.3, 3, 0.3),
		CFrame = CFrame.new(c + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.rad(15), 0, 0),
		Color = Color3.fromRGB(255, 200, 40),
		Material = Enum.Material.SmoothPlastic,
	})
end

local function buildHuts(geometry: Instance)
	local zone = folder(geometry, "Huts")
	local c = ground(Z.Huts.X, Z.Huts.Z)
	local colors = {
		Color3.fromRGB(240, 110, 110),
		Color3.fromRGB(110, 180, 240),
		Color3.fromRGB(250, 210, 90),
		Color3.fromRGB(130, 210, 140),
	}
	local size = BeachLayout.HUT_SIZE
	for i, offset in BeachLayout.HUTS do
		local p = c + offset
		local hut = Instance.new("Model")
		hut.Name = "Hut" .. i
		block(hut, "Walls", {
			Size = Vector3.new(size.X - 3, size.Y - 2, size.Z - 2),
			CFrame = CFrame.new(p + Vector3.new(0, (size.Y - 2) / 2, 0)),
			Color = colors[i],
			Material = Enum.Material.WoodPlanks,
		})
		block(hut, "Roof", {
			Size = Vector3.new(size.X - 2, 1, size.Z),
			CFrame = CFrame.new(p + Vector3.new(0, size.Y - 1.5, 0)),
			Color = Color3.fromRGB(250, 250, 245),
			Material = Enum.Material.Wood,
		})
		block(hut, "Door", {
			Size = Vector3.new(2.4, 5, 0.2),
			CFrame = CFrame.new(p + Vector3.new(0, 2.5, (size.Z - 2) / 2 + 0.1)),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Wood,
		})
		hut.Parent = zone
	end
end

-- 밤에만 켜지는 횃불 (태그 "NightLight")
local function buildTorches(geometry: Instance)
	local torches = folder(geometry, "Torches")
	for i, spot in BeachLayout.lampSpots() do
		local p = ground(spot.X, spot.Z)
		local torch = Instance.new("Model")
		torch.Name = "Torch" .. i
		block(torch, "Pole", {
			Size = Vector3.new(0.5, 7, 0.5),
			CFrame = CFrame.new(p + Vector3.new(0, 3.5, 0)),
			Color = Color3.fromRGB(130, 95, 60),
			Material = Enum.Material.Wood,
		})
		local flame = ball(torch, "Flame", {
			Size = Vector3.new(1.2, 1.6, 1.2),
			CFrame = CFrame.new(p + Vector3.new(0, 7.6, 0)),
			Color = Color3.fromRGB(255, 170, 60),
			Material = Enum.Material.Neon,
		})
		local light = Instance.new("PointLight")
		light.Range = 28
		light.Brightness = 1.6
		light.Color = Color3.fromRGB(255, 190, 120)
		light.Shadows = false
		light.Enabled = false
		light.Parent = flame
		CollectionService:AddTag(light, "NightLight")
		torch.Parent = torches
	end
end

local function buildPalms(geometry: Instance)
	local palms = folder(geometry, "Palms")
	local plant = if NatureKit.on(BeachLayout.ID) then NatureKit.palm else palm
	for i, t in BeachLayout.sceneryTrees() do
		plant(palms, "Palm" .. i, ground(t.position.X, t.position.Z) - Vector3.new(0, 0.3, 0), t.scale, not t.inside)
	end
end

BeachBuilder.palm = palm

function BeachBuilder.build(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild(BeachLayout.ID)
	if existing and H.isOutdated(existing, BeachLayout.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Folder
	end
	local beach = Instance.new("Folder")
	beach.Name = BeachLayout.ID
	beach:SetAttribute(H.BUILT_ATTRIBUTE, true)
	beach:SetAttribute("MapVersion", BeachLayout.VERSION)

	TerrainBuilder.clear(BeachLayout)
	TerrainBuilder.build(BeachLayout) -- 바다, 모래사장, 모래 언덕, 갯바위, 개울, 데크 길

	local geometry = folder(beach, "Geometry")
	buildPier(geometry)
	buildLifeguard(geometry)
	buildDunes(geometry)
	buildSandcastles(geometry)
	buildHuts(geometry)
	buildRockPool(geometry)
	buildBridges(geometry)
	buildKiosk(geometry)
	buildSea(geometry)
	buildTorches(geometry)
	buildPalms(geometry)
	BeachDetails.build(geometry, H) -- 파라솔·조개·배구장·등대·갈매기 등 꾸밈 (Geometry/Details)

	H.buildBoundary(
		folder(beach, "Boundary"),
		O,
		BeachLayout.HALF_SIZE,
		Color3.fromRGB(225, 205, 165),
		Enum.Material.Wood,
		{ groundHeight = BeachLayout.groundHeight, isWater = BeachLayout.isWater, skipFence = { North = true } }
	)
	H.buildStartLine(beach, O, BeachLayout.START_LINE_Z, {
		postColor = Color3.fromRGB(110, 190, 230),
		postMaterial = Enum.Material.Wood,
		bannerColor = Color3.fromRGB(255, 225, 120),
	})
	folder(beach, "ActiveLayout")

	beach.Parent = maps
	return beach
end

return BeachBuilder
