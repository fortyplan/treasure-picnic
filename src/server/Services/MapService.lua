-- MapService: 맵 준비와 시간대(낮·노을·밤) 관리 (기획서 4.3절)
--
--   * 서버 시작 시 대기실과 공원 골격을 준비한다 (Workspace에 없으면 MapBuilder로 만든다)
--   * 소품 배치(Layout)와 보물 후보 지점을 ServerStorage에 준비한다 (LayoutBuilder)
--   * 라운드마다 소품 배치를 고른다 (직전 라운드와 다른 배치)
--   * 시간대(낮·노을·밤)를 바꾼다

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local Modules = script.Parent.Parent.Modules
local MapBuilder = require(Modules.MapBuilder)
local LayoutBuilder = require(Modules.LayoutBuilder)
local ServerStorage = game:GetService("ServerStorage")
local LightingPresets = require(Modules.LightingPresets)

local MapService = {}

local currentTimeOfDay: string? = nil
local currentLayout: number? = nil

-- Studio 기본 템플릿(Baseplate)의 바닥판과 스폰은 공원과 겹치므로 실행 중에는 치운다.
-- 편집 중인 place 파일은 건드리지 않는다 (실행 중 복사본만 바뀐다).
local function removeTemplateLeftovers()
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		warn(
			"[MapService] 기본 Baseplate가 있어 이번 실행에서만 제거합니다. place 파일에서 지워 두면 이 메시지가 사라집니다."
		)
		baseplate:Destroy()
	end
	for _, child in workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			warn(
				"[MapService] 대기실 밖의 SpawnLocation("
					.. child.Name
					.. ")을 이번 실행에서만 제거합니다."
			)
			child:Destroy()
		end
	end
end

local function ensureEffect(className: string, name: string): Instance
	local effect = Lighting:FindFirstChild(name)
	if not effect or not effect:IsA(className) then
		effect = Instance.new(className)
		effect.Name = name
		effect.Parent = Lighting
	end
	return effect
end

local function applyPreset(preset)
	for key, value in preset.lighting do
		(Lighting :: any)[key] = value
	end
	local atmosphere = ensureEffect("Atmosphere", "TP_Atmosphere")
	for key, value in preset.atmosphere do
		(atmosphere :: any)[key] = value
	end
	local colorCorrection = ensureEffect("ColorCorrectionEffect", "TP_ColorCorrection")
	for key, value in preset.colorCorrection do
		(colorCorrection :: any)[key] = value
	end
	for _, light in CollectionService:GetTagged("NightLight") do
		if light:IsA("Light") then
			light.Enabled = preset.nightLights
		end
	end
end

function MapService.getTimeOfDay(): string?
	return currentTimeOfDay
end

-- 시간대를 바꾼다. 서버의 Lighting은 모든 클라이언트에 복제되므로 모두 같은 시간대를 본다.
function MapService.setTimeOfDay(name: string): boolean
	local preset = LightingPresets[name]
	if not preset then
		warn("[MapService] 알 수 없는 시간대: " .. tostring(name))
		return false
	end
	applyPreset(preset)
	currentTimeOfDay = name
	-- 클라이언트 UI가 읽을 수 있게 속성으로 남긴다
	Lighting:SetAttribute("TimeOfDay", name)
	print(("[MapService] 시간대: %s (%s)"):format(preset.displayName, name))
	return true
end

-- 라운드용: 무작위 시간대 (Task 4에서 Preparing 단계가 호출)
function MapService.pickRandomTimeOfDay(): string
	local options = GameConfig.TIME_OF_DAY
	local name = options[math.random(1, #options)]
	MapService.setTimeOfDay(name)
	return name
end

function MapService.getStartPositions(): { BasePart }
	local park = workspace.Maps.PicnicPark
	local list = park.StartLine.StartPositions:GetChildren()
	table.sort(list, function(a, b)
		return (a:GetAttribute("StartIndex") or 0) < (b:GetAttribute("StartIndex") or 0)
	end)
	return list
end

function MapService.getSafeSpawn(): BasePart
	return workspace.Maps.PicnicPark.StartLine.SafeSpawn
end

function MapService.getLobbySpawn(): BasePart
	return workspace.Lobby.LobbySpawn
end

-- 소품 배치를 공원에 꺼내 놓는다 (이전 배치는 치움)
function MapService.applyLayout(index: number)
	local park = workspace.Maps.PicnicPark
	local active = park:FindFirstChild("ActiveLayout")
	if not active then
		active = Instance.new("Folder")
		active.Name = "ActiveLayout"
		active.Parent = park
	end
	active:ClearAllChildren()
	local source = ServerStorage.Layouts:FindFirstChild("Layout" .. index)
	if source and source:FindFirstChild("Props") then
		for _, prop in source.Props:GetChildren() do
			prop:Clone().Parent = active
		end
	end
	currentLayout = index
	print(("[MapService] 소품 배치: Layout%d"):format(index))
end

-- 직전 라운드와 다른 배치를 무작위로 고른다
function MapService.pickNextLayout(): number
	local count = LayoutBuilder.layoutCount()
	local options = {}
	for i = 1, count do
		if i ~= currentLayout or count == 1 then
			table.insert(options, i)
		end
	end
	local index = options[math.random(1, #options)]
	MapService.applyLayout(index)
	return index
end

function MapService.getLayout(): number?
	return currentLayout
end

-- 이번 배치에서 쓸 수 있는 보물 후보 지점 (고정 + 배치별)
function MapService.getSpawnCandidates()
	local list = LayoutBuilder.readSpawnPoints(ServerStorage.TreasureSpawns.Fixed)
	if currentLayout then
		local layout = ServerStorage.Layouts:FindFirstChild("Layout" .. currentLayout)
		if layout and layout:FindFirstChild("SpawnPoints") then
			for _, point in LayoutBuilder.readSpawnPoints(layout.SpawnPoints) do
				table.insert(list, point)
			end
		end
	end
	return list
end

function MapService.init()
	removeTemplateLeftovers()
	MapBuilder.build()
	LayoutBuilder.build()
	MapService.pickNextLayout()
	MapService.pickRandomTimeOfDay()
end

return MapService
