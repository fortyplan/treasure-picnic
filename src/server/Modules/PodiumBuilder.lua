-- PodiumBuilder: 라운드가 끝나면 1·2·3등이 올라서는 시상대 무대를 코드로 만든다 (기획서 10.5절)
--
--   Workspace/PodiumStage (Model, 스트리밍 Persistent)
--     Floor, Deck            잔디 원판, 나무 무대
--     Pedestal1/2/3          시상대 (1등 가운데·가장 높음, 2등 왼쪽, 3등 오른쪽 — 카메라에서 볼 때)
--     Stand1/2/3             시상대 위 서는 자리 (보이지 않는 파트)
--     Backdrop               소풍 돗자리 무늬 배경판, 깃발 줄, 풍선
--     Lights, Decor          조명 기둥(밤에도 보이게), 나무·꽃
--
-- 무대 앞쪽(+Z)에 카메라가 있다. 맵·대기실과 멀리 떨어진 곳에 떠 있는 무대라 어떤 맵에서도 같은 모습이다.

local CollectionService = game:GetService("CollectionService")

local MapBuilder = require(script.Parent.MapBuilder)

local H = MapBuilder.helpers
local folder, block, ball, disc = H.folder, H.block, H.ball, H.disc

local PodiumBuilder = {}

-- 모양을 바꾸면 올린다. 예전 버전 무대는 지우고 새로 만든다.
PodiumBuilder.VERSION = 3
PodiumBuilder.CENTER = Vector3.new(0, 0, -700) -- 공원(±220), 해변(+1200), 놀이공원(-1200), 대기실(z 450)과 멀리
PodiumBuilder.FLOOR_TOP = 1 -- 바닥 윗면 높이 (CENTER 기준)

-- 순서: 1등, 2등, 3등. x는 카메라에서 볼 때 왼쪽이 음수.
PodiumBuilder.PEDESTALS = {
	{ x = 0, height = 5, width = 8.5, color = Color3.fromRGB(255, 205, 60), label = "1" },
	{ x = -9, height = 3.6, width = 8, color = Color3.fromRGB(205, 212, 225), label = "2" },
	{ x = 9, height = 2.4, width = 8, color = Color3.fromRGB(215, 145, 90), label = "3" },
}

-- 관객 자리 (시상대 양옆, 가운데를 보고 섬). 카메라를 가리지 않게 옆으로.
PodiumBuilder.AUDIENCE = {
	{ -16, 3 },
	{ 16, 3 },
	{ -20, 5 },
	{ 20, 5 },
	{ -24, 7 },
	{ 24, 7 },
	{ -18, 9 },
	{ 18, 9 },
	{ -22, 11 },
	{ 22, 11 },
}

-- 카메라: 앞쪽에서 천천히 다가간다
PodiumBuilder.CAMERA_FROM = Vector3.new(0, 10, 36)
PodiumBuilder.CAMERA_TO = Vector3.new(0, 8.5, 27)
PodiumBuilder.CAMERA_LOOK = Vector3.new(0, 8, 0)

local WHITE = Color3.fromRGB(250, 250, 250)
local RED = Color3.fromRGB(235, 115, 120)
local WOOD = Color3.fromRGB(170, 120, 75)
local GRASS = Color3.fromRGB(110, 185, 90)
local BRIGHT = {
	Color3.fromRGB(240, 85, 95),
	Color3.fromRGB(255, 190, 50),
	Color3.fromRGB(80, 170, 240),
	Color3.fromRGB(110, 200, 110),
	Color3.fromRGB(180, 120, 230),
	Color3.fromRGB(255, 140, 60),
}

local center: Vector3

local function P(x: number, y: number, z: number): Vector3
	return center + Vector3.new(x, y, z)
end

local function plain(props: { [string]: any }): { [string]: any }
	props.Material = props.Material or Enum.Material.SmoothPlastic
	return props
end

-- 시상대 앞면 큰 숫자
local function numberFace(part: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- +Z 면 (카메라 쪽)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = WHITE
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.fromRGB(90, 60, 30)
	label.Parent = gui
	gui.Parent = part
end

function PodiumBuilder.standTop(rank: number): Vector3
	local p = PodiumBuilder.PEDESTALS[rank]
	return P(p.x, PodiumBuilder.FLOOR_TOP + p.height, 0)
end

local function buildPedestals(stage: Model)
	for rank, p in PodiumBuilder.PEDESTALS do
		local top = PodiumBuilder.FLOOR_TOP + p.height
		local bodyHeight = p.height - 0.2 -- 윗면이 흰 테두리 윗면과 겹쳐 깜빡이지 않게 조금 낮게
		local pedestal = block(
			stage,
			"Pedestal" .. rank,
			plain({
				Size = Vector3.new(p.width, bodyHeight, p.width),
				CFrame = CFrame.new(P(p.x, PodiumBuilder.FLOOR_TOP + bodyHeight / 2, 0)),
				Color = p.color,
			})
		)
		numberFace(pedestal, p.label)
		-- 윗면 흰 테두리
		block(
			stage,
			"Trim" .. rank,
			plain({
				Size = Vector3.new(p.width + 0.4, 0.4, p.width + 0.4),
				CFrame = CFrame.new(P(p.x, top - 0.2, 0)),
				Color = WHITE,
			})
		)
		local stand = block(stage, "Stand" .. rank, {
			Size = Vector3.one,
			CFrame = CFrame.lookAt(P(p.x, top + 0.5, 0), P(p.x, top + 0.5, 10)),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		stand:SetAttribute("Rank", rank)
	end
end

local function buildBackdrop(stage: Model)
	local backdrop = folder(stage, "Backdrop")
	-- 소풍 돗자리 무늬 (빨강·하양 체크)
	local cell, cols, rows = 4, 13, 6
	local left = -cell * cols / 2 + cell / 2
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			block(
				backdrop,
				("Check%d_%d"):format(c, r),
				plain({
					Size = Vector3.new(cell, cell, 0.6),
					CFrame = CFrame.new(P(left + c * cell, PodiumBuilder.FLOOR_TOP + cell / 2 + r * cell, -9)),
					Color = if (c + r) % 2 == 0 then RED else WHITE,
					Material = Enum.Material.Fabric,
				})
			)
		end
	end
	local topY = PodiumBuilder.FLOOR_TOP + cell * rows
	block(
		backdrop,
		"Frame",
		plain({
			Size = Vector3.new(cell * cols + 1, 1, 1),
			CFrame = CFrame.new(P(0, topY + 0.5, -9)),
			Color = WOOD,
			Material = Enum.Material.Wood,
		})
	)
	-- 깃발 줄 (삼각 깃발 대신 작은 네모를 기울여서)
	for i = 0, 16 do
		local x = -24 + i * 3
		local sag = 1.6 * math.sin(math.pi * i / 16)
		block(backdrop, "Flag" .. i, {
			Size = Vector3.new(1.4, 1.4, 0.1),
			CFrame = CFrame.new(P(x, topY - 1 - sag, -8.4)) * CFrame.Angles(0, 0, math.rad(45)),
			Color = BRIGHT[i % #BRIGHT + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	-- 풍선 다발
	for side = -1, 1, 2 do
		for i = 1, 5 do
			local a = i * 1.3
			local at = P(side * (20 + math.cos(a) * 1.6), PodiumBuilder.FLOOR_TOP + 13 + math.sin(a * 2) * 1.4, -6)
			ball(backdrop, ("Balloon%d_%d"):format(side, i), {
				Size = Vector3.new(2, 2.4, 2),
				CFrame = CFrame.new(at),
				Color = BRIGHT[(i + side) % #BRIGHT + 1],
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
		end
		block(backdrop, "BalloonString" .. side, {
			Size = Vector3.new(0.1, 11, 0.1),
			CFrame = CFrame.new(P(side * 20, PodiumBuilder.FLOOR_TOP + 6, -6)),
			Color = WHITE,
			CanCollide = false,
		})
	end
end

local function buildLights(stage: Model)
	local lights = folder(stage, "Lights")
	for side = -1, 1, 2 do
		local base = P(side * 13, PodiumBuilder.FLOOR_TOP, 12)
		block(
			lights,
			"Pole" .. side,
			plain({
				Size = Vector3.new(0.6, 12, 0.6),
				CFrame = CFrame.new(base + Vector3.new(0, 6, 0)),
				Color = Color3.fromRGB(70, 70, 80),
				Material = Enum.Material.Metal,
			})
		)
		local head = block(lights, "Lamp" .. side, {
			Size = Vector3.new(1.6, 1.2, 1.6),
			CFrame = CFrame.lookAt(base + Vector3.new(0, 12.4, 0), P(0, 6, 0)),
			Color = Color3.fromRGB(255, 245, 200),
			Material = Enum.Material.SmoothPlastic, -- Neon은 낮에 번져 보임
			CanCollide = false,
		})
		-- 밤에만 켜지는 약한 조명 (태그 "NightLight", MapService가 시간대에 맞춰 켜고 끔)
		-- v1(밝기 3 + 점광원)은 낮에도 켜져서 캐릭터가 하얗게 날아갔다
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Range = 32
		spot.Angle = 60
		spot.Brightness = 0.9
		spot.Shadows = true
		spot.Color = Color3.fromRGB(255, 240, 215)
		spot.Enabled = false
		spot.Parent = head
		CollectionService:AddTag(spot, "NightLight")
	end
end

local function buildDecor(stage: Model)
	local decor = folder(stage, "Decor")
	local trees = {
		{ -32, -14 },
		{ -26, -20 },
		{ -14, -22 },
		{ 0, -24 },
		{ 14, -22 },
		{ 26, -20 },
		{ 32, -14 },
		{ -38, 0 },
		{ 38, 0 },
		{ -36, 16 },
		{ 36, 16 },
	}
	for i, t in trees do
		H.tree(decor, "Tree" .. i, P(t[1], PodiumBuilder.FLOOR_TOP, t[2]), 1, true)
	end
	for i = 1, 22 do
		local x = -26 + (i - 1) * (52 / 21)
		if math.abs(x) > 14 then
			ball(decor, "Flower" .. i, {
				Size = Vector3.one * 1.3,
				CFrame = CFrame.new(P(x, PodiumBuilder.FLOOR_TOP + 0.6, -7.6)),
				Color = BRIGHT[i % #BRIGHT + 1],
				CanCollide = false,
			})
		end
	end
end

function PodiumBuilder.build(): Model
	local existing = workspace:FindFirstChild("PodiumStage")
	if existing and H.isOutdated(existing, PodiumBuilder.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Model
	end
	center = PodiumBuilder.CENTER

	local stage = Instance.new("Model")
	stage.Name = "PodiumStage"
	stage:SetAttribute(H.BUILT_ATTRIBUTE, true)
	stage:SetAttribute("MapVersion", PodiumBuilder.VERSION)
	-- 멀리 있어도 클라이언트에 늘 있게 (카메라가 순간이동한 사람보다 먼저 도착할 수 있음)
	pcall(function()
		(stage :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

	local floor = disc(stage, "Floor", P(0, 0, 0), 96, 2, {
		Color = GRASS,
		Material = Enum.Material.Grass,
	})
	stage.PrimaryPart = floor
	block(
		stage,
		"Deck",
		plain({
			Size = Vector3.new(34, 0.4, 16),
			CFrame = CFrame.new(P(0, PodiumBuilder.FLOOR_TOP + 0.2, -1)),
			Color = WOOD,
			Material = Enum.Material.WoodPlanks,
		})
	)
	-- 떨어지지 않게 둘레에 보이지 않는 벽
	for i = 0, 11 do
		local a = i * math.pi / 6
		local at = P(math.cos(a) * 47, 10, math.sin(a) * 47)
		block(stage, "Wall" .. i, {
			Size = Vector3.new(26, 20, 1),
			CFrame = CFrame.lookAt(at, P(0, 10, 0)),
			Transparency = 1,
			CanQuery = false,
			CastShadow = false,
		})
	end

	buildPedestals(stage)
	buildBackdrop(stage)
	buildLights(stage)
	buildDecor(stage)

	stage.Parent = workspace
	return stage
end

return PodiumBuilder
