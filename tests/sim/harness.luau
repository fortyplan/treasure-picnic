--[[
	서버 시뮬레이터 (Lune)
	Roblox 엔진 없이 서버 코드를 실제로 실행해 보기 위한 가짜 환경.
	- rojo로 만든 place 파일(.rbxlx)을 읽어 실제 스크립트 트리를 만든다
	- Players, RemoteEvent, DataStore, Pathfinding 등은 가짜(mock)로 대신한다
	- 캐릭터 이동은 MoveTo를 호출할 때마다 조금씩 순간이동시키는 식으로 흉내 낸다
	물리, 충돌, 렌더링, 클라이언트 UI는 검사하지 못한다 (Studio 테스트 필요).
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Enum = roblox.Enum

local H = {}
H.log = {} -- { kind, ... }
H.warnings = {}
H.errors = {}

---------------------------------------------------------------------------
-- Signal
---------------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(fn)
	local entry = { fn = fn, connected = true }
	table.insert(self.handlers, entry)
	return {
		Disconnect = function()
			entry.connected = false
		end,
	}
end
function Signal:Fire(...)
	for _, h in table.clone(self.handlers) do
		if h.connected then
			task.spawn(h.fn, ...)
		end
	end
end
H.Signal = Signal

local signalStore = {}
local function instanceSignal(className, name)
	roblox.implementProperty(className, name, function(self)
		signalStore[self] = signalStore[self] or {}
		signalStore[self][name] = signalStore[self][name] or Signal.new()
		return signalStore[self][name]
	end)
end
H.instanceSignal = function(inst, name)
	signalStore[inst] = signalStore[inst] or {}
	signalStore[inst][name] = signalStore[inst][name] or Signal.new()
	return signalStore[inst][name]
end

---------------------------------------------------------------------------
-- 시간
---------------------------------------------------------------------------
local startClock = os.clock()
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return os.clock() - startClock + 1000
end)
H.raycast = nil -- (origin, direction, params) → 맞은 결과. 테스트가 바꿔 끼운다 (nil이면 아무것도 안 맞음)
roblox.implementMethod("Workspace", "Raycast", function(_, origin, direction, params)
	return H.raycast and H.raycast(origin, direction, params)
end)

---------------------------------------------------------------------------
-- WaitForChild, PivotTo, 신호들
---------------------------------------------------------------------------
for _, className in
	{ "ReplicatedStorage", "Folder", "Model", "Part", "ServerScriptService", "ServerStorage", "Workspace" }
do
	roblox.implementMethod(className, "WaitForChild", function(self, name, timeout)
		local started = os.clock()
		while true do
			local child = self:FindFirstChild(name)
			if child then
				return child
			end
			if os.clock() - started > (timeout or 5) then
				error("WaitForChild 시간 초과: " .. name)
			end
			task.wait(0.05)
		end
	end)
end
roblox.implementMethod("Model", "PivotTo", function(self, cf)
	local root = self.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = cf
	end
end)
roblox.implementMethod("Model", "GetPivot", function(self)
	local root = self.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
	return root and root.CFrame or CFrame.new()
end)
for _, c in { "Model", "Workspace" } do
	instanceSignal(c, "DescendantAdded")
	instanceSignal(c, "ChildAdded")
end
instanceSignal("RemoteEvent", "OnClientEvent")
for _, c in { "TextButton", "ImageButton" } do
	instanceSignal(c, "Activated")
	instanceSignal(c, "InputBegan")
end
instanceSignal("Part", "Touched")
roblox.implementMethod("RemoteEvent", "FireServer", function(self, ...)
	table.insert(H.log, { kind = self.Name, target = "server", payload = { ... } })
end)
for _, c in { "PlayerGui", "Folder", "Workspace", "Model" } do
	pcall(function()
		roblox.implementMethod(c, "GetAttributeChangedSignal", function()
			return Signal.new()
		end)
	end)
end
roblox.implementMethod("Lighting", "GetAttributeChangedSignal", function()
	return Signal.new()
end)
instanceSignal("RemoteEvent", "OnServerEvent")
instanceSignal("Humanoid", "Died")
instanceSignal("ProximityPrompt", "Triggered")
roblox.implementMethod("BasePart", "SetNetworkOwner", function() end)
roblox.implementMethod("Part", "SetNetworkOwner", function() end)

-- Humanoid 속성: Lune에는 기본값이 없어서 생성할 때 채운다 (아래 makeEnv의 Instance.new)
local HUMANOID_DEFAULTS = {
	Health = 100,
	MaxHealth = 100,
	WalkSpeed = 16,
	JumpHeight = 7.2,
	UseJumpPower = true,
	Jump = false,
	HipHeight = 2,
	DisplayName = "",
	BreakJointsOnDeath = true,
	RequiresNeck = true,
}
local function newInstance(className, ...)
	local inst = roblox.Instance.new(className, ...)
	if className == "Humanoid" then
		for k, v in HUMANOID_DEFAULTS do
			inst[k] = v
		end
	end
	return inst
end
H.newInstance = newInstance

-- 걷기 흉내: MoveTo를 부를 때마다 WalkSpeed * 0.3초 만큼 목표 쪽으로 이동
-- H.moveStep = nil이면 제자리 (막힌 봇 흉내)
H.moveStep = 0.3
roblox.implementMethod("Humanoid", "MoveTo", function(self, target)
	local model = self.Parent
	local root = model and (model.PrimaryPart or model:FindFirstChild("HumanoidRootPart"))
	if not root or not H.moveStep then
		return
	end
	local speed = self.WalkSpeed
	local pos = root.CFrame.Position
	local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	local step = speed * H.moveStep
	local newPos
	if flat.Magnitude <= step then
		newPos = Vector3.new(target.X, target.Y + 3, target.Z)
	else
		newPos = pos + flat.Unit * step
		newPos = Vector3.new(newPos.X, target.Y + 3, newPos.Z)
	end
	root.CFrame = CFrame.new(newPos)
end)
roblox.implementMethod("Humanoid", "Move", function() end)

-- 동작 재생 흉내: 불러온 동작 이름을 기록한다 (H.animLoads[Animator] = { 이름 = true })
H.animLoads = {}
H.animPlays = {}
roblox.implementMethod("Animator", "LoadAnimation", function(self, animation)
	H.animLoads[self] = H.animLoads[self] or {}
	H.animLoads[self][animation.Name] = animation.AnimationId
	local animator = self
	local track = { Length = 1, Looped = true, Priority = nil, Name = animation.Name }
	function track:Play()
		H.animPlays[animator] = H.animPlays[animator] or {}
		H.animPlays[animator][track.Name] = true
	end
	function track:Stop() end
	function track:AdjustSpeed() end
	function track:Destroy() end
	return track
end)

-- RemoteEvent: 서버 → 클라이언트 신호는 기록만
-- H.onFire(kind, target, payload)를 정하면 매번 호출된다 (검사용)
roblox.implementMethod("RemoteEvent", "FireAllClients", function(self, payload)
	table.insert(H.log, { kind = self.Name, target = "all", payload = payload })
	if H.onFire then
		H.onFire(self.Name, "all", payload)
	end
end)
roblox.implementMethod("RemoteEvent", "FireClient", function(self, player, payload)
	table.insert(H.log, { kind = self.Name, target = player, payload = payload })
	if H.onFire then
		H.onFire(self.Name, player, payload)
	end
end)

---------------------------------------------------------------------------
-- 서비스 가짜들
---------------------------------------------------------------------------
local place, workspace
function H.boot(placePath)
	place = roblox.deserializePlace(fs.readFile(placePath))
	H.place = place
	workspace = place:GetService("Workspace")
	H.workspace = workspace
end

local Players = {
	PlayerAdded = Signal.new(),
	PlayerRemoving = Signal.new(),
	CharacterAutoLoads = true,
	list = {},
}
function Players:GetPlayers()
	return table.clone(self.list)
end
function Players:CreateHumanoidModelFromDescription()
	error("시뮬레이터에는 아바타가 없음")
end
H.Players = Players

local tags = {}
local CollectionService = {}
function CollectionService:AddTag(inst, tag)
	tags[tag] = tags[tag] or {}
	table.insert(tags[tag], inst)
end
function CollectionService:GetTagged(tag)
	return tags[tag] or {}
end
function CollectionService:GetInstanceAddedSignal()
	return Signal.new()
end

local PhysicsService = { groups = {} }
function PhysicsService:IsCollisionGroupRegistered(n)
	return self.groups[n] ~= nil
end
function PhysicsService:RegisterCollisionGroup(n)
	self.groups[n] = true
end
function PhysicsService:CollisionGroupSetCollidable(a, b, v)
	H.collidable = { a, b, v }
end

local RunService = {}
function RunService:IsStudio()
	return true
end
function RunService:IsServer()
	return true
end
function RunService:IsClient()
	return false
end

local stores = {}
H.dataFailures = 0 -- 이 수만큼 다음 DataStore 호출을 실패시킴
local function maybeFail()
	if H.dataFailures > 0 then
		H.dataFailures -= 1
		error("가짜 DataStore 오류")
	end
end
local DataStoreService = {}
function DataStoreService:GetDataStore(name)
	stores[name] = stores[name] or {}
	local data = stores[name]
	return {
		GetAsync = function(_, key)
			maybeFail()
			task.wait(0.01)
			return data[key]
		end,
		UpdateAsync = function(_, key, fn)
			maybeFail()
			task.wait(0.01)
			data[key] = fn(data[key])
			return data[key]
		end,
	}
end
H.stores = stores

local PathfindingService = {}
function PathfindingService:CreatePath()
	local path = { Status = Enum.PathStatus.NoPath, from = nil, to = nil }
	function path:ComputeAsync(from, to)
		self.from, self.to = from, to
		self.Status = Enum.PathStatus.Success
	end
	function path:GetWaypoints()
		return {
			{ Position = self.from, Action = Enum.PathWaypointAction.Walk },
			{ Position = self.to, Action = Enum.PathWaypointAction.Walk },
		}
	end
	return path
end

H.bindToClose = {}
-- 올려 둔 3D 모델 묶음(NatureKit): 저장소의 원본 GLB에서 이름과 크기를 읽어 같은 모양의 MeshPart를 만든다.
-- H.assetFail = true면 불러오기 실패를 흉내 낸다. Roblox가 가져올 때의 배율은 알 수 없어 1이 아닌 값(3.5)으로 둔다.
local ASSET_FILES = { [137198123988218] = "kit", [108336183902267] = "palms" }
H.assetFail = false
H.assetSkip = nil -- 이 이름의 메시를 뺀다
local AssetService = {}
function AssetService:LoadAssetAsync(id)
	local file = ASSET_FILES[id]
	if H.assetFail or not file then
		error("HTTP 403 (가짜)")
	end
	local raw = fs.readFile("assets/nature/" .. file .. ".glb")
	local length = string.unpack("<I4", raw, 13)
	local gltf = serde.decode("json", raw:sub(21, 20 + length))
	local model = Instance.new("Model")
	for _, node in gltf.nodes do
		if node.name == H.assetSkip then
			continue
		end
		local mesh = gltf.meshes[node.mesh + 1]
		local box = gltf.accessors[mesh.primitives[1].attributes.POSITION + 1]
		local part = Instance.new("MeshPart")
		part.Name = node.name
		part.MeshId = "kit://" .. node.name
		part.Size = Vector3.new(box.max[1] - box.min[1], box.max[2] - box.min[2], box.max[3] - box.min[3]) * 3.5
		-- 실제 Roblox에서 확인한 모양(roblox-check): 메시마다 <이름>_Node 모델로 감싸고, Y축으로 반 바퀴 돌려 놓는다
		part.CFrame = CFrame.new(
			-(box.max[1] + box.min[1]) / 2 * 3.5,
			(box.max[2] + box.min[2]) / 2 * 3.5,
			-(box.max[3] + box.min[3]) / 2 * 3.5
		)
		local wrap = Instance.new("Model")
		wrap.Name = node.name .. "_Node"
		part.Parent = wrap
		wrap.Parent = model
	end
	return model
end

local fakeServices = {
	Players = Players,
	CollectionService = CollectionService,
	PhysicsService = PhysicsService,
	RunService = RunService,
	DataStoreService = DataStoreService,
	PathfindingService = PathfindingService,
	AssetService = AssetService,
}
local game = {}
function game:GetService(name)
	return fakeServices[name] or place:GetService(name)
end
-- 클라이언트 시뮬레이션 등에서 서비스를 바꿔 끼울 때
function H.overrideService(name, obj)
	fakeServices[name] = obj
end
function game:BindToClose(fn)
	table.insert(H.bindToClose, fn)
end

---------------------------------------------------------------------------
-- require: ModuleScript 인스턴스 → Source 실행
---------------------------------------------------------------------------
local RaycastParams = {
	new = function()
		return { FilterType = nil, FilterDescendantsInstances = {} }
	end,
}

-- Lune에서는 BasePart.Position(파생 속성)을 읽을 수 없어서 CFrame.Position으로 바꿔 읽는다
function H.rewrite(source)
	source = string.gsub(source, "(%f[%w_]root)%.Position", "%1.CFrame.Position")
	source = string.gsub(source, "(%f[%w_]marker)%.Position", "%1.CFrame.Position")
	return source
end

local moduleCache = {}
local function makeEnv(scriptInstance)
	local env = {}
	for k, v in roblox do
		env[k] = v
	end
	env.RaycastParams = RaycastParams
	env.Instance = { new = newInstance }
	env.TweenInfo = env.TweenInfo or {
		new = function(...)
			return { ... }
		end,
	}
	env.game = game
	env.workspace = workspace
	env.script = scriptInstance
	env.task = task
	env.warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			table.insert(parts, tostring((select(i, ...))))
		end
		local msg = table.concat(parts, " ")
		table.insert(H.warnings, msg)
		if H.verbose then
			print("[warn] " .. msg)
		end
	end
	env.print = function(...)
		if H.verbose then
			print(...)
		end
	end
	env.require = function(target)
		if moduleCache[target] == nil then
			local chunk = luau.load(H.rewrite(target.Source), {
				debugName = target:GetFullName(),
				environment = makeEnv(target),
			})
			moduleCache[target] = chunk()
		end
		return moduleCache[target]
	end
	return env
end

function H.require(instance)
	return makeEnv(instance).require(instance)
end

function H.runScript(scriptInstance)
	local chunk = luau.load(H.rewrite(scriptInstance.Source), {
		debugName = scriptInstance:GetFullName(),
		environment = makeEnv(scriptInstance),
	})
	chunk()
end

---------------------------------------------------------------------------
-- 가짜 플레이어
---------------------------------------------------------------------------
local nextUserId = 1000
function H.addPlayer(name)
	nextUserId += 1
	local attributes = {}
	local player = {
		Name = name,
		DisplayName = name,
		UserId = nextUserId,
		Parent = Players,
		Character = nil,
		CharacterAdded = Signal.new(),
		CameraMode = nil,
		CameraMinZoomDistance = 0,
		CameraMaxZoomDistance = 0,
	}
	function player:SetAttribute(k, v)
		attributes[k] = v
	end
	function player:GetAttribute(k)
		return attributes[k]
	end
	function player:HasAppearanceLoaded()
		return true
	end
	function player:LoadCharacter()
		if self.Character then
			self.Character:Destroy()
		end
		local model = Instance.new("Model")
		model.Name = self.Name
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = model
		local humanoid = newInstance("Humanoid")
		humanoid.Parent = model
		model.PrimaryPart = root
		-- 아바타 흉내: 머리·몸통과 장신구 (모자 1개, 머리카락 1개)
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(1.2, 1.2, 1.2)
		head.Parent = model
		local torso = Instance.new("Part")
		torso.Name = "UpperTorso"
		torso.Size = Vector3.new(2, 1.6, 1)
		torso.Parent = model
		local ownShirt = Instance.new("Shirt")
		ownShirt.Parent = model
		for accessoryName, accessoryType in { OwnHat = Enum.AccessoryType.Hat, OwnHair = Enum.AccessoryType.Hair } do
			local accessory = Instance.new("Accessory")
			accessory.Name = accessoryName
			accessory.AccessoryType = accessoryType
			accessory.Parent = model
		end
		-- 대기실 스폰에서 생성
		local spawn = workspace.Lobby.LobbySpawn
		root.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
		model.Parent = workspace
		self.Character = model
		self.CharacterAdded:Fire(model)
	end
	table.insert(Players.list, player)
	Players.PlayerAdded:Fire(player)
	return player
end

function H.removePlayer(player)
	local index = table.find(Players.list, player)
	if index then
		table.remove(Players.list, index)
	end
	Players.PlayerRemoving:Fire(player)
	player.Parent = nil
	if player.Character then
		player.Character:Destroy()
		player.Character = nil
	end
end

-- 클라이언트가 보낸 것처럼 RemoteEvent 발사
function H.clientFire(player, remoteName, ...)
	local remote = place:GetService("ReplicatedStorage").Remotes[remoteName]
	H.instanceSignal(remote, "OnServerEvent"):Fire(player, ...)
end

function H.events(kind, target)
	local list = {}
	for _, e in H.log do
		if e.kind == kind and (target == nil or e.target == target) then
			table.insert(list, e)
		end
	end
	return list
end

return H
