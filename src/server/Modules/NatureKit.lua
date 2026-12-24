-- NatureKit: 나무·덤불·바위·야자수를 진짜 3D 모델로 바꾼다 (기획서 v1.27, 4.12절)
--
-- 켜고 끄기: GameConfig.NATURE_MODELS의 맵 이름을 false로 바꾸면 그 맵만 예전 도형 모양으로 돌아간다.
--   * 모델은 Roblox에 올려 둔 묶음 두 개(KITS)를 서버가 시작할 때 한 번 불러와 복제해 쓴다.
--     못 불러오면(Studio에서 다른 계정, 네트워크 문제 등) 경고만 남기고 모든 맵이 예전 모양으로 나온다.
--   * 겉모습(텍스처)은 실행 중에 바꿀 수 없어서 NatureLooks.model.json에 미리 넣어 두고 복제한다.
--   * 모델은 보이기만 한다. 부딪힘·뒤지는 자리는 예전 도형을 투명하게 남겨 그대로 쓴다.
--   * 울타리 밖 나무(far)는 면이 1/5인 모델에 그림자와 부딪힘도 없다 (휴대폰 성능).
-- 모델 출처: Quaternius (CC0). 만드는 법은 tools/nature-kit.mjs, 올리는 법은 tools/upload-assets.py

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)

local NatureKit = {}

NatureKit.KITS = { 137198123988218, 108336183902267 } -- kit.glb, palms.glb
NatureKit.LOAD_TRIES = 3
NatureKit.LOAD_TIMEOUT = 15 -- 초. 넘으면 예전 모양으로 시작한다

-- 원본 모델에서 잰 크기와 가운데 (원점 = 나무 밑동).
-- Roblox는 모델을 가져올 때 반 바퀴 돌려 놓아서, 놓을 때는 불러온 묶음에서 다시 잰 가운데(centers)를 쓴다
local MESHES = {
	Tree1_Bark = { size = Vector3.new(2.624, 6.727, 2.469), center = Vector3.new(-0.045, 3.120, 0.110) },
	Tree1_Leaves = { size = Vector3.new(4.311, 4.675, 4.578), center = Vector3.new(-0.039, 4.684, 0.064) },
	Tree2_Bark = { size = Vector3.new(2.741, 6.970, 2.505), center = Vector3.new(-0.035, 3.242, 0.311) },
	Tree2_Leaves = { size = Vector3.new(4.464, 4.514, 4.276), center = Vector3.new(0.009, 5.143, 0.286) },
	Tree3_Bark = { size = Vector3.new(1.783, 5.696, 1.705), center = Vector3.new(-0.001, 2.605, -0.062) },
	Tree3_Leaves = { size = Vector3.new(3.671, 4.407, 4.220), center = Vector3.new(-0.077, 4.560, -0.053) },
	FarTree1_Bark = { size = Vector3.new(1.573, 5.324, 1.695), center = Vector3.new(0.088, 2.419, -0.067) },
	FarTree1_Leaves = { size = Vector3.new(4.967, 5.216, 4.884), center = Vector3.new(-0.152, 4.452, 0.088) },
	FarTree2_Bark = { size = Vector3.new(2.291, 6.970, 2.264), center = Vector3.new(0.144, 3.242, 0.207) },
	FarTree2_Leaves = { size = Vector3.new(5.309, 5.466, 5.269), center = Vector3.new(-0.209, 4.985, 0.278) },
	FarPine_Bark = { size = Vector3.new(1.092, 7.675, 1.797), center = Vector3.new(0.079, 3.603, -0.432) },
	FarPine_Leaves = { size = Vector3.new(8.457, 7.779, 6.081), center = Vector3.new(0.412, 4.826, -0.648) },
	Bush = { size = Vector3.new(1.915, 1.582, 1.965), center = Vector3.new(0.034, 0.556, 0.008) },
	Rock1 = { size = Vector3.new(3.225, 2.260, 2.989), center = Vector3.new(-0.115, 0.859, 0.345) },
	Rock2 = { size = Vector3.new(3.049, 1.899, 2.479), center = Vector3.new(-0.189, 0.899, 0.080) },
	Rock3 = { size = Vector3.new(3.420, 2.316, 3.476), center = Vector3.new(-0.114, 0.842, 0.848) },
	Palm1_Bark = { size = Vector3.new(0.447, 3.914, 0.448), center = Vector3.new(0.007, 1.967, -0.067) },
	Palm1_Leaves = { size = Vector3.new(5.092, 2.298, 4.947), center = Vector3.new(-0.189, 3.965, -0.251) },
	Palm2_Bark = { size = Vector3.new(0.444, 2.940, 0.500), center = Vector3.new(-0.035, 1.432, -0.068) },
	Palm2_Leaves = { size = Vector3.new(4.473, 2.432, 4.222), center = Vector3.new(-0.246, 3.412, 0.142) },
}
NatureKit.MESHES = MESHES

local GREENS = {
	Color3.fromRGB(92, 154, 64),
	Color3.fromRGB(76, 138, 56),
	Color3.fromRGB(111, 166, 70),
	Color3.fromRGB(69, 127, 54),
}
local PINE = Color3.fromRGB(63, 125, 69)
local WHITE = Color3.new(1, 1, 1)
local BARK = Color3.fromRGB(105, 66, 45) -- 도형으로 남는 낮은 가지 색 (모델 줄기와 비슷하게)

local templates: { [string]: MeshPart }? = nil
local centers: { [string]: Vector3 } = {}
local looks: Instance? = nil

-- 묶음에 필요한 메시가 다 있고 방향이 맞는지(크기 비율로) 확인한다
local function fits(part: MeshPart, info): boolean
	local s, k = part.Size, info.size
	local ratio = s.Y / k.Y
	return ratio > 0 and math.abs(s.X / (k.X * ratio) - 1) < 0.03 and math.abs(s.Z / (k.Z * ratio) - 1) < 0.03
end

local function loadKit(id: number): Instance?
	for try = 1, NatureKit.LOAD_TRIES do
		local ok, result = pcall(function()
			return (AssetService :: any):LoadAssetAsync(id)
		end)
		if ok and result then
			return result
		end
		warn(("[NatureKit] 모델 묶음 %d을 못 불러옴 (%d번째): %s"):format(id, try, tostring(result)))
		if try < NatureKit.LOAD_TRIES then
			task.wait(try)
		end
	end
	return nil
end

-- 불러온 묶음들에서 메시를 모은다. 하나라도 없으면 쓰지 않는다
function NatureKit.adopt(kits: { Instance }): boolean
	local found = {}
	for _, kit in kits do
		for _, d in kit:GetDescendants() do
			if d:IsA("MeshPart") then
				-- 가져올 때 메시 이름이 파트에 붙을 수도, 감싼 모델에 붙을 수도 있다
				local name = if MESHES[d.Name] then d.Name else (d.Parent and d.Parent.Name)
				if name and MESHES[name] then
					found[name] = d
				end
			end
		end
	end
	for name, info in MESHES do
		local part = found[name]
		if not part then
			warn("[NatureKit] 모델 묶음에 없음: " .. name)
			return false
		elseif not fits(part, info) then
			warn("[NatureKit] 모델 크기가 다름: " .. name .. " " .. tostring(part.Size))
			return false
		end
	end
	local ready, measured = {}, {}
	for name, source in found do
		local part = source:Clone()
		part:ClearAllChildren()
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = WHITE
		ready[name] = part
		measured[name] = source.CFrame.Position * (MESHES[name].size.Y / source.Size.Y)
	end
	templates = ready
	centers = measured
	looks = script.Parent.Parent:FindFirstChild("NatureLooks")
	return true
end

-- 맵을 만들기 전에 한 번 부른다. 켜진 맵이 없으면 아무것도 하지 않는다
function NatureKit.load()
	if templates then
		return
	end
	local wanted = false
	for _, on in GameConfig.NATURE_MODELS do
		wanted = wanted or on
	end
	if not wanted then
		return
	end
	local kits, pending = {}, #NatureKit.KITS
	for i, id in NatureKit.KITS do
		task.spawn(function()
			kits[i] = loadKit(id)
			pending -= 1
		end)
	end
	local waited = 0
	while pending > 0 and waited < NatureKit.LOAD_TIMEOUT do
		waited += task.wait(0.1)
	end
	for i = 1, #NatureKit.KITS do
		if not kits[i] then
			warn("[NatureKit] 새 모델 없이 예전 모양으로 만듭니다")
			return
		end
	end
	NatureKit.adopt(kits)
end

function NatureKit.unload()
	templates = nil
end

-- 이 맵에 새 모델을 쓰는지
function NatureKit.on(mapId: string): boolean
	return templates ~= nil and GameConfig.NATURE_MODELS[mapId] == true
end

---------------------------------------------------------------------------
-- 놓기
---------------------------------------------------------------------------

-- 메시 하나를 놓는다. base: 모델 원점(밑동), scale: 원본 1단위가 몇 스터드인지
local function put(
	parent: Instance,
	mesh: string,
	name: string,
	base: CFrame,
	scale: Vector3,
	look: string,
	color: Color3
)
	local info = MESHES[mesh]
	local part = (templates :: any)[mesh]:Clone()
	part.Name = name
	part.Size = info.size * scale
	part.CFrame = base * CFrame.new(centers[mesh] * scale)
	local source = looks and looks:FindFirstChild(look)
	if source then
		local appearance = source:Clone() :: any
		appearance.Name = "Look"
		appearance.Color = color
		appearance.Parent = part
	else
		part.Color = color
	end
	part.Parent = parent
	return part
end

local function seedOf(p: Vector3): number
	return math.floor(math.abs(p.X * 7 + p.Z * 13))
end

-- 나무 모양만 (부딪힘 없음). far: 울타리 밖 가벼운 나무
local function treeMeshes(parent: Instance, base: CFrame, scale: number, far: boolean?)
	local seed = seedOf(base.Position)
	local turned = base * CFrame.Angles(0, math.rad(seed * 37 % 360), 0)
	local mesh, look, color, height, wide = "", "Leaves", GREENS[seed % #GREENS + 1], 15.5, 1.3
	if far and seed % 3 == 0 then
		mesh, look, color, height, wide = "FarPine", "Needles", PINE, 14, 0.9
	elseif far then
		mesh = "FarTree" .. (seed % 2 + 1)
	else
		mesh = "Tree" .. (seed % 3 + 1)
	end
	local leaves = MESHES[mesh .. "_Leaves"]
	local k = height * scale / (leaves.center.Y + leaves.size.Y / 2)
	local s = Vector3.new(k * wide, k, k * wide)
	local bark = put(parent, mesh .. "_Bark", "Bark", turned, s, "Bark", WHITE)
	local foliage = put(parent, mesh .. "_Leaves", "Foliage", turned, s, look, color)
	if far then
		bark.CastShadow = false
		foliage.CastShadow = false
	end
end

local function collider(parent: Instance, size: Vector3, cf: CFrame)
	local p = Instance.new("Part")
	p.Name = "Trunk"
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = parent
end

-- 배경 나무 한 그루 (MapBuilder.tree 자리)
function NatureKit.tree(parent: Instance, name: string, at: Vector3, scale: number, far: boolean?)
	local model = Instance.new("Model")
	model.Name = name
	treeMeshes(model, CFrame.new(at), scale, far)
	if not far then
		collider(model, Vector3.new(1.6, 9, 1.6) * scale, CFrame.new(at + Vector3.new(0, 4.5 * scale - 0.4, 0)))
	end
	model.Parent = parent
end

-- 야자수 모양만. height: 줄기 꼭대기 높이
local function palmMeshes(parent: Instance, base: CFrame, scale: number, height: number, far: boolean?)
	local seed = seedOf(base.Position)
	local mesh = "Palm" .. (seed % 2 + 1)
	local turned = base * CFrame.Angles(0, math.rad(seed * 5 % 360), 0)
	local trunk = MESHES[mesh .. "_Bark"]
	local k = height * scale / (trunk.center.Y + trunk.size.Y / 2)
	-- 줄기는 원본보다 통통하게 (예전 야자수 굵기와 비슷해야 끼워 둔 쪽지가 떠 보이지 않는다)
	local thick = 1.5 * scale / trunk.size.X
	local wide = 7 * scale / (MESHES[mesh .. "_Leaves"].size.X / 2)
	local bark = put(parent, mesh .. "_Bark", "Bark", turned, Vector3.new(thick, k, thick), "PalmBark", WHITE)
	local foliage = put(parent, mesh .. "_Leaves", "Foliage", turned, Vector3.new(wide, k, wide), "PalmLeaves", WHITE)
	if far then
		bark.CastShadow = false
		foliage.CastShadow = false
	end
end

-- 배경 야자수 (BeachBuilder.palm 자리)
function NatureKit.palm(parent: Instance, name: string, at: Vector3, scale: number, far: boolean?)
	local model = Instance.new("Model")
	model.Name = name
	palmMeshes(model, CFrame.new(at), scale, 11.5, far)
	if not far then
		collider(model, Vector3.new(1.4, 11, 1.4) * scale, CFrame.new(at + Vector3.new(0, 5.5 * scale, 0)))
	end
	model.Parent = parent
end

-- 도형 바위를 투명하게 하고 같은 자리·크기에 바위 모델을 씌운다
function NatureKit.coverRock(part: BasePart, pick: number)
	local mesh = "Rock" .. (pick % 3 + 1)
	local info = MESHES[mesh]
	local size = part.Size
	if part:IsA("Part") and part.Shape == Enum.PartType.Ball then
		-- 공은 가장 짧은 변의 지름으로 그려진다
		local d = math.min(size.X, size.Y, size.Z)
		size = Vector3.new(d * 1.35, d * 1.1, d * 1.2)
	else
		size *= 1.12
	end
	local scale = size / info.size
	put(
		part.Parent :: Instance,
		mesh,
		"RockMesh",
		part.CFrame * CFrame.new(-centers[mesh] * scale),
		scale,
		"Rock",
		WHITE
	)
	part.Transparency = 1
	part.CastShadow = false
end

---------------------------------------------------------------------------
-- 라운드마다 바뀌는 소품 (LayoutBuilder)
---------------------------------------------------------------------------

local DRESS = {}

-- 쪽지를 끼우는 낮은 가지(Branch, Twig)는 남긴다
function DRESS.Tree(model: Instance, base: CFrame, s: number)
	model:FindFirstChild("Leaves"):Destroy()
	local trunk = model:FindFirstChild("Trunk") :: BasePart
	trunk.Transparency = 1
	trunk.CastShadow = false
	for _, name in { "Branch", "Twig" } do
		(model:FindFirstChild(name) :: BasePart).Color = BARK
	end
	treeMeshes(model, base, s)
end

function DRESS.Palm(model: Instance, base: CFrame, s: number)
	for i = 1, 5 do
		model:FindFirstChild("Leaf" .. i):Destroy()
	end
	local trunk = model:FindFirstChild("Trunk") :: BasePart
	trunk.Transparency = 1
	trunk.CastShadow = false
	palmMeshes(model, base, s, 11.5)
end

function DRESS.Bush(model: Instance, base: CFrame, s: number)
	for i = 1, 3 do
		local ball = model:FindFirstChild("Leaves" .. i) :: BasePart
		ball.Transparency = 1
		ball.CastShadow = false
	end
	local seed = seedOf(base.Position)
	local k = 5.3 * s / MESHES.Bush.size.X
	put(
		model,
		"Bush",
		"BushMesh",
		base * CFrame.new(0, 0.35 * s, 0) * CFrame.Angles(0, math.rad(seed * 37 % 360), 0),
		Vector3.new(k, k * 0.95, k),
		"Leaves",
		GREENS[seed % #GREENS + 1]
	)
end

function DRESS.Rock(model: Instance)
	NatureKit.coverRock(model:FindFirstChild("Rock") :: BasePart, 0)
	NatureKit.coverRock(model:FindFirstChild("SmallRock") :: BasePart, 1)
end

function NatureKit.dressProp(kind: string, model: Instance, base: CFrame, scale: number)
	local dress = DRESS[kind]
	if dress then
		dress(model, base, scale)
	end
end

return NatureKit
