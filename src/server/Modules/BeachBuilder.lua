-- BeachBuilder: 두 번째 맵 "햇살 해변"의 기본 골격(임시 지형)을 코드로 만든다.
--
-- 만든 결과
--   Workspace/Maps/SunnyBeach/Geometry/   모래밭, 바다, 데크 길, 부두, 망루, 모래 언덕, 모래성, 오두막, 갯바위, 횃불
--   Workspace/Maps/SunnyBeach/Boundary/   보이지 않는 경계벽 + 낮은 울타리
--   Workspace/Maps/SunnyBeach/StartLine/  출발선, 출발 위치 10개, 안전 지점
--   Workspace/Maps/SunnyBeach/ActiveLayout/  라운드마다 고른 소품 배치
--
-- 좌표 기준은 BeachLayout에 있다. 이미 같은 이름의 폴더가 Workspace에 있으면 만들지 않는다.

local CollectionService = game:GetService("CollectionService")

local BeachLayout = require(script.Parent.BeachLayout)
local MapBuilder = require(script.Parent.MapBuilder)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign

local BeachBuilder = {}

local O = BeachLayout.ORIGIN
local Z = BeachLayout.ZONES

local SAND = Color3.fromRGB(238, 214, 160)
local WOOD = Color3.fromRGB(170, 125, 80)

local function at(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function palm(parent: Instance, name: string, pos: Vector3, scale: number)
	local model = Instance.new("Model")
	model.Name = name
	block(model, "Trunk", {
		Size = Vector3.new(1.4, 11, 1.4) * scale,
		CFrame = CFrame.new(pos + Vector3.new(0, 5.5 * scale, 0)) * CFrame.Angles(0, 0, math.rad(6)),
		Color = Color3.fromRGB(150, 110, 70),
		Material = Enum.Material.Wood,
	})
	for i = 1, 5 do
		local angle = math.rad(i * 72)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		block(model, "Leaf" .. i, {
			Size = Vector3.new(1, 0.3, 6) * scale,
			CFrame = CFrame.lookAt(
				pos + Vector3.new(0, 11 * scale, 0) + dir * 2.6 * scale,
				pos + Vector3.new(0, 10 * scale, 0) + dir * 6 * scale
			),
			Color = Color3.fromRGB(70, 160, 70),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
	end
	model.Parent = parent
end

local function buildGround(geometry: Instance)
	local half = BeachLayout.HALF_SIZE
	block(geometry, "Ground", {
		Size = Vector3.new(half * 2, 4, half * 2),
		CFrame = CFrame.new(at(0, -2, 0)),
		Color = SAND,
		Material = Enum.Material.Sand,
	})
	-- 바깥 모래 (울타리 밖 장식이 떠 있지 않게)
	block(geometry, "OuterGround", {
		Size = Vector3.new(half * 2 + 60, 4, half * 2 + 60),
		CFrame = CFrame.new(at(0, -2.2, 0)),
		Color = Color3.fromRGB(228, 204, 150),
		Material = Enum.Material.Sand,
		CanQuery = false,
	})
	-- 북쪽 너머 바다 (경계 밖이라 들어갈 수 없음)
	block(geometry, "Sea", {
		Size = Vector3.new(half * 2 + 200, 1, 180),
		CFrame = CFrame.new(at(0, -0.3, -half - 90)),
		Color = Color3.fromRGB(60, 150, 210),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.1,
		Reflectance = 0.15,
		CanCollide = false,
		CanQuery = false,
	})
	-- 파도선
	block(geometry, "Foam", {
		Size = Vector3.new(half * 2, 0.2, 4),
		CFrame = CFrame.new(at(0, 0.05, -half + 4)),
		Color = Color3.fromRGB(245, 250, 255),
		Material = Enum.Material.SmoothPlastic,
		CanQuery = false,
	})
	-- 나무 데크 길: 남북, 동서
	local deck = { Color = WOOD, Material = Enum.Material.WoodPlanks }
	deck.Size = Vector3.new(8, 1, 250)
	deck.CFrame = CFrame.new(at(0, -0.4, 0))
	block(geometry, "BoardwalkNorthSouth", table.clone(deck))
	deck.Size = Vector3.new(220, 1, 8)
	deck.CFrame = CFrame.new(at(0, -0.39, 0))
	block(geometry, "BoardwalkEastWest", table.clone(deck))
end

local function buildPier(geometry: Instance)
	local zone = folder(geometry, "Pier")
	local c = O + Z.Pier
	local top = BeachLayout.PIER_DECK_TOP
	local size = BeachLayout.PIER_DECK_SIZE
	block(zone, "Deck", {
		Size = size,
		CFrame = CFrame.new(c + Vector3.new(0, top - size.Y / 2, 0)),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	})
	for i, leg in BeachLayout.PIER_LEG_OFFSETS do
		block(zone, "Leg" .. i, {
			Size = Vector3.new(1.2, top + 1, 1.2),
			CFrame = CFrame.new(c + leg + Vector3.new(0, (top - 1) / 2, 0)),
			Color = Color3.fromRGB(120, 85, 55),
			Material = Enum.Material.Wood,
		})
	end
	-- 남쪽 끝 계단 2칸
	for i = 1, 2 do
		block(zone, "Step" .. i, {
			Size = Vector3.new(8, top * i / 3, 2),
			CFrame = CFrame.new(c + Vector3.new(0, top * i / 6, size.Z / 2 + 5 - i * 2)),
			Color = WOOD,
			Material = Enum.Material.WoodPlanks,
		})
	end
	-- 난간
	for _, dx in { -size.X / 2 + 0.3, size.X / 2 - 0.3 } do
		block(zone, "Rail", {
			Size = Vector3.new(0.4, 1.2, size.Z - 6),
			CFrame = CFrame.new(c + Vector3.new(dx, top + 0.6, -3)),
			Color = Color3.fromRGB(240, 240, 235),
			Material = Enum.Material.Wood,
		})
	end
end

local function buildLifeguard(geometry: Instance)
	local zone = folder(geometry, "Lifeguard")
	local c = O + Z.Lifeguard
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

local function buildDunes(geometry: Instance)
	local zone = folder(geometry, "Dunes")
	for i, dune in BeachLayout.DUNES do
		ball(zone, "Dune" .. i, {
			Size = Vector3.one * dune.radius * 2,
			CFrame = CFrame.new(O + dune.center + Vector3.new(0, dune.centerY, 0)),
			Color = Color3.fromRGB(232, 206, 150),
			Material = Enum.Material.Sand,
		})
		-- 언덕 꼭대기 풀
		for j = 1, 3 do
			local angle = math.rad(j * 120 + i * 30)
			local top = dune.centerY + dune.radius
			block(zone, ("Grass%d_%d"):format(i, j), {
				Size = Vector3.new(0.3, 2, 0.3),
				CFrame = CFrame.new(O + dune.center + Vector3.new(math.cos(angle) * 2, top + 0.6, math.sin(angle) * 2)),
				Color = Color3.fromRGB(120, 170, 80),
				Material = Enum.Material.Grass,
				CanCollide = false,
			})
		end
	end
end

local function buildSandcastles(geometry: Instance)
	local zone = folder(geometry, "Sandcastles")
	local c = O + Z.Sandcastles
	for i, offset in BeachLayout.CASTLES do
		local p = c + offset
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
	local c = O + Z.Huts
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

local function buildRockPool(geometry: Instance)
	local zone = folder(geometry, "RockPool")
	local c = O + Z.RockPool
	disc(zone, "Water", c + Vector3.new(0, 0.15, 0), BeachLayout.POOL_DIAMETER, 0.5, {
		Color = Color3.fromRGB(70, 170, 200),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.15,
	})
	for i = 1, 8 do
		local angle = math.rad(i * 45 + 22)
		local r = BeachLayout.POOL_ROCK_RADIUS
		ball(zone, "Rock" .. i, {
			Size = Vector3.new(4 + (i % 3), 3 + (i % 2), 4),
			CFrame = CFrame.new(c + Vector3.new(math.cos(angle) * r, 0.8, math.sin(angle) * r)),
			Color = Color3.fromRGB(120, 115, 110),
			Material = Enum.Material.Slate,
		})
	end
	-- 불가사리
	block(zone, "Starfish", {
		Size = Vector3.new(1.2, 0.2, 1.2),
		CFrame = CFrame.new(c + Vector3.new(3, 0.45, 2)) * CFrame.Angles(0, math.rad(30), 0),
		Color = Color3.fromRGB(255, 140, 90),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
end

-- 밤에만 켜지는 횃불 (태그 "NightLight")
local function buildTorches(geometry: Instance)
	local torches = folder(geometry, "Torches")
	for i, spot in BeachLayout.lampSpots() do
		local p = O + spot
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

local function buildOuterPalms(geometry: Instance)
	local palms = folder(geometry, "OuterPalms")
	local half = BeachLayout.HALF_SIZE
	local n = 0
	for d = -half + 10, half - 10, 30 do
		for _, spot in { Vector3.new(-half - 10, 0, d), Vector3.new(half + 10, 0, d) } do
			n += 1
			palm(palms, "OuterPalm" .. n, O + spot, 1 + (n % 3) * 0.15)
		end
	end
end

BeachBuilder.palm = palm

function BeachBuilder.build(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild(BeachLayout.ID)
	if existing then
		return existing :: Folder
	end
	local beach = Instance.new("Folder")
	beach.Name = BeachLayout.ID
	beach:SetAttribute(H.BUILT_ATTRIBUTE, true)

	local geometry = folder(beach, "Geometry")
	buildGround(geometry)
	buildPier(geometry)
	buildLifeguard(geometry)
	buildDunes(geometry)
	buildSandcastles(geometry)
	buildHuts(geometry)
	buildRockPool(geometry)
	buildTorches(geometry)
	buildOuterPalms(geometry)

	H.buildBoundary(
		folder(beach, "Boundary"),
		O,
		BeachLayout.HALF_SIZE,
		Color3.fromRGB(200, 170, 120),
		Enum.Material.WoodPlanks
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
