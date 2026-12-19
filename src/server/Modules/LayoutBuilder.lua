-- LayoutBuilder: 보물 후보 지점과 소품 배치(Layout 1~4)를 ServerStorage에 만든다 (기획서 4.3, 4.4절)
--
-- 만든 결과 (클라이언트에는 복제되지 않음)
--   ServerStorage/TreasureSpawns/Fixed/          고정 후보 지점 (작은 파트, 속성 SpawnId·Zone)
--   ServerStorage/Layouts/Layout1..4/Props/      소품 모델 (나무, 덤불, 바위, 벤치, 그루터기)
--   ServerStorage/Layouts/Layout1..4/SpawnPoints/ 배치별 후보 지점
--
-- 이미 있으면 만들지 않는다. Studio에서 직접 고친 배치가 있으면 그대로 쓴다.
-- 편집 모드에서 파트로 남기려면 Command Bar에서:
--   require(game.ServerScriptService.Server.Modules.LayoutBuilder).build()
-- 소품을 옮기거나 바꿀 때는 그 근처의 SpawnPoints 파트도 같이 옮긴다.

local ServerStorage = game:GetService("ServerStorage")

local SpawnPlan = require(script.Parent.SpawnPlan)

local LayoutBuilder = {}

local function folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing :: Folder
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function part(parent: Instance, name: string, props: { [string]: any }, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function spawnMarker(parent: Instance, point)
	local marker = part(parent, point.id, {
		Size = Vector3.new(0.6, 0.6, 0.6),
		CFrame = CFrame.new(point.position),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Color = Color3.fromRGB(255, 0, 255),
	})
	marker:SetAttribute("SpawnId", point.id)
	marker:SetAttribute("Zone", point.zone)
end

local PROP_BUILDERS = {}

function PROP_BUILDERS.Tree(model: Model, base: CFrame, s: number)
	part(model, "Trunk", {
		Size = Vector3.new(1.6, 9, 1.6) * s,
		CFrame = base * CFrame.new(0, 4.5 * s, 0),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
	})
	part(model, "Leaves", {
		Size = Vector3.new(10, 10, 10) * s,
		CFrame = base * CFrame.new(0, 11 * s, 0),
		Color = Color3.fromRGB(85, 165, 75),
		Material = Enum.Material.Grass,
		CanCollide = false,
	}, Enum.PartType.Ball)
end

function PROP_BUILDERS.Bush(model: Model, base: CFrame, s: number)
	for i, offset in { Vector3.new(0, 1.2, 0), Vector3.new(1.3, 0.9, 0.6), Vector3.new(-1.2, 0.9, -0.5) } do
		part(model, "Leaves" .. i, {
			Size = Vector3.new(3, 3, 3) * s,
			CFrame = base * CFrame.new(offset * s),
			Color = Color3.fromRGB(70, 140, 60),
			Material = Enum.Material.Grass,
		}, Enum.PartType.Ball)
	end
end

function PROP_BUILDERS.Rock(model: Model, base: CFrame, s: number)
	part(model, "Rock", {
		Size = Vector3.new(4, 2.4, 3.2) * s,
		CFrame = base * CFrame.new(0, 1 * s, 0) * CFrame.Angles(0.15, 0.4, 0.1),
		Color = Color3.fromRGB(135, 135, 130),
		Material = Enum.Material.Slate,
	})
end

function PROP_BUILDERS.Bench(model: Model, base: CFrame, _s: number)
	part(model, "Seat", {
		Size = Vector3.new(6, 0.5, 2),
		CFrame = base * CFrame.new(0, 2, 0),
		Color = Color3.fromRGB(150, 105, 65),
		Material = Enum.Material.WoodPlanks,
	})
	part(model, "Back", {
		Size = Vector3.new(6, 1.6, 0.4),
		CFrame = base * CFrame.new(0, 3.2, 0.9),
		Color = Color3.fromRGB(150, 105, 65),
		Material = Enum.Material.WoodPlanks,
	})
	for i, dx in { -2.6, 2.6 } do
		part(model, "Leg" .. i, {
			Size = Vector3.new(0.5, 1.8, 1.6),
			CFrame = base * CFrame.new(dx, 0.9, 0),
			Color = Color3.fromRGB(80, 80, 85),
			Material = Enum.Material.Metal,
		})
	end
end

function PROP_BUILDERS.Stump(model: Model, base: CFrame, s: number)
	part(model, "Stump", {
		Size = Vector3.new(1.6 * s, 2.4 * s, 2.4 * s),
		CFrame = base * CFrame.new(0, 0.8 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(125, 90, 60),
		Material = Enum.Material.Wood,
	}, Enum.PartType.Cylinder)
end

function LayoutBuilder.buildFixedSpawns()
	local root = folder(ServerStorage, "TreasureSpawns")
	if root:FindFirstChild("Fixed") then
		return
	end
	local fixed = Instance.new("Folder")
	fixed.Name = "Fixed"
	for _, point in SpawnPlan.fixedPoints() do
		spawnMarker(fixed, point)
	end
	fixed.Parent = root
end

function LayoutBuilder.buildLayout(index: number)
	local layouts = folder(ServerStorage, "Layouts")
	local name = "Layout" .. index
	if layouts:FindFirstChild(name) then
		return
	end
	local plan = SpawnPlan.layout(index)
	local layout = Instance.new("Folder")
	layout.Name = name
	local props = folder(layout, "Props")
	for i, prop in plan.props do
		local model = Instance.new("Model")
		model.Name = ("%s%02d"):format(prop.kind, i)
		local base = CFrame.new(prop.position) * CFrame.Angles(0, prop.yaw, 0)
		-- 벤치는 보물 지점이 벤치 아래(중심)라서 방향만 돌린다
		PROP_BUILDERS[prop.kind](model, base, prop.scale)
		model.Parent = props
	end
	local points = folder(layout, "SpawnPoints")
	for _, point in plan.points do
		spawnMarker(points, point)
	end
	layout.Parent = layouts
end

function LayoutBuilder.build()
	LayoutBuilder.buildFixedSpawns()
	for i = 1, SpawnPlan.LAYOUT_COUNT do
		LayoutBuilder.buildLayout(i)
	end
end

-- 후보 지점 파트들을 읽어서 데이터로 (TreasureService가 사용)
function LayoutBuilder.readSpawnPoints(container: Instance): { { id: string, zone: string, position: Vector3 } }
	local list = {}
	for _, marker in container:GetChildren() do
		if marker:IsA("BasePart") then
			table.insert(list, {
				id = marker:GetAttribute("SpawnId") or marker.Name,
				zone = marker:GetAttribute("Zone") or "Unknown",
				position = marker.Position,
			})
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

function LayoutBuilder.layoutCount(): number
	local layouts = ServerStorage:FindFirstChild("Layouts")
	return if layouts then #layouts:GetChildren() else 0
end

return LayoutBuilder
