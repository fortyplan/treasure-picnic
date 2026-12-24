--[[
	3D 모델 나무·바위 점검 (Lune)
	  lune run tests/sim/nature.luau build/sim.rbxlx
	* 켠 맵(공원·해변·놀이공원)에만 새 모델이 들어가고 과자 나라와 대기실은 그대로인지
	* 모델은 보이기만 하고, 부딪힘과 뒤지는 자리는 예전 도형(투명)이 맡는지
	* 울타리 밖 나무는 그림자·부딪힘 없는 가벼운 모델인지, 맵 하나의 삼각형 수가 상한 안인지
	* 맵 하나만 끄거나, 모델을 못 불러오면 예전 모양 그대로 나오는지
	모델이 Roblox에서 실제로 어떻게 보이는지는 여기서 알 수 없다.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Vector3 = require("@lune/roblox").Vector3

local H = require("./harness")
H.boot(process.args[1] or "build/sim.rbxlx")
local SSS = H.place:GetService("ServerScriptService")
local ServerStorage = H.place:GetService("ServerStorage")
local Shared = H.place:GetService("ReplicatedStorage").Shared

local failures = {}
local function check(cond, name, detail)
	print(
		(if cond then "  ✓ " else "  ✗ ")
			.. name
			.. (if cond or detail == nil then "" else "  (" .. tostring(detail) .. ")")
	)
	if not cond then
		table.insert(failures, name)
	end
end

local Modules = SSS.Server.Modules
local GameConfig = H.require(Shared.GameConfig)
local MapRegistry = H.require(Modules.MapRegistry)
local LayoutBuilder = H.require(Modules.LayoutBuilder)
local NatureKit = H.require(Modules.NatureKit)

-- 휴대폰: 맵 하나에서 새 모델이 쓰는 삼각형 상한 (맵 전체가 한 번에 보이지는 않는다)
local TRIANGLE_LIMIT = 330000
local triangles = {}
for _, file in { "kit", "palms" } do
	local raw = fs.readFile("assets/nature/" .. file .. ".glb")
	local gltf = serde.decode("json", raw:sub(21, 20 + string.unpack("<I4", raw, 13)))
	for _, node in gltf.nodes do
		local prim = gltf.meshes[node.mesh + 1].primitives[1]
		triangles["kit://" .. node.name] = gltf.accessors[prim.indices + 1].count / 3
	end
end

local function clear()
	local maps = H.workspace:FindFirstChild("Maps")
	if maps then
		maps:Destroy()
	end
	local data = ServerStorage:FindFirstChild("MapData")
	if data then
		data:Destroy()
	end
end

local function rebuild()
	clear()
	MapRegistry.buildAll()
	for _, entry in MapRegistry.MAPS do
		if entry.def.ID ~= "SweetsLand" then
			LayoutBuilder.build(entry.def)
		end
	end
end

local function meshes(root)
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			table.insert(list, d)
		end
	end
	return list
end

print("모두 켬")
local before = {}
rebuild()
for id in GameConfig.NATURE_MODELS do
	local def = MapRegistry.get(id)
	local map = H.workspace.Maps[id]
	local layouts = ServerStorage.MapData[id].Layouts
	local list = meshes(map)
	local solid, unlooked, farHeavy, tris, split = 0, 0, 0, 0, 0
	for _, part in list do
		tris += triangles[part.MeshId]
		if part.CanCollide or part.CanQuery or part.CanTouch or not part.Anchored then
			solid += 1
		end
		if not part:FindFirstChildOfClass("SurfaceAppearance") then
			unlooked += 1
		end
		if part.Name == "Bark" then
			-- 줄기와 잎이 원본에서처럼 이어지는지: 놓인 자리를 원본 좌표(반 바퀴 돌아간)로 되돌려 견준다
			local leaves = part.Parent.Foliage
			local b = NatureKit.MESHES[part.MeshId:sub(7)]
			local l = NatureKit.MESHES[leaves.MeshId:sub(7)]
			local bs, ls = part.Size / b.size, leaves.Size / l.size
			local turn = Vector3.new(-1, 1, -1)
			local root1 = part.CFrame * (-(b.center * turn) * bs)
			local root2 = leaves.CFrame * (-(l.center * turn) * ls)
			if (root1 - root2).Magnitude > 0.05 then
				split += 1
			end
		end
		local p = part.Parent.Parent.Name
		if (p == "Forest" or p == "Trees" or p == "Palms") and part.Name == "Bark" then
			local o = part.CFrame.Position - def.ORIGIN
			local outside = math.max(math.abs(o.X), math.abs(o.Z)) > def.HALF_SIZE + 6
			if outside and (part.CastShadow or part.Parent:FindFirstChild("Trunk")) then
				farHeavy += 1
			elseif not outside and not part.Parent:FindFirstChild("Trunk") then
				farHeavy += 1
			end
		end
	end
	local layoutTris = 0
	for _, layout in layouts:GetChildren() do
		local sum = 0
		for _, part in meshes(layout) do
			sum += triangles[part.MeshId]
		end
		layoutTris = math.max(layoutTris, sum)
	end
	print(("    %s: 모델 %d개, 삼각형 %d + 소품 %d"):format(id, #list, tris, layoutTris))
	check(#list > 50, id .. " 새 모델이 들어감", #list)
	check(solid == 0, id .. " 모델은 보이기만 함", solid)
	check(split == 0, id .. " 줄기와 잎의 밑동이 같은 자리", split)
	check(unlooked == 0, id .. " 모델마다 텍스처", unlooked)
	check(
		farHeavy == 0,
		id .. " 울타리 밖 나무는 그림자·부딪힘 없음, 안쪽은 줄기가 막힘",
		farHeavy
	)
	check(tris + layoutTris < TRIANGLE_LIMIT, id .. " 삼각형 수가 상한 안", tris + layoutTris)

	-- 소품: 뒤지는 자리와 부딪힘은 그대로, 보이는 도형이 겹쳐 남지 않음
	local wrong = {}
	for _, layout in layouts:GetChildren() do
		for _, prop in layout.Props:GetChildren() do
			local kind = prop.Name:match("^%a+")
			if kind == "Tree" or kind == "Bush" or kind == "Rock" or kind == "Palm" then
				local hidden, shown = 0, 0
				for _, part in prop:GetChildren() do
					if part:IsA("MeshPart") then
						shown += 1
					elseif part.Transparency == 1 and part.CanCollide then
						hidden += 1
					elseif part.Name ~= "Branch" and part.Name ~= "Twig" then
						table.insert(wrong, prop.Name .. "." .. part.Name)
					end
				end
				if hidden == 0 or shown == 0 then
					table.insert(wrong, prop.Name)
				end
			end
		end
	end
	check(#wrong == 0, id .. " 소품은 모델만 보이고 부딪힘은 그대로", table.concat(wrong, ", "))
	before[id] = #list
end
check(#meshes(H.workspace.Maps.SweetsLand) == 0, "과자 나라는 그대로")
local lobby = H.workspace:FindFirstChild("Lobby", true)
check(lobby ~= nil and #meshes(lobby) == 0, "대기실은 그대로")

print("해변만 끔")
GameConfig.NATURE_MODELS.SunnyBeach = false
rebuild()
check(#meshes(H.workspace.Maps.SunnyBeach) == 0, "해변은 예전 모양")
check(#meshes(ServerStorage.MapData.SunnyBeach) == 0, "해변 소품도 예전 모양")
check(#meshes(H.workspace.Maps.PicnicPark) == before.PicnicPark, "공원은 새 모델 그대로")
GameConfig.NATURE_MODELS.SunnyBeach = true

print("모델에 메시가 빠짐")
NatureKit.unload()
H.assetSkip = "Rock2"
NatureKit.LOAD_TRIES = 1
NatureKit.load()
check(not NatureKit.on("PicnicPark"), "빠진 메시가 있으면 쓰지 않음")
H.assetSkip = nil

print("모델을 못 불러옴")
H.assetFail = true
rebuild()
for id in GameConfig.NATURE_MODELS do
	check(
		#meshes(H.workspace.Maps[id]) == 0 and #meshes(ServerStorage.MapData[id]) == 0,
		id .. " 예전 모양으로 나옴"
	)
end

if #failures > 0 then
	print(("실패 %d개"):format(#failures))
	process.exit(1)
end
print("3D 모델 점검 통과")
process.exit(0)
