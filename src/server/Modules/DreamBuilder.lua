-- DreamBuilder: 세 번째 맵 "꿈나라 놀이공원"을 코드로 만든다 (기획서 v1.9, 4.3절)
--
-- 만든 결과
--   Workspace.Terrain                        잔디밭, 벽돌 큰길, 보도블록 광장, 오리배 호수, 뒤쪽 언덕
--   Workspace/Maps/DreamLand/Geometry/       정문, 깃발 줄, 분수, 회전목마, 동화 성, 대관람차, 롤러코스터,
--                                            커피잔, 먹거리 광장, 호수(선착장·오리배), 울타리 미로, 가로등, 나무, 꽃밭
--   Workspace/Maps/DreamLand/Boundary/       보이지 않는 경계벽 + 울타리
--   Workspace/Maps/DreamLand/StartLine/      출발선, 출발 위치 10개, 안전 지점
--   Workspace/Maps/DreamLand/ActiveLayout/   라운드마다 고른 소품 배치
--
-- 대관람차·회전목마·커피잔·롤러코스터 기차는 태그 "PlayRide" + 속성 AlwaysOn 모델이다.
-- 서버에서는 가만히 있고, 각 클라이언트(LobbyController)가 돌린다. 움직이는 파트는 부딪히지 않는다.
-- 좌표 기준은 DreamLayout에 있다. 이미 같은 이름의 폴더가 Workspace에 있으면 만들지 않는다.

local CollectionService = game:GetService("CollectionService")

local DreamLayout = require(script.Parent.DreamLayout)
local MapBuilder = require(script.Parent.MapBuilder)
local TerrainBuilder = require(script.Parent.TerrainBuilder)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign

local DreamBuilder = {}

local O = DreamLayout.ORIGIN
local Z = DreamLayout.ZONES

local WHITE = Color3.fromRGB(250, 250, 245)
local WOOD = Color3.fromRGB(165, 118, 75)
local PASTELS = {
	Color3.fromRGB(255, 120, 140),
	Color3.fromRGB(255, 200, 80),
	Color3.fromRGB(110, 200, 240),
	Color3.fromRGB(150, 220, 120),
	Color3.fromRGB(190, 140, 240),
	Color3.fromRGB(255, 160, 90),
}

local function at(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

-- 땅 위 월드 위치
local function ground(x: number, z: number): Vector3
	return O + Vector3.new(x, DreamLayout.groundHeight(x, z), z)
end

-- 두 점을 잇는 막대 (월드 좌표)
local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, thickness: number, props)
	local length = (b - a).Magnitude
	props.Size = Vector3.new(thickness, thickness, length)
	props.CFrame = CFrame.lookAt((a + b) / 2, b)
	return block(parent, name, props)
end

-- 원뿔 지붕: 점점 작아지는 원판을 쌓는다
local function cone(
	parent: Instance,
	name: string,
	base: Vector3,
	radius: number,
	height: number,
	color: Color3,
	solid: boolean?
)
	local collide = solid ~= false
	local steps = 6
	for i = 0, steps - 1 do
		local t = i / steps
		disc(
			parent,
			name .. i,
			base + Vector3.new(0, height * t + height / steps / 2, 0),
			radius * 2 * (1 - t),
			height / steps,
			{
				Color = color,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = collide,
			}
		)
	end
	ball(parent, name .. "Tip", {
		Size = Vector3.one * math.max(0.6, radius * 0.25),
		CFrame = CFrame.new(base + Vector3.new(0, height + 0.2, 0)),
		Color = Color3.fromRGB(255, 215, 70),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = collide,
	})
end

local function nightLight(parent: Instance, range: number, color: Color3)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = 1.4
	light.Color = color
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	CollectionService:AddTag(light, "NightLight")
	return light
end

-- 늘 움직이는 놀이기구 모델 (LobbyController가 돌린다)
local function rideModel(parent: Instance, name: string, kind: string, pivot: CFrame, attrs: { [string]: any }?)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("RideKind", kind)
	model:SetAttribute("AlwaysOn", true)
	for k, value in attrs or {} do
		model:SetAttribute(k, value)
	end
	block(model, "Pivot", {
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = pivot,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	local moving = Instance.new("Model")
	moving.Name = "Moving"
	moving.Parent = model
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	model.Parent = parent
	CollectionService:AddTag(model, "PlayRide")
	return model, moving
end

-- 움직이는 파트: 부딪히지 않고 그림자만
local function deco(props)
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return props
end

---------------------------------------------------------------------------
-- 정문, 매표소, 풍선 수레, 큰길 깃발 줄
---------------------------------------------------------------------------
local function buildEntrance(geometry: Instance)
	local zone = folder(geometry, "Entrance")
	local z = 160
	for i, side in { -1, 1 } do
		local x = side * 11
		local base = ground(x, z)
		block(zone, "Pillar" .. i, {
			Size = Vector3.new(3, 16, 3),
			CFrame = CFrame.new(base + Vector3.new(0, 8, 0)),
			Color = Color3.fromRGB(240, 110, 130),
			Material = Enum.Material.SmoothPlastic,
		})
		for k = 1, 3 do
			block(zone, ("Stripe%d_%d"):format(i, k), {
				Size = Vector3.new(3.3, 0.8, 3.3),
				CFrame = CFrame.new(base + Vector3.new(0, 2 + k * 4, 0)),
				Color = WHITE,
				Material = Enum.Material.SmoothPlastic,
			})
		end
		cone(zone, "PillarRoof" .. i, base + Vector3.new(0, 16, 0), 2.6, 5, Color3.fromRGB(110, 170, 240))
		-- 매표소
		local booth = ground(side * 30, z - 2)
		block(zone, "Booth" .. i, {
			Size = Vector3.new(7, 6, 5),
			CFrame = CFrame.new(booth + Vector3.new(0, 3, 0)),
			Color = Color3.fromRGB(255, 225, 140),
			Material = Enum.Material.WoodPlanks,
		})
		block(zone, "BoothWindow" .. i, {
			Size = Vector3.new(4, 2.2, 0.2),
			CFrame = CFrame.new(booth + Vector3.new(0, 3.6, 2.55)),
			Color = Color3.fromRGB(170, 220, 240),
			Material = Enum.Material.Glass,
			Transparency = 0.3,
		})
		for k = 1, 4 do
			block(zone, ("BoothAwning%d_%d"):format(i, k), {
				Size = Vector3.new(1.9, 0.25, 2.6),
				CFrame = CFrame.new(booth + Vector3.new(-2.85 + (k - 1) * 1.9, 6.2, 3.3))
					* CFrame.Angles(math.rad(-20), 0, 0),
				Color = if k % 2 == 0 then Color3.fromRGB(240, 90, 110) else WHITE,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		cone(zone, "BoothRoof" .. i, booth + Vector3.new(0, 6, 0), 4.4, 3, Color3.fromRGB(240, 90, 110))
	end
	local arch = block(zone, "Arch", {
		Size = Vector3.new(24.6, 4, 1.4),
		CFrame = CFrame.new(ground(0, z) + Vector3.new(0, 15, 0)),
		Color = Color3.fromRGB(255, 235, 170),
		Material = Enum.Material.SmoothPlastic,
	})
	sign(arch, "Map.DreamLand", "Dream Land")
	-- 아치 위 별 장식과 전구
	for k = -5, 5 do
		local bulb = ball(zone, "ArchBulb" .. (k + 6), {
			Size = Vector3.new(0.6, 0.6, 0.6),
			CFrame = CFrame.new(ground(0, z) + Vector3.new(k * 2.2, 17.3, 0.8)),
			Color = PASTELS[(k + 6) % #PASTELS + 1],
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		if k == 0 then
			nightLight(bulb, 24, Color3.fromRGB(255, 220, 160))
		end
	end
	-- 풍선 수레
	local cart = ground(16, 138)
	block(zone, "BalloonCart", {
		Size = Vector3.new(4, 2.4, 2.6),
		CFrame = CFrame.new(cart + Vector3.new(0, 1.8, 0)),
		Color = Color3.fromRGB(110, 190, 240),
		Material = Enum.Material.SmoothPlastic,
	})
	for i, dx in { -1.4, 1.4 } do
		disc(zone, "CartWheel" .. i, cart + Vector3.new(dx, 0.7, 1.4), 1.4, 0.3, {
			Color = Color3.fromRGB(60, 60, 65),
			Material = Enum.Material.SmoothPlastic,
		}).CFrame =
			CFrame.new(cart + Vector3.new(dx, 0.7, 1.4))
	end
	for i = 1, 9 do
		local a = math.rad(i * 40)
		local top = cart + Vector3.new(math.cos(a) * 1.6, 8 + (i % 3) * 0.9, math.sin(a) * 1.3)
		beam(zone, "String" .. i, cart + Vector3.new(0, 3, 0), top, 0.05, {
			Color = WHITE,
			CanCollide = false,
			CastShadow = false,
		})
		ball(zone, "Balloon" .. i, {
			Size = Vector3.new(1.4, 1.7, 1.4),
			CFrame = CFrame.new(top + Vector3.new(0, 0.8, 0)),
			Color = PASTELS[i % #PASTELS + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
end

local function buildBunting(geometry: Instance)
	local zone = folder(geometry, "Bunting")
	for i, z in DreamLayout.BUNTING_Z do
		local a, b = ground(-8, z) + Vector3.new(0, 10, 0), ground(8, z) + Vector3.new(0, 10, 0)
		for j, p in { a, b } do
			block(zone, ("Pole%d_%d"):format(i, j), {
				Size = Vector3.new(0.5, 10, 0.5),
				CFrame = CFrame.new(p - Vector3.new(0, 5, 0)),
				Color = WHITE,
				Material = Enum.Material.Metal,
			})
		end
		beam(zone, "Line" .. i, a, b, 0.08, { Color = WHITE, CanCollide = false, CastShadow = false })
		for k = 1, 7 do
			local p = a:Lerp(b, k / 8) - Vector3.new(0, 0.9 + 0.5 * math.sin(math.pi * k / 8), 0)
			make("WedgePart", zone, ("Flag%d_%d"):format(i, k), {
				Size = Vector3.new(0.1, 1.6, 1.2),
				CFrame = CFrame.new(p) * CFrame.Angles(math.rad(180), math.rad(90), 0),
				Color = PASTELS[(i + k) % #PASTELS + 1],
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
end

---------------------------------------------------------------------------
-- 분수
---------------------------------------------------------------------------
local function buildFountain(geometry: Instance)
	local zone = folder(geometry, "Fountain")
	local f = DreamLayout.FOUNTAIN
	local c = ground(f.X, f.Z)
	local r = DreamLayout.FOUNTAIN_RADIUS
	local n = 16
	for i = 1, n do
		local a = math.rad(i * 360 / n)
		local p = c + Vector3.new(math.cos(a) * r, 0.7, math.sin(a) * r)
		block(zone, "Rim" .. i, {
			Size = Vector3.new(1.2, 1.4, 2 * math.pi * r / n + 0.3),
			CFrame = CFrame.new(p) * CFrame.Angles(0, -a, 0),
			Color = Color3.fromRGB(225, 220, 210),
			Material = Enum.Material.Marble,
		})
	end
	disc(zone, "Water", c + Vector3.new(0, 0.9, 0), r * 2 - 0.6, 0.3, {
		Color = Color3.fromRGB(90, 170, 220),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false,
	})
	disc(
		zone,
		"Tier1",
		c + Vector3.new(0, 2.6, 0),
		2,
		3.4,
		{ Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble }
	)
	disc(
		zone,
		"Bowl",
		c + Vector3.new(0, 4.4, 0),
		6,
		0.6,
		{ Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble }
	)
	disc(
		zone,
		"Tier2",
		c + Vector3.new(0, 5.6, 0),
		1.2,
		2.2,
		{ Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble }
	)
	disc(
		zone,
		"BowlTop",
		c + Vector3.new(0, 6.8, 0),
		3,
		0.4,
		{ Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble }
	)
	for i = 1, 3 do
		disc(
			zone,
			"Spray" .. i,
			c + Vector3.new(0, 7 + i * 0.9, 0),
			1.6 - i * 0.35,
			1.8,
			deco({
				Color = Color3.fromRGB(200, 235, 255),
				Material = Enum.Material.Glass,
				Transparency = 0.45,
			})
		)
	end
	-- 물줄기가 떨어지는 커튼
	disc(
		zone,
		"Fall",
		c + Vector3.new(0, 2.6, 0),
		5.6,
		3.2,
		deco({
			Color = Color3.fromRGB(200, 235, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.75,
		})
	)
	-- 둘레 꽃밭
	for i = 1, 24 do
		local a = math.rad(i * 15 + 7)
		local rr = r + 2 + (i % 2) * 0.8
		ball(zone, "Flower" .. i, {
			Size = Vector3.new(0.9, 0.7, 0.9),
			CFrame = CFrame.new(ground(f.X + math.cos(a) * rr, f.Z + math.sin(a) * rr) + Vector3.new(0, 0.35, 0)),
			Color = PASTELS[i % #PASTELS + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
end

---------------------------------------------------------------------------
-- 회전목마
---------------------------------------------------------------------------
local function horse(parent: Instance, name: string, cf: CFrame, color: Color3, bob: number)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Bob", bob)
	local mane = Color3.fromRGB(250, 235, 200)
	block(
		model,
		"Body",
		deco({ Size = Vector3.new(1.1, 1.2, 2.6), CFrame = cf, Color = color, Material = Enum.Material.SmoothPlastic })
	)
	block(
		model,
		"Neck",
		deco({
			Size = Vector3.new(0.8, 1.6, 0.8),
			CFrame = cf * CFrame.new(0, 0.9, -1.2) * CFrame.Angles(math.rad(-25), 0, 0),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	block(
		model,
		"Head",
		deco({
			Size = Vector3.new(0.75, 0.75, 1.4),
			CFrame = cf * CFrame.new(0, 1.7, -1.8),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	block(
		model,
		"Mane",
		deco({
			Size = Vector3.new(0.3, 1.8, 0.5),
			CFrame = cf * CFrame.new(0, 1.1, -0.9) * CFrame.Angles(math.rad(-25), 0, 0),
			Color = mane,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	block(
		model,
		"Tail",
		deco({
			Size = Vector3.new(0.3, 1.2, 0.4),
			CFrame = cf * CFrame.new(0, -0.1, 1.4) * CFrame.Angles(math.rad(30), 0, 0),
			Color = mane,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	block(
		model,
		"Saddle",
		deco({
			Size = Vector3.new(1.2, 0.25, 1),
			CFrame = cf * CFrame.new(0, 0.7, 0),
			Color = Color3.fromRGB(220, 60, 70),
			Material = Enum.Material.Fabric,
		})
	)
	for i, o in
		{
			Vector3.new(-0.35, -1, -0.9),
			Vector3.new(0.35, -1, -0.9),
			Vector3.new(-0.35, -1, 0.9),
			Vector3.new(0.35, -1, 0.9),
		}
	do
		block(
			model,
			"Leg" .. i,
			deco({
				Size = Vector3.new(0.3, 1.3, 0.3),
				CFrame = cf * CFrame.new(o) * CFrame.Angles(math.rad(if o.Z < 0 then -30 else 30), 0, 0),
				Color = color,
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
	block(
		model,
		"Pole",
		deco({
			Size = Vector3.new(0.25, 7.2, 0.25),
			CFrame = cf * CFrame.new(0, 1.6, 0),
			Color = Color3.fromRGB(255, 215, 90),
			Material = Enum.Material.Metal,
		})
	)
	model.Parent = parent
end

local function buildCarousel(geometry: Instance)
	local zone = folder(geometry, "Carousel")
	local c = ground(Z.Carousel.X, Z.Carousel.Z)
	local r = DreamLayout.CAROUSEL_RADIUS
	disc(zone, "Base", c + Vector3.new(0, 0.6, 0), r * 2, 1.2, {
		Color = Color3.fromRGB(240, 225, 200),
		Material = Enum.Material.Marble,
	})
	disc(zone, "BaseTrim", c + Vector3.new(0, 0.9, 0), r * 2 + 0.4, 0.3, {
		Color = Color3.fromRGB(220, 70, 90),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local _, moving =
		rideModel(zone, "CarouselRide", "Carousel", CFrame.new(c + Vector3.new(0, 1.2, 0)), { Speed = 0.35 })
	disc(
		moving,
		"Floor",
		c + Vector3.new(0, 1.3, 0),
		r * 2 - 1.2,
		0.2,
		deco({
			Color = Color3.fromRGB(200, 140, 90),
			Material = Enum.Material.WoodPlanks,
		})
	)
	disc(
		moving,
		"CenterPole",
		c + Vector3.new(0, 6.5, 0),
		3.6,
		10.6,
		deco({
			Color = Color3.fromRGB(255, 230, 150),
			Material = Enum.Material.SmoothPlastic,
		})
	)
	for k = 1, 8 do
		local a = math.rad(k * 45)
		block(
			moving,
			"Mirror" .. k,
			deco({
				Size = Vector3.new(1.2, 2, 0.1),
				CFrame = CFrame.lookAt(
					c + Vector3.new(math.cos(a) * 1.85, 7, math.sin(a) * 1.85),
					c + Vector3.new(0, 7, 0)
				),
				Color = Color3.fromRGB(200, 230, 255),
				Material = Enum.Material.Glass,
				Reflectance = 0.4,
			})
		)
	end
	disc(
		moving,
		"Ceiling",
		c + Vector3.new(0, 11.9, 0),
		r * 2 + 1,
		0.6,
		deco({
			Color = Color3.fromRGB(255, 240, 220),
			Material = Enum.Material.SmoothPlastic,
		})
	)
	-- 줄무늬 지붕 (부채꼴 판을 비스듬히)
	local n = 16
	for k = 1, n do
		local a = math.rad(k * 360 / n)
		local mid = c + Vector3.new(math.cos(a) * r * 0.5, 14, math.sin(a) * r * 0.5)
		block(
			moving,
			"Roof" .. k,
			deco({
				Size = Vector3.new(2 * math.pi * r / n * 0.62, 0.4, r + 2),
				CFrame = CFrame.lookAt(mid, c + Vector3.new(0, 14, 0)) * CFrame.Angles(math.rad(22), 0, 0),
				Color = if k % 2 == 0 then Color3.fromRGB(235, 80, 100) else WHITE,
				Material = Enum.Material.SmoothPlastic,
			})
		)
		-- 처마 장식과 전구
		local eave = c + Vector3.new(math.cos(a) * (r + 0.6), 11.4, math.sin(a) * (r + 0.6))
		block(
			moving,
			"Valance" .. k,
			deco({
				Size = Vector3.new(2 * math.pi * r / n + 0.2, 1.2, 0.2),
				CFrame = CFrame.lookAt(eave, c + Vector3.new(0, 11.4, 0)),
				Color = if k % 2 == 0 then WHITE else Color3.fromRGB(255, 200, 80),
				Material = Enum.Material.SmoothPlastic,
			})
		)
		ball(
			moving,
			"Bulb" .. k,
			deco({
				Size = Vector3.new(0.45, 0.45, 0.45),
				CFrame = CFrame.new(eave - Vector3.new(0, 0.85, 0)),
				Color = Color3.fromRGB(255, 240, 180),
				Material = Enum.Material.Neon,
			})
		)
	end
	cone(moving, "Top", c + Vector3.new(0, 17, 0), 2.2, 3, Color3.fromRGB(235, 80, 100), false)
	block(
		moving,
		"Flag",
		deco({
			Size = Vector3.new(0.1, 1, 1.6),
			CFrame = CFrame.new(c + Vector3.new(0, 21, 0.8)),
			Color = Color3.fromRGB(255, 200, 80),
			Material = Enum.Material.Fabric,
		})
	)
	-- 말 12마리 (바깥 8, 안쪽 4)
	local i = 0
	for _, ring in { { radius = r - 2.2, count = 8 }, { radius = r - 6, count = 4 } } do
		for k = 1, ring.count do
			i += 1
			local a = math.rad(k * 360 / ring.count + ring.radius * 7)
			local p = c + Vector3.new(math.cos(a) * ring.radius, 4.2, math.sin(a) * ring.radius)
			local forward = Vector3.new(-math.sin(a), 0, math.cos(a))
			horse(moving, "Horse" .. i, CFrame.lookAt(p, p + forward), PASTELS[i % #PASTELS + 1], i * 1.3)
		end
	end
	local light = ball(zone, "Glow", {
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = CFrame.new(c + Vector3.new(0, 10.5, 0)),
		Transparency = 1,
		CanCollide = false,
	})
	nightLight(light, 34, Color3.fromRGB(255, 210, 150))
	-- 둘레 낮은 울타리 (길 쪽 남·북은 입구)
	for k = 1, 20 do
		local a = math.rad(k * 18 + 9)
		if math.abs(math.cos(a)) < 0.3 then
			continue
		end
		local p = c + Vector3.new(math.cos(a) * (r + 2), 0, math.sin(a) * (r + 2))
		block(zone, "Rail" .. k, {
			Size = Vector3.new(4.4, 0.3, 0.3),
			CFrame = CFrame.lookAt(p + Vector3.new(0, 2.2, 0), c + Vector3.new(0, 2.2, 0))
				* CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(255, 215, 90),
			Material = Enum.Material.Metal,
		})
		block(zone, "RailPost" .. k, {
			Size = Vector3.new(0.3, 2.3, 0.3),
			CFrame = CFrame.new(p + Vector3.new(0, 1.15, 0)),
			Color = Color3.fromRGB(255, 215, 90),
			Material = Enum.Material.Metal,
		})
	end
end

---------------------------------------------------------------------------
-- 동화 성
---------------------------------------------------------------------------
local function buildCastle(geometry: Instance)
	local zone = folder(geometry, "Castle")
	local c = ground(Z.Castle.X, Z.Castle.Z)
	local size = DreamLayout.CASTLE_SIZE
	local wall = Color3.fromRGB(245, 225, 235)
	local roof = Color3.fromRGB(120, 140, 235)
	block(zone, "Keep", {
		Size = size,
		CFrame = CFrame.new(c + Vector3.new(0, size.Y / 2, 0)),
		Color = wall,
		Material = Enum.Material.Plaster,
	})
	-- 성가퀴
	local front = size.Z / 2
	for k = 0, 9 do
		local x = -size.X / 2 + 2 + k * (size.X - 4) / 9
		for _, side in { -1, 1 } do
			block(zone, ("Merlon%d_%d"):format(k, side), {
				Size = Vector3.new(2, 1.6, 1.2),
				CFrame = CFrame.new(c + Vector3.new(x, size.Y + 0.8, side * (front - 0.6))),
				Color = wall,
				Material = Enum.Material.Plaster,
			})
		end
	end
	-- 가운데 큰 탑
	disc(
		zone,
		"CenterTower",
		c + Vector3.new(0, size.Y + 6, -2),
		9,
		12,
		{ Color = wall, Material = Enum.Material.Plaster }
	)
	cone(zone, "CenterRoof", c + Vector3.new(0, size.Y + 12, -2), 5.6, 10, roof)
	block(zone, "CenterFlag", {
		Size = Vector3.new(0.1, 1.4, 2.4),
		CFrame = CFrame.new(c + Vector3.new(0, size.Y + 24, -0.7)),
		Color = Color3.fromRGB(255, 120, 150),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	block(zone, "CenterFlagPole", {
		Size = Vector3.new(0.2, 3, 0.2),
		CFrame = CFrame.new(c + Vector3.new(0, size.Y + 23, -2)),
		Color = Color3.fromRGB(255, 215, 70),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	-- 모서리 탑 4개
	local tr = DreamLayout.CASTLE_TOWER_RADIUS
	for i, o in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local p = c + Vector3.new(o.X * size.X / 2, 0, o.Z * size.Z / 2)
		local h = 22 + (i % 2) * 3
		disc(
			zone,
			"Tower" .. i,
			p + Vector3.new(0, h / 2, 0),
			tr * 2,
			h,
			{ Color = wall, Material = Enum.Material.Plaster }
		)
		disc(zone, "TowerBand" .. i, p + Vector3.new(0, h - 0.75, 0), tr * 2 + 0.6, 1.2, {
			Color = Color3.fromRGB(255, 215, 120),
			Material = Enum.Material.SmoothPlastic,
		})
		cone(
			zone,
			"TowerRoof" .. i,
			p + Vector3.new(0, h, 0),
			tr + 0.8,
			9,
			if i % 2 == 0 then Color3.fromRGB(240, 120, 160) else roof
		)
		-- 탑 창문 (바깥쪽)
		for w = 1, 2 do
			local face = Vector3.new(o.X, 0, o.Z).Unit
			local wp = p + face * (tr - 0.1) + Vector3.new(0, 8 + w * 5, 0)
			block(zone, ("TowerWindow%d_%d"):format(i, w), {
				Size = Vector3.new(1.4, 2.4, 0.3),
				CFrame = CFrame.lookAt(wp, wp + face),
				Color = Color3.fromRGB(120, 170, 230),
				Material = Enum.Material.Glass,
			})
		end
	end
	-- 정문: 아치 모양 문과 문틀
	local gate = c + Vector3.new(0, 0, front + 0.1)
	block(zone, "Door", {
		Size = Vector3.new(7, 9, 0.4),
		CFrame = CFrame.new(gate + Vector3.new(0, 4.5, 0)),
		Color = Color3.fromRGB(140, 90, 55),
		Material = Enum.Material.WoodPlanks,
	})
	disc(zone, "DoorArch", gate + Vector3.new(0, 9, 0), 7, 0.4, {
		Color = Color3.fromRGB(140, 90, 55),
		Material = Enum.Material.WoodPlanks,
	}).CFrame = CFrame.new(
		gate + Vector3.new(0, 9, 0)
	) * CFrame.Angles(0, math.rad(90), 0)
	for _, side in { -1, 1 } do
		block(zone, "GateFrame" .. side, {
			Size = Vector3.new(1.2, 12, 0.8),
			CFrame = CFrame.new(gate + Vector3.new(side * 4.1, 6, 0.2)),
			Color = Color3.fromRGB(255, 215, 120),
			Material = Enum.Material.SmoothPlastic,
		})
		-- 깃발 현수막
		local banner = gate + Vector3.new(side * 11, 10.15, 0.2)
		block(zone, "Banner" .. side, {
			Size = Vector3.new(3, 6, 0.2),
			CFrame = CFrame.new(banner),
			Color = Color3.fromRGB(235, 80, 110),
			Material = Enum.Material.Fabric,
		})
		make("WedgePart", zone, "BannerTip" .. side, {
			Size = Vector3.new(3, 1.2, 0.2),
			CFrame = CFrame.new(banner - Vector3.new(0, 3.6, 0)) * CFrame.Angles(0, math.rad(90), math.rad(180)),
			Color = Color3.fromRGB(235, 80, 110),
			Material = Enum.Material.Fabric,
		})
		-- 창문
		for w = 1, 2 do
			block(zone, ("Window%d_%d"):format(side, w), {
				Size = Vector3.new(1.8, 3, 0.3),
				CFrame = CFrame.new(c + Vector3.new(side * (6 + w * 5), 11.5, front + 0.1)),
				Color = Color3.fromRGB(120, 170, 230),
				Material = Enum.Material.Glass,
			})
		end
		-- 꽃 화단
		block(zone, "FlowerBed" .. side, {
			Size = Vector3.new(10, 0.8, 2.4),
			CFrame = CFrame.new(c + Vector3.new(side * 12, 0.4, front + 2)),
			Color = Color3.fromRGB(180, 130, 90),
			Material = Enum.Material.Brick,
		})
		for k = 1, 8 do
			ball(zone, ("BedFlower%d_%d"):format(side, k), {
				Size = Vector3.new(0.9, 0.8, 0.9),
				CFrame = CFrame.new(c + Vector3.new(side * 12 - 4.4 + k * 1.1, 1.1, front + 2 + (k % 2 - 0.5) * 0.8)),
				Color = PASTELS[(k + side) % #PASTELS + 1],
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
		end
	end
	local lamp = ball(zone, "GateLight", {
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(gate + Vector3.new(0, 11, 1)),
		Color = Color3.fromRGB(255, 230, 160),
		Material = Enum.Material.Neon,
	})
	nightLight(lamp, 36, Color3.fromRGB(255, 210, 160))
end

---------------------------------------------------------------------------
-- 대관람차
---------------------------------------------------------------------------
local function buildWheel(geometry: Instance)
	local zone = folder(geometry, "FerrisWheel")
	local W = DreamLayout.WHEEL
	local c = ground(Z.FerrisWheel.X, Z.FerrisWheel.Z)
	local axle = c + Vector3.new(0, W.axleHeight, 0)
	local steel = Color3.fromRGB(245, 245, 250)
	-- 받침 다리 (A자, 앞뒤 2쌍)
	for _, side in { -1, 1 } do
		local top = axle + Vector3.new(0, 0, side * (W.halfDepth + 1.2))
		for _, dx in { -15, 15 } do
			beam(zone, "Leg", c + Vector3.new(dx, 0, side * (W.halfDepth + 4)), top, 1.4, {
				Color = steel,
				Material = Enum.Material.Metal,
			})
		end
		beam(
			zone,
			"LegBrace",
			c + Vector3.new(-9, 14, side * (W.halfDepth + 2.7)),
			c + Vector3.new(9, 14, side * (W.halfDepth + 2.7)),
			0.8,
			{
				Color = steel,
				Material = Enum.Material.Metal,
			}
		)
	end
	block(zone, "Axle", {
		Size = Vector3.new(1.6, 1.6, W.halfDepth * 2 + 3),
		CFrame = CFrame.new(axle),
		Color = Color3.fromRGB(200, 200, 210),
		Material = Enum.Material.Metal,
	})
	-- 타는 곳 발판과 계단
	local deck = ground(-130, -108.5)
	block(zone, "Platform", {
		Size = Vector3.new(16, 1.2, 8),
		CFrame = CFrame.new(deck + Vector3.new(0, 0.6, 0)),
		Color = Color3.fromRGB(110, 170, 230),
		Material = Enum.Material.SmoothPlastic,
	})
	-- 매표소
	local booth = ground(-112, -104)
	block(zone, "Booth", {
		Size = Vector3.new(5, 5.5, 4),
		CFrame = CFrame.new(booth + Vector3.new(0, 2.75, 0)),
		Color = Color3.fromRGB(255, 225, 140),
		Material = Enum.Material.WoodPlanks,
	})
	cone(zone, "BoothRoof", booth + Vector3.new(0, 5.5, 0), 3.4, 2.5, Color3.fromRGB(110, 170, 230))

	local _, moving = rideModel(zone, "WheelRide", "Wheel", CFrame.new(axle), { Speed = 0.1, DrawDistance = 420 })
	-- 바퀴 테 (앞뒤 2겹) + 바퀴살 + 전구
	local n = 24
	for _, side in { -1, 1 } do
		local dz = side * W.halfDepth
		for k = 1, n do
			local a1, a2 = math.rad(k * 360 / n), math.rad((k + 1) * 360 / n)
			local p1 = axle + Vector3.new(math.cos(a1) * W.radius, math.sin(a1) * W.radius, dz)
			local p2 = axle + Vector3.new(math.cos(a2) * W.radius, math.sin(a2) * W.radius, dz)
			beam(moving, "Rim", p1, p2, 0.7, deco({ Color = steel, Material = Enum.Material.Metal }))
			if k % 2 == 0 then
				beam(
					moving,
					"Spoke",
					axle + Vector3.new(0, 0, dz),
					p1,
					0.35,
					deco({
						Color = steel,
						Material = Enum.Material.Metal,
					})
				)
			end
			ball(
				moving,
				"Bulb",
				deco({
					Size = Vector3.new(0.6, 0.6, 0.6),
					CFrame = CFrame.new(p1 + Vector3.new(0, 0, side * 0.5)),
					Color = PASTELS[k % #PASTELS + 1],
					Material = Enum.Material.Neon,
				})
			)
		end
	end
	-- 안쪽 장식 링
	for k = 1, 12 do
		local a1, a2 = math.rad(k * 30), math.rad((k + 1) * 30)
		local r = W.radius * 0.45
		beam(
			moving,
			"InnerRing",
			axle + Vector3.new(math.cos(a1) * r, math.sin(a1) * r, 0),
			axle + Vector3.new(math.cos(a2) * r, math.sin(a2) * r, 0),
			0.5,
			deco({
				Color = Color3.fromRGB(255, 120, 150),
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
	disc(
		moving,
		"Hub",
		axle,
		4,
		W.halfDepth * 2 + 0.6,
		deco({
			Color = Color3.fromRGB(255, 200, 80),
			Material = Enum.Material.SmoothPlastic,
		})
	).CFrame = CFrame.new(
		axle
	) * CFrame.Angles(0, math.rad(90), 0)
	-- 곤돌라 (매달린 점 = 테와 같은 반지름)
	for g = 1, W.gondolas do
		local a = math.rad(g * 360 / W.gondolas + 15)
		local hang = axle + Vector3.new(math.cos(a) * W.radius, math.sin(a) * W.radius, 0)
		local cab = Instance.new("Model")
		cab.Name = "Gondola" .. g
		local color = PASTELS[g % #PASTELS + 1]
		block(
			cab,
			"Hanger",
			deco({
				Size = Vector3.new(0.4, 0.4, W.halfDepth * 2),
				CFrame = CFrame.new(hang),
				Color = steel,
				Material = Enum.Material.Metal,
			})
		)
		block(
			cab,
			"Arm",
			deco({
				Size = Vector3.new(0.3, 1.6, 0.3),
				CFrame = CFrame.new(hang - Vector3.new(0, 0.8, 0)),
				Color = steel,
				Material = Enum.Material.Metal,
			})
		)
		disc(
			cab,
			"Roof",
			hang - Vector3.new(0, 1.7, 0),
			3.6,
			0.5,
			deco({ Color = color, Material = Enum.Material.SmoothPlastic })
		)
		disc(
			cab,
			"Cabin",
			hang - Vector3.new(0, 3.4, 0),
			3.2,
			2.9,
			deco({
				Color = Color3.fromRGB(200, 230, 250),
				Material = Enum.Material.Glass,
				Transparency = 0.4,
			})
		)
		disc(
			cab,
			"Floor",
			hang - Vector3.new(0, 5, 0),
			3.6,
			0.6,
			deco({ Color = color, Material = Enum.Material.SmoothPlastic })
		)
		cab.Parent = moving
	end
	local glow =
		ball(zone, "Glow", { Size = Vector3.one, CFrame = CFrame.new(axle), Transparency = 1, CanCollide = false })
	nightLight(glow, 60, Color3.fromRGB(255, 200, 220))
end

---------------------------------------------------------------------------
-- 롤러코스터
---------------------------------------------------------------------------
local function buildCoaster(geometry: Instance)
	local zone = folder(geometry, "Coaster")
	local path = DreamLayout.coasterPath()
	local n = #path
	local red = Color3.fromRGB(230, 70, 80)
	local support = Color3.fromRGB(250, 250, 250)
	local function world(p: Vector3): Vector3
		return O + p -- 트랙 아래 땅은 높이 0 (평평하게 다짐)
	end
	for i = 1, n do
		local a, b = world(path[i]), world(path[i % n + 1])
		local dir = (b - a).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X).Unit
		for _, s in { -1, 1 } do
			beam(zone, "Rail", a + side * s * 1.1, b + side * s * 1.1, 0.35, {
				Color = red,
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
		end
		block(zone, "Tie", {
			Size = Vector3.new(2.8, 0.25, 0.5),
			CFrame = CFrame.lookAt(a - Vector3.new(0, 0.3, 0), a - Vector3.new(0, 0.3, 0) + dir),
			Color = Color3.fromRGB(80, 80, 90),
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		beam(zone, "Spine", a - Vector3.new(0, 0.7, 0), b - Vector3.new(0, 0.7, 0), 0.6, {
			Color = red,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		-- 기둥: 트랙 점 4개마다, 높은 곳에는 엇갈린 버팀대
		if i % 4 == 1 and a.Y - O.Y > 3 then
			local h = a.Y - O.Y - 0.9
			local foot = Vector3.new(a.X, O.Y, a.Z)
			block(zone, "Support", {
				Size = Vector3.new(0.9, h, 0.9),
				CFrame = CFrame.new(foot + Vector3.new(0, h / 2, 0)),
				Color = support,
				Material = Enum.Material.Metal,
			})
			disc(zone, "Footing", foot + Vector3.new(0, 0.2, 0), 2, 0.4, {
				Color = Color3.fromRGB(190, 190, 185),
				Material = Enum.Material.Concrete,
			})
			if h > 12 then
				for _, s in { -1, 1 } do
					beam(zone, "Brace", foot + side * s * 3.5, foot + Vector3.new(0, h * 0.7, 0), 0.4, {
						Color = support,
						Material = Enum.Material.Metal,
						CanCollide = false,
					})
				end
			end
		end
	end
	-- 타는 곳 (지붕 있는 정거장)
	local st = DreamLayout.COASTER_STATION
	local sc = ground(st.center.X, st.center.Z)
	block(zone, "StationDeck", {
		Size = Vector3.new(st.length, st.top, st.depth),
		CFrame = CFrame.new(sc + Vector3.new(0, st.top / 2, 0)),
		Color = Color3.fromRGB(200, 200, 195),
		Material = Enum.Material.Concrete,
	})
	for k = 0, 4 do
		local x = -st.length / 2 + 1 + k * (st.length - 2) / 4
		for _, dz in { -1, 1 } do
			block(zone, "StationPost", {
				Size = Vector3.new(0.6, 9, 0.6),
				CFrame = CFrame.new(sc + Vector3.new(x, 4.5, dz * 6.5 - 3)),
				Color = Color3.fromRGB(255, 200, 80),
				Material = Enum.Material.Metal,
			})
		end
	end
	block(zone, "StationRoof", {
		Size = Vector3.new(st.length + 2, 0.6, 16),
		CFrame = CFrame.new(sc + Vector3.new(0, 9.2, -3)),
		Color = Color3.fromRGB(230, 70, 80),
		Material = Enum.Material.SmoothPlastic,
	})
	local board = block(zone, "StationSign", {
		Size = Vector3.new(12, 2.4, 0.3),
		CFrame = CFrame.new(sc + Vector3.new(0, 10.8, 4.6)),
		Color = WHITE,
		Material = Enum.Material.SmoothPlastic,
	})
	sign(board, "Hint.Zone.Coaster", "Roller Coaster")
	for k = 1, 8 do
		local bulb = ball(zone, "StationBulb" .. k, {
			Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = CFrame.new(sc + Vector3.new(-st.length / 2 + k * st.length / 9, 8.6, 4.8)),
			Color = Color3.fromRGB(255, 235, 170),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		if k == 4 then
			nightLight(bulb, 30, Color3.fromRGB(255, 220, 170))
		end
	end

	-- 기차 (차량 4칸, 트랙을 따라 달린다)
	local pathText = {}
	local topY = -math.huge
	for _, p in path do
		local w = world(p)
		table.insert(pathText, ("%.2f,%.2f,%.2f"):format(w.X, w.Y, w.Z))
		topY = math.max(topY, w.Y)
	end
	local _, moving = rideModel(zone, "CoasterTrain", "Train", CFrame.new(world(path[1])), {
		Path = table.concat(pathText, ";"),
		TopY = topY,
		DrawDistance = 300,
	})
	local first = world(path[1])
	local base = CFrame.lookAt(first, world(path[2]))
	for k = 1, 4 do
		local car = Instance.new("Model")
		car.Name = "Car" .. k
		car:SetAttribute("Gap", (k - 1) * 4.6)
		local anchor = block(
			car,
			"Anchor",
			deco({
				Size = Vector3.new(0.2, 0.2, 0.2),
				CFrame = base,
				Transparency = 1,
			})
		)
		car.PrimaryPart = anchor
		local color = if k == 1 then Color3.fromRGB(255, 200, 60) else PASTELS[k % #PASTELS + 1]
		block(
			car,
			"Body",
			deco({
				Size = Vector3.new(2.8, 1.3, 4),
				CFrame = base * CFrame.new(0, 0.9, 0),
				Color = color,
				Material = Enum.Material.SmoothPlastic,
			})
		)
		block(
			car,
			"Seat",
			deco({
				Size = Vector3.new(2.4, 0.9, 0.5),
				CFrame = base * CFrame.new(0, 1.8, 1.2),
				Color = Color3.fromRGB(60, 60, 70),
				Material = Enum.Material.Fabric,
			})
		)
		block(
			car,
			"Bar",
			deco({
				Size = Vector3.new(2.6, 0.25, 0.25),
				CFrame = base * CFrame.new(0, 2.1, -0.6),
				Color = Color3.fromRGB(230, 230, 230),
				Material = Enum.Material.Metal,
			})
		)
		if k == 1 then
			make(
				"WedgePart",
				car,
				"Nose",
				deco({
					Size = Vector3.new(2.8, 1.3, 1.6),
					CFrame = base * CFrame.new(0, 0.9, -2.8) * CFrame.Angles(0, math.rad(180), 0),
					Color = color,
					Material = Enum.Material.SmoothPlastic,
				})
			)
		end
		car.Parent = moving
	end
end

---------------------------------------------------------------------------
-- 커피잔
---------------------------------------------------------------------------
local function buildTeacups(geometry: Instance)
	local zone = folder(geometry, "Teacups")
	local c = ground(Z.Teacups.X, Z.Teacups.Z)
	local r = DreamLayout.TEACUPS_RADIUS
	disc(zone, "Base", c + Vector3.new(0, 0.4, 0), r * 2, 0.8, {
		Color = Color3.fromRGB(250, 235, 210),
		Material = Enum.Material.SmoothPlastic,
	})
	local _, moving = rideModel(zone, "TeacupRide", "Spinner", CFrame.new(c + Vector3.new(0, 0.8, 0)), { Speed = 0.3 })
	disc(
		moving,
		"Turntable",
		c + Vector3.new(0, 0.9, 0),
		r * 2 - 1.5,
		0.2,
		deco({
			Color = Color3.fromRGB(140, 200, 240),
			Material = Enum.Material.SmoothPlastic,
		})
	)
	-- 가운데 큰 찻주전자
	ball(
		moving,
		"Pot",
		deco({
			Size = Vector3.new(6, 5, 6),
			CFrame = CFrame.new(c + Vector3.new(0, 3.4, 0)),
			Color = WHITE,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	ball(
		moving,
		"PotLid",
		deco({
			Size = Vector3.new(2.6, 1.4, 2.6),
			CFrame = CFrame.new(c + Vector3.new(0, 6, 0)),
			Color = Color3.fromRGB(240, 120, 150),
			Material = Enum.Material.SmoothPlastic,
		})
	)
	beam(
		moving,
		"Spout",
		c + Vector3.new(2.4, 3, 0),
		c + Vector3.new(4.6, 5, 0),
		0.8,
		deco({
			Color = WHITE,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	for k = 1, 6 do
		local a = math.rad(k * 60)
		local p = c + Vector3.new(math.cos(a) * 9.5, 1, math.sin(a) * 9.5)
		local color = PASTELS[k % #PASTELS + 1]
		disc(
			moving,
			"Saucer" .. k,
			p + Vector3.new(0, 0.2, 0),
			6,
			0.3,
			deco({ Color = WHITE, Material = Enum.Material.SmoothPlastic })
		)
		disc(
			moving,
			"Cup" .. k,
			p + Vector3.new(0, 1.6, 0),
			4.6,
			2.6,
			deco({ Color = color, Material = Enum.Material.SmoothPlastic })
		)
		disc(
			moving,
			"CupRim" .. k,
			p + Vector3.new(0, 2.95, 0),
			4.9,
			0.25,
			deco({ Color = WHITE, Material = Enum.Material.SmoothPlastic })
		)
		disc(
			moving,
			"CupBottom" .. k,
			p + Vector3.new(0, 0.5, 0),
			3.6,
			0.5,
			deco({ Color = color, Material = Enum.Material.SmoothPlastic })
		)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		block(
			moving,
			"Handle" .. k,
			deco({
				Size = Vector3.new(0.4, 1.6, 1.2),
				CFrame = CFrame.lookAt(p + out * 2.6 + Vector3.new(0, 1.7, 0), p + out * 4 + Vector3.new(0, 1.7, 0)),
				Color = color,
				Material = Enum.Material.SmoothPlastic,
			})
		)
		for d = 1, 3 do
			local da = math.rad(d * 120 + k * 20)
			ball(
				moving,
				("Dot%d_%d"):format(k, d),
				deco({
					Size = Vector3.new(0.7, 0.7, 0.3),
					CFrame = CFrame.lookAt(
						p + Vector3.new(math.cos(da) * 2.3, 1.6, math.sin(da) * 2.3),
						p + Vector3.new(math.cos(da) * 4, 1.6, math.sin(da) * 4)
					),
					Color = WHITE,
					Material = Enum.Material.SmoothPlastic,
				})
			)
		end
	end
	-- 울타리 (서쪽 입구만 열림)
	local fr = DreamLayout.TEACUPS_FENCE
	local n = 28
	for k = 1, n do
		local a = math.rad((k - 0.5) * 360 / n)
		if math.cos(a) < -0.93 then
			continue
		end
		local p = c + Vector3.new(math.cos(a) * fr, 0, math.sin(a) * fr)
		block(zone, "Fence" .. k, {
			Size = Vector3.new(2 * math.pi * fr / n, 0.35, 0.3),
			CFrame = CFrame.lookAt(p + Vector3.new(0, 2.4, 0), c + Vector3.new(0, 2.4, 0))
				* CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Metal,
		})
		block(zone, "FencePost" .. k, {
			Size = Vector3.new(0.5, 2.3, 0.5),
			CFrame = CFrame.new(p + Vector3.new(0, 1.15, 0)),
			Color = Color3.fromRGB(240, 120, 150),
			Material = Enum.Material.Metal,
		})
	end
	local glow = ball(
		zone,
		"Glow",
		{ Size = Vector3.one, CFrame = CFrame.new(c + Vector3.new(0, 9, 0)), Transparency = 1, CanCollide = false }
	)
	nightLight(glow, 32, Color3.fromRGB(255, 220, 240))
end

---------------------------------------------------------------------------
-- 먹거리 광장
---------------------------------------------------------------------------
local function stallTopper(parent: Instance, i: number, top: Vector3)
	if i == 1 then
		-- 아이스크림 콘
		for k = 0, 4 do
			disc(parent, "Cone" .. k, top + Vector3.new(0, 0.5 + k * 0.6, 0), 0.6 + k * 0.5, 0.6, {
				Color = Color3.fromRGB(225, 170, 100),
				Material = Enum.Material.SmoothPlastic,
			})
		end
		ball(parent, "Scoop1", {
			Size = Vector3.one * 3.2,
			CFrame = CFrame.new(top + Vector3.new(0, 4.2, 0)),
			Color = Color3.fromRGB(255, 170, 190),
			Material = Enum.Material.SmoothPlastic,
		})
		ball(parent, "Scoop2", {
			Size = Vector3.one * 2.6,
			CFrame = CFrame.new(top + Vector3.new(0, 6.2, 0)),
			Color = Color3.fromRGB(150, 230, 170),
			Material = Enum.Material.SmoothPlastic,
		})
		ball(parent, "Cherry", {
			Size = Vector3.one * 0.8,
			CFrame = CFrame.new(top + Vector3.new(0, 7.7, 0)),
			Color = Color3.fromRGB(220, 40, 50),
			Material = Enum.Material.SmoothPlastic,
		})
	elseif i == 2 then
		-- 팝콘 통
		disc(
			parent,
			"Bucket",
			top + Vector3.new(0, 1.6, 0),
			3.2,
			3.2,
			{ Color = Color3.fromRGB(230, 60, 60), Material = Enum.Material.SmoothPlastic }
		)
		for k = 1, 4 do
			local a = math.rad(k * 90)
			block(parent, "BucketStripe" .. k, {
				Size = Vector3.new(0.6, 3.5, 0.2),
				CFrame = CFrame.lookAt(
					top + Vector3.new(math.cos(a) * 1.55, 1.6, math.sin(a) * 1.55),
					top + Vector3.new(math.cos(a) * 3, 1.6, math.sin(a) * 3)
				),
				Color = WHITE,
				Material = Enum.Material.SmoothPlastic,
			})
		end
		for k = 1, 7 do
			local a = math.rad(k * 51)
			ball(parent, "Pop" .. k, {
				Size = Vector3.one * 1.1,
				CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 0.8, 3.5 + (k % 3) * 0.3, math.sin(a) * 0.8)),
				Color = Color3.fromRGB(255, 245, 210),
				Material = Enum.Material.SmoothPlastic,
			})
		end
	else
		-- 솜사탕
		block(parent, "Stick", {
			Size = Vector3.new(0.3, 3, 0.3),
			CFrame = CFrame.new(top + Vector3.new(0, 1.5, 0)),
			Color = WHITE,
			Material = Enum.Material.Wood,
		})
		ball(parent, "Candy", {
			Size = Vector3.new(3.4, 3, 3.4),
			CFrame = CFrame.new(top + Vector3.new(0, 4, 0)),
			Color = Color3.fromRGB(255, 180, 220),
			Material = Enum.Material.Fabric,
		})
		ball(parent, "Candy2", {
			Size = Vector3.new(2.2, 2, 2.2),
			CFrame = CFrame.new(top + Vector3.new(0.8, 5, 0.4)),
			Color = Color3.fromRGB(190, 210, 255),
			Material = Enum.Material.Fabric,
		})
	end
end

local function buildFoodCourt(geometry: Instance)
	local zone = folder(geometry, "FoodCourt")
	local fc = Z.FoodCourt
	for i, offset in DreamLayout.STALLS do
		local p = ground(fc.X + offset.X, fc.Z + offset.Z)
		local stall = Instance.new("Model")
		stall.Name = "Stall" .. i
		local color = PASTELS[(i * 2) % #PASTELS + 1]
		block(stall, "Body", {
			Size = Vector3.new(9, 5, 6),
			CFrame = CFrame.new(p + Vector3.new(0, 2.5, -0.5)),
			Color = color,
			Material = Enum.Material.WoodPlanks,
		})
		block(stall, "Counter", {
			Size = Vector3.new(9.4, 0.4, 1.4),
			CFrame = CFrame.new(p + Vector3.new(0, 3.3, 3)),
			Color = WHITE,
			Material = Enum.Material.SmoothPlastic,
		})
		block(stall, "Window", {
			Size = Vector3.new(7, 2, 0.2),
			CFrame = CFrame.new(p + Vector3.new(0, 4.4, 2.55)),
			Color = Color3.fromRGB(60, 45, 40),
			Material = Enum.Material.SmoothPlastic,
		})
		for k = 1, 5 do
			block(stall, "Awning" .. k, {
				Size = Vector3.new(1.86, 0.25, 3.4),
				CFrame = CFrame.new(p + Vector3.new(-3.72 + (k - 1) * 1.86, 6, 3.6))
					* CFrame.Angles(math.rad(-18), 0, 0),
				Color = if k % 2 == 0 then WHITE else Color3.fromRGB(240, 90, 110),
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		block(stall, "Roof", {
			Size = Vector3.new(9.6, 0.6, 6.6),
			CFrame = CFrame.new(p + Vector3.new(0, 5.3, -0.5)),
			Color = WHITE,
			Material = Enum.Material.SmoothPlastic,
		})
		stallTopper(stall, i, p + Vector3.new(0, 5.6, -0.5))
		local bulb = ball(stall, "Bulb", {
			Size = Vector3.new(0.6, 0.6, 0.6),
			CFrame = CFrame.new(p + Vector3.new(0, 5.4, 4.6)),
			Color = Color3.fromRGB(255, 235, 170),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		nightLight(bulb, 22, Color3.fromRGB(255, 215, 160))
		stall.Parent = zone
	end
	-- 파라솔 탁자와 의자
	for i, t in DreamLayout.TABLES do
		local p = ground(fc.X + t.X, fc.Z + t.Z)
		local color = PASTELS[i % #PASTELS + 1]
		disc(
			zone,
			"Table" .. i,
			p + Vector3.new(0, 2.6, 0),
			3.6,
			0.25,
			{ Color = WHITE, Material = Enum.Material.SmoothPlastic }
		)
		block(zone, "TableLeg" .. i, {
			Size = Vector3.new(0.4, 2.5, 0.4),
			CFrame = CFrame.new(p + Vector3.new(0, 1.25, 0)),
			Color = Color3.fromRGB(180, 180, 185),
			Material = Enum.Material.Metal,
		})
		block(zone, "UmbrellaPole" .. i, {
			Size = Vector3.new(0.2, 6.5, 0.2),
			CFrame = CFrame.new(p + Vector3.new(0, 4.8, 0)),
			Color = WHITE,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		cone(zone, "Umbrella" .. i, p + Vector3.new(0, 7, 0), 3.4, 1.6, color)
		for k = 1, 3 do
			local a = math.rad(k * 120 + i * 30)
			disc(
				zone,
				("Stool%d_%d"):format(i, k),
				p + Vector3.new(math.cos(a) * 2.6, 1.3, math.sin(a) * 2.6),
				1.4,
				0.3,
				{
					Color = color,
					Material = Enum.Material.SmoothPlastic,
				}
			)
			block(zone, ("StoolLeg%d_%d"):format(i, k), {
				Size = Vector3.new(0.2, 1.2, 0.2),
				CFrame = CFrame.new(p + Vector3.new(math.cos(a) * 2.6, 0.6, math.sin(a) * 2.6)),
				Color = Color3.fromRGB(180, 180, 185),
				Material = Enum.Material.Metal,
			})
		end
	end
	-- 광장 둘레 전구 줄 (기둥 4개 사이)
	local corners =
		{ Vector3.new(-26, 0, -26), Vector3.new(26, 0, -26), Vector3.new(26, 0, 24), Vector3.new(-26, 0, 24) }
	for k, o in corners do
		local p = ground(fc.X + o.X, fc.Z + o.Z)
		block(zone, "LightPole" .. k, {
			Size = Vector3.new(0.5, 9, 0.5),
			CFrame = CFrame.new(p + Vector3.new(0, 4.5, 0)),
			Color = Color3.fromRGB(90, 90, 95),
			Material = Enum.Material.Metal,
		})
	end
	for k, o in corners do
		local nextO = corners[k % #corners + 1]
		local a, b =
			ground(fc.X + o.X, fc.Z + o.Z) + Vector3.new(0, 8.8, 0),
			ground(fc.X + nextO.X, fc.Z + nextO.Z) + Vector3.new(0, 8.8, 0)
		beam(
			zone,
			"Wire" .. k,
			a,
			b,
			0.06,
			{ Color = Color3.fromRGB(60, 60, 60), CanCollide = false, CastShadow = false }
		)
		for j = 1, 9 do
			ball(zone, ("WireBulb%d_%d"):format(k, j), {
				Size = Vector3.new(0.45, 0.55, 0.45),
				CFrame = CFrame.new(a:Lerp(b, j / 10) - Vector3.new(0, 0.6 * math.sin(math.pi * j / 10) + 0.3, 0)),
				Color = PASTELS[(j + k) % #PASTELS + 1],
				Material = Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
end

---------------------------------------------------------------------------
-- 오리배 호수
---------------------------------------------------------------------------
local function swanBoat(parent: Instance, name: string, p: Vector3, yaw: number, color: Color3)
	local model = Instance.new("Model")
	model.Name = name
	local base = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
	block(model, "Hull", {
		Size = Vector3.new(4, 1.4, 6),
		CFrame = base * CFrame.new(0, 0.4, 0),
		Color = WHITE,
		Material = Enum.Material.SmoothPlastic,
	})
	block(model, "Trim", {
		Size = Vector3.new(4.3, 0.5, 6.3),
		CFrame = base * CFrame.new(0, 1.0, 0),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
	})
	block(model, "Neck", {
		Size = Vector3.new(0.8, 3.4, 0.8),
		CFrame = base * CFrame.new(0, 2.4, -2.6) * CFrame.Angles(math.rad(15), 0, 0),
		Color = WHITE,
		Material = Enum.Material.SmoothPlastic,
	})
	ball(model, "Head", {
		Size = Vector3.new(1.3, 1.2, 1.6),
		CFrame = base * CFrame.new(0, 4.1, -3.1),
		Color = WHITE,
		Material = Enum.Material.SmoothPlastic,
	})
	block(model, "Beak", {
		Size = Vector3.new(0.4, 0.35, 0.8),
		CFrame = base * CFrame.new(0, 4.0, -4.1),
		Color = Color3.fromRGB(255, 160, 60),
		Material = Enum.Material.SmoothPlastic,
	})
	block(model, "Canopy", {
		Size = Vector3.new(3.6, 0.25, 3),
		CFrame = base * CFrame.new(0, 3.6, 0.8),
		Color = color,
		Material = Enum.Material.Fabric,
	})
	for _, s in { -1, 1 } do
		block(model, "CanopyPost", {
			Size = Vector3.new(0.2, 2.6, 0.2),
			CFrame = base * CFrame.new(s * 1.6, 2.3, 2.1),
			Color = WHITE,
			Material = Enum.Material.Metal,
		})
		block(model, "Wing", {
			Size = Vector3.new(0.3, 1.2, 3.4),
			CFrame = base * CFrame.new(s * 2.1, 1.3, 0.6) * CFrame.Angles(0, 0, math.rad(-s * 15)),
			Color = WHITE,
			Material = Enum.Material.SmoothPlastic,
		})
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	model.Parent = parent
end

local function buildLake(geometry: Instance)
	local zone = folder(geometry, "Lake")
	local water = DreamLayout.WATER_LEVEL
	local d = DreamLayout.DOCK
	local length = d.toX - d.fromX
	block(zone, "Dock", {
		Size = Vector3.new(length, 0.6, d.width),
		CFrame = CFrame.new(at((d.fromX + d.toX) / 2, d.deckTop - 0.3, d.z)),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	})
	local x = d.fromX + 4
	while x < d.toX do
		for _, s in { -1, 1 } do
			local floor = DreamLayout.groundHeight(x, d.z + s * (d.width / 2 - 0.4))
			local h = d.deckTop - 0.3 - floor + 1 -- 데크 속에서 끝난다
			block(zone, "Pile", {
				Size = Vector3.new(0.7, h, 0.7),
				CFrame = CFrame.new(at(x, floor - 1 + h / 2, d.z + s * (d.width / 2 - 0.5))),
				Color = Color3.fromRGB(110, 80, 55),
				Material = Enum.Material.Wood,
			})
		end
		x += 6
	end
	for _, s in { -1, 1 } do
		block(zone, "DockRail", {
			Size = Vector3.new(length - 6, 0.3, 0.3),
			CFrame = CFrame.new(at((d.fromX + d.toX) / 2 + 3, d.deckTop + 2.4, d.z + s * (d.width / 2 - 0.2))),
			Color = WHITE,
			Material = Enum.Material.Wood,
		})
	end
	-- 매표 간판
	local board = block(zone, "Board", {
		Size = Vector3.new(6, 2, 0.3),
		CFrame = CFrame.new(at(d.fromX - 1, 4.5, d.z - 4.2)) * CFrame.Angles(0, math.rad(90), 0),
		Color = WHITE,
		Material = Enum.Material.SmoothPlastic,
	})
	sign(board, "Hint.Zone.Lake", "Swan Boats")
	block(zone, "BoardPost", {
		Size = Vector3.new(0.4, 3.5, 0.4),
		CFrame = CFrame.new(at(d.fromX - 1, 1.75, d.z - 4.2)),
		Color = WOOD,
		Material = Enum.Material.Wood,
	})
	-- 오리배
	for i, p in DreamLayout.BOATS do
		swanBoat(zone, "SwanBoat" .. i, at(p.X, water - 0.3, p.Z), math.rad(i * 70), PASTELS[i % #PASTELS + 1])
	end
	-- 연잎과 연꽃
	for i = 1, 14 do
		local a = math.rad(i * 47)
		local rr = 0.55 + (i % 4) * 0.1
		local p = at(
			Z.Lake.X + math.cos(a) * DreamLayout.LAKE_RX * rr,
			water + 0.05,
			Z.Lake.Z + math.sin(a) * DreamLayout.LAKE_RZ * rr
		)
		disc(zone, "LilyPad" .. i, p, 2.2 + (i % 3) * 0.6, 0.1, {
			Color = Color3.fromRGB(80, 160, 80),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		if i % 3 == 0 then
			ball(zone, "Lotus" .. i, {
				Size = Vector3.new(0.8, 0.6, 0.8),
				CFrame = CFrame.new(p + Vector3.new(0.3, 0.3, 0)),
				Color = Color3.fromRGB(255, 170, 200),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
		end
	end
	-- 가운데 물줄기
	local jet = at(Z.Lake.X + 12, water, Z.Lake.Z - 2)
	for i = 1, 4 do
		disc(zone, "Jet" .. i, jet + Vector3.new(0, i * 2.2 - 1, 0), 2.2 - i * 0.4, 2.2, {
			Color = Color3.fromRGB(210, 240, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.45,
			CanCollide = false,
		})
	end
end

---------------------------------------------------------------------------
-- 울타리 미로
---------------------------------------------------------------------------
local function buildMaze(geometry: Instance)
	local zone = folder(geometry, "Maze")
	local maze = DreamLayout.maze()
	local h = DreamLayout.MAZE_HEDGE_HEIGHT
	for i, w in maze.walls do
		local a, b = ground(w.a.X, w.a.Z), ground(w.b.X, w.b.Z)
		local mid = (a + b) / 2
		local length = (b - a).Magnitude + 1.6
		block(zone, "Hedge" .. i, {
			Size = Vector3.new(1.6, h, length),
			CFrame = CFrame.lookAt(mid + Vector3.new(0, h / 2, 0), mid + Vector3.new(b.X - a.X, h / 2, b.Z - a.Z)),
			Color = Color3.fromRGB(65, 130, 60),
			Material = Enum.Material.Grass,
		})
	end
	-- 입구·출구 아치
	for name, p in { Entry = maze.entry, Exit = maze.exit } do
		local g = ground(p.X, p.Z)
		for _, s in { -1, 1 } do
			block(zone, name .. "Post", {
				Size = Vector3.new(0.5, h + 2, 0.5),
				CFrame = CFrame.new(g + Vector3.new(0, (h + 2) / 2, s * 3.1)),
				Color = WHITE,
				Material = Enum.Material.Wood,
			})
		end
		block(zone, name .. "Top", {
			Size = Vector3.new(0.6, 0.6, 6.7),
			CFrame = CFrame.new(g + Vector3.new(0, h + 2, 0)),
			Color = WHITE,
			Material = Enum.Material.Wood,
		})
		for k = 1, 5 do
			ball(zone, name .. "Rose" .. k, {
				Size = Vector3.new(0.7, 0.7, 0.7),
				CFrame = CFrame.new(g + Vector3.new(0.2, h + 2.3, -3 + k * 1.2)),
				Color = Color3.fromRGB(240, 80, 110),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
		end
	end
	-- 가운데 작은 조각상 (가운데 칸)
	local mid = maze.cellCenter(3, 3)
	local g = ground(mid.X, mid.Z)
	disc(
		zone,
		"Plinth",
		g + Vector3.new(0, 0.6, 0),
		2.2,
		1.2,
		{ Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble }
	)
	ball(zone, "Topiary", {
		Size = Vector3.new(2.2, 2.6, 2.2),
		CFrame = CFrame.new(g + Vector3.new(0, 2.5, 0)),
		Color = Color3.fromRGB(80, 150, 70),
		Material = Enum.Material.Grass,
	})
end

---------------------------------------------------------------------------
-- 회전그네, 기념품 가게, 길가 벤치
---------------------------------------------------------------------------
local function buildSwingRide(geometry: Instance)
	local zone = folder(geometry, "SwingRide")
	local c = ground(DreamLayout.SWING_RIDE.X, DreamLayout.SWING_RIDE.Z)
	local R = DreamLayout.SWING_RADIUS
	disc(zone, "Base", c + Vector3.new(0, 0.4, 0), 7, 0.8, {
		Color = Color3.fromRGB(240, 120, 150),
		Material = Enum.Material.SmoothPlastic,
	})
	disc(zone, "Tower", c + Vector3.new(0, 8, 0), 1.8, 15, {
		Color = Color3.fromRGB(255, 215, 90),
		Material = Enum.Material.Metal,
	})
	local _, moving = rideModel(zone, "SwingChairs", "Spinner", CFrame.new(c + Vector3.new(0, 15, 0)), { Speed = 0.55 })
	local top = c + Vector3.new(0, 15.5, 0)
	disc(moving, "Crown", top, R * 2 + 1, 0.8, deco({ Color = WHITE, Material = Enum.Material.SmoothPlastic }))
	cone(moving, "Roof", top + Vector3.new(0, 0.4, 0), R + 0.5, 3.5, Color3.fromRGB(110, 170, 240), false)
	local n = 12
	for k = 1, n do
		local a = math.rad(k * 360 / n)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local hang = top + out * (R - 0.5) - Vector3.new(0, 0.4, 0)
		-- 원심력으로 바깥쪽으로 비스듬히 날아가는 의자
		local seat = hang + out * 3.2 - Vector3.new(0, 7, 0)
		beam(
			moving,
			"Chain" .. k,
			hang,
			seat + Vector3.new(0, 1.2, 0),
			0.12,
			deco({
				Color = Color3.fromRGB(200, 200, 205),
				Material = Enum.Material.Metal,
			})
		)
		local tilt = CFrame.lookAt(seat, seat + Vector3.new(-out.Z, 0, out.X)) * CFrame.Angles(0, 0, math.rad(-24))
		block(
			moving,
			"Chair" .. k,
			deco({
				Size = Vector3.new(1.4, 0.3, 1.4),
				CFrame = tilt,
				Color = PASTELS[k % #PASTELS + 1],
				Material = Enum.Material.SmoothPlastic,
			})
		)
		block(
			moving,
			"ChairBack" .. k,
			deco({
				Size = Vector3.new(0.25, 1.2, 1.4),
				CFrame = tilt * CFrame.new(-0.6, 0.6, 0),
				Color = PASTELS[k % #PASTELS + 1],
				Material = Enum.Material.SmoothPlastic,
			})
		)
		ball(
			moving,
			"Bulb" .. k,
			deco({
				Size = Vector3.new(0.5, 0.5, 0.5),
				CFrame = CFrame.new(top + out * (R + 0.6)),
				Color = Color3.fromRGB(255, 240, 180),
				Material = Enum.Material.Neon,
			})
		)
	end
	local glow = ball(zone, "Glow", {
		Size = Vector3.one,
		CFrame = CFrame.new(c + Vector3.new(0, 13, 0)),
		Transparency = 1,
		CanCollide = false,
	})
	nightLight(glow, 30, Color3.fromRGB(200, 220, 255))
end

local function buildGiftShop(geometry: Instance)
	local zone = folder(geometry, "GiftShop")
	local g = DreamLayout.GIFT_SHOP
	local size = DreamLayout.GIFT_SHOP_SIZE
	local c = ground(g.X, g.Z)
	block(zone, "Walls", {
		Size = size,
		CFrame = CFrame.new(c + Vector3.new(0, size.Y / 2, 0)),
		Color = Color3.fromRGB(255, 240, 225),
		Material = Enum.Material.Plaster,
	})
	-- 줄무늬 지붕 (경사 두 면)
	for k = 1, 8 do
		for _, side in { -1, 1 } do
			block(zone, ("Roof%d_%d"):format(k, side), {
				Size = Vector3.new(size.X / 8 + 0.05, 0.4, size.Z / 2 + 1.6),
				CFrame = CFrame.new(
					c + Vector3.new(-size.X / 2 + (k - 0.5) * size.X / 8, size.Y + 1.4, side * (size.Z / 4 + 0.4))
				) * CFrame.Angles(math.rad(side * 22), 0, 0),
				Color = if k % 2 == 0 then WHITE else Color3.fromRGB(110, 190, 240),
				Material = Enum.Material.SmoothPlastic,
			})
		end
	end
	local front = size.Z / 2 + 0.1
	for _, dx in { -4.5, 4.5 } do
		block(zone, "ShopWindow", {
			Size = Vector3.new(5, 3.6, 0.2),
			CFrame = CFrame.new(c + Vector3.new(dx, 3.4, front)),
			Color = Color3.fromRGB(170, 215, 240),
			Material = Enum.Material.Glass,
			Transparency = 0.25,
		})
		-- 창 너머 인형 (곰돌이)
		ball(zone, "Teddy", {
			Size = Vector3.new(1.6, 1.8, 1.4),
			CFrame = CFrame.new(c + Vector3.new(dx, 2.6, front - 0.9)),
			Color = Color3.fromRGB(200, 150, 100),
			Material = Enum.Material.Fabric,
		})
		ball(zone, "TeddyHead", {
			Size = Vector3.new(1.3, 1.3, 1.2),
			CFrame = CFrame.new(c + Vector3.new(dx, 3.9, front - 0.9)),
			Color = Color3.fromRGB(200, 150, 100),
			Material = Enum.Material.Fabric,
		})
	end
	block(zone, "Door", {
		Size = Vector3.new(2.8, 5, 0.2),
		CFrame = CFrame.new(c + Vector3.new(0, 2.5, front)),
		Color = Color3.fromRGB(240, 110, 130),
		Material = Enum.Material.WoodPlanks,
	})
	local board = block(zone, "Sign", {
		Size = Vector3.new(9, 1.8, 0.3),
		CFrame = CFrame.new(c + Vector3.new(0, size.Y - 1.3, front + 0.2)),
		Color = Color3.fromRGB(255, 225, 140),
		Material = Enum.Material.SmoothPlastic,
	})
	sign(board, "Sign.GiftShop", "Gift Shop")
	-- 가게 앞 풍선 다발
	for i = 1, 5 do
		local base = c + Vector3.new(size.X / 2 - 1, 0, front + 1.2)
		local top = base + Vector3.new(math.cos(i) * 1.2, 7 + (i % 2) * 0.8, math.sin(i) * 0.8)
		beam(
			zone,
			"String" .. i,
			base + Vector3.new(0, 1, 0),
			top,
			0.05,
			{ Color = WHITE, CanCollide = false, CastShadow = false }
		)
		ball(zone, "Balloon" .. i, {
			Size = Vector3.new(1.3, 1.6, 1.3),
			CFrame = CFrame.new(top + Vector3.new(0, 0.7, 0)),
			Color = PASTELS[i % #PASTELS + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
end

local function buildBenches(geometry: Instance)
	local benches = folder(geometry, "Benches")
	for i, b in DreamLayout.BENCHES do
		H.bench(benches, "Bench" .. i, CFrame.new(ground(b.position.X, b.position.Z)) * CFrame.Angles(0, b.yaw, 0))
	end
end

---------------------------------------------------------------------------
-- 가로등, 나무, 꽃밭
---------------------------------------------------------------------------
local function buildLamps(geometry: Instance)
	local lamps = folder(geometry, "Lamps")
	for i, spot in DreamLayout.lampSpots() do
		local p = ground(spot.X, spot.Z)
		local lamp = Instance.new("Model")
		lamp.Name = "Lamp" .. i
		block(lamp, "Pole", {
			Size = Vector3.new(0.5, 9, 0.5),
			CFrame = CFrame.new(p + Vector3.new(0, 4.5, 0)),
			Color = Color3.fromRGB(60, 70, 90),
			Material = Enum.Material.Metal,
		})
		disc(
			lamp,
			"Foot",
			p + Vector3.new(0, 0.4, 0),
			1.4,
			0.8,
			{ Color = Color3.fromRGB(60, 70, 90), Material = Enum.Material.Metal }
		)
		local globe = ball(lamp, "Globe", {
			Size = Vector3.new(1.6, 1.6, 1.6),
			CFrame = CFrame.new(p + Vector3.new(0, 9.6, 0)),
			Color = Color3.fromRGB(255, 240, 200),
			Material = Enum.Material.Neon,
		})
		nightLight(globe, 28, Color3.fromRGB(255, 220, 170))
		cone(lamp, "Cap", p + Vector3.new(0, 10.3, 0), 1.1, 0.8, Color3.fromRGB(60, 70, 90))
		-- 기둥에 매단 풍선 두 개
		if i % 3 == 0 then
			for k = 1, 2 do
				ball(lamp, "Balloon" .. k, {
					Size = Vector3.new(1.2, 1.5, 1.2),
					CFrame = CFrame.new(p + Vector3.new(k - 1.5, 8.2 + k * 0.4, 0.5)),
					Color = PASTELS[(i + k) % #PASTELS + 1],
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
				})
			end
		end
		lamp.Parent = lamps
	end
end

local function buildTrees(geometry: Instance)
	local trees = folder(geometry, "Trees")
	local plant = H.mapTree(DreamLayout.ID)
	for i, t in DreamLayout.sceneryTrees() do
		plant(trees, "Tree" .. i, ground(t.position.X, t.position.Z), t.scale, not t.inside) -- 울타리 밖 나무는 가벼운 모양
	end
end

-- 큰길 양옆 꽃밭 (길을 따라 띄엄띄엄)
local function buildFlowerBeds(geometry: Instance)
	local beds = folder(geometry, "FlowerBeds")
	local index = 0
	for _, z in { 130, 100, 50, 25, -90, -120 } do
		for _, side in { -1, 1 } do
			index += 1
			local p = ground(side * 9.5, z)
			block(beds, "Border" .. index, {
				Size = Vector3.new(2.6, 0.6, 12),
				CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)),
				Color = Color3.fromRGB(235, 230, 220),
				Material = Enum.Material.Concrete,
			})
			for k = 1, 10 do
				ball(beds, ("Flower%d_%d"):format(index, k), {
					Size = Vector3.new(0.9, 0.8, 0.9),
					CFrame = CFrame.new(p + Vector3.new((k % 2 - 0.5) * 1, 0.9, -5.4 + k * 1.0)),
					Color = PASTELS[(k + index) % #PASTELS + 1],
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
				})
			end
		end
	end
end

function DreamBuilder.build(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild(DreamLayout.ID)
	if existing and H.isOutdated(existing, DreamLayout.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Folder
	end
	local land = Instance.new("Folder")
	land.Name = DreamLayout.ID
	land:SetAttribute(H.BUILT_ATTRIBUTE, true)
	land:SetAttribute("MapVersion", DreamLayout.VERSION)

	TerrainBuilder.clear(DreamLayout)
	TerrainBuilder.build(DreamLayout) -- 잔디밭, 벽돌 길, 광장, 호수, 언덕

	local geometry = folder(land, "Geometry")
	buildEntrance(geometry)
	buildBunting(geometry)
	buildFountain(geometry)
	buildCarousel(geometry)
	buildCastle(geometry)
	buildWheel(geometry)
	buildCoaster(geometry)
	buildTeacups(geometry)
	buildFoodCourt(geometry)
	buildLake(geometry)
	buildMaze(geometry)
	buildSwingRide(geometry)
	buildGiftShop(geometry)
	buildBenches(geometry)
	buildLamps(geometry)
	buildTrees(geometry)
	buildFlowerBeds(geometry)

	H.buildBoundary(
		folder(land, "Boundary"),
		O,
		DreamLayout.HALF_SIZE,
		Color3.fromRGB(245, 245, 240),
		Enum.Material.Wood,
		{ groundHeight = DreamLayout.groundHeight, isWater = DreamLayout.isWater }
	)
	H.buildStartLine(land, O, DreamLayout.START_LINE_Z, {
		postColor = Color3.fromRGB(240, 110, 130),
		postMaterial = Enum.Material.SmoothPlastic,
		bannerColor = Color3.fromRGB(255, 235, 170),
	})
	folder(land, "ActiveLayout")

	land.Parent = maps
	return land
end

return DreamBuilder
