-- MapService: 맵 준비와 시간대(낮·노을·밤) 관리 (기획서 4.3절)
--
--   * 서버 시작 시 대기실과 모든 맵 골격을 준비한다 (Workspace에 없으면 MapRegistry로 만든다)
--   * 맵마다 소품 배치(Layout)와 보물 후보 지점을 ServerStorage에 준비한다 (LayoutBuilder)
--   * 라운드마다 맵을 무작위로 고르고 (기획서 v1.4), 그 맵의 소품 배치를 고른다 (같은 맵이면 직전과 다른 배치)
--   * 시간대(낮·노을·밤)를 바꾼다

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local Modules = script.Parent.Parent.Modules
local MapRegistry = require(Modules.MapRegistry)
local LayoutBuilder = require(Modules.LayoutBuilder)
local ServerStorage = game:GetService("ServerStorage")
local LightingPresets = require(Modules.LightingPresets)
local TerrainBuilder = require(Modules.TerrainBuilder)

local MapService = {}

local currentTimeOfDay: string? = nil
local currentLayout: number? = nil
local currentMapId: string = MapRegistry.MAPS[1].def.ID
local forcedNextMap: string? = nil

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

-- 맵별 조명 보정: 맵 정의(def.LIGHTING[시간대])에 있는 값만 시간대 기본값 위에 덮어쓴다
-- (예: 해변 낮은 모래가 하얗게 떠서 쪽지가 안 보이므로 조금 어둡게)
local function applyPreset(preset, name: string)
	local def = MapRegistry.get(currentMapId)
	local tweak = def and def.LIGHTING and def.LIGHTING[name] or {}
	local function apply(target: Instance, base, override)
		for key, value in base do
			(target :: any)[key] = if override and override[key] ~= nil then override[key] else value
		end
	end
	apply(Lighting, preset.lighting, tweak.lighting)
	apply(ensureEffect("Atmosphere", "TP_Atmosphere"), preset.atmosphere, tweak.atmosphere)
	apply(ensureEffect("ColorCorrectionEffect", "TP_ColorCorrection"), preset.colorCorrection, tweak.colorCorrection)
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
	applyPreset(preset, name)
	currentTimeOfDay = name
	-- 클라이언트 UI가 읽을 수 있게 속성으로 남긴다
	Lighting:SetAttribute("TimeOfDay", name)
	print(("[MapService] 시간대: %s (%s)"):format(preset.displayName, name))
	return true
end

-- 라운드용: 무작위 시간대 (Task 4에서 Preparing 단계가 호출)
-- 실제 시각과는 상관없다. 같은 시간대가 계속 나와 "늘 밤"처럼 느껴지지 않게 직전 판과는 다른 것 중에서 고른다.
function MapService.pickRandomTimeOfDay(): string
	local options = {}
	for _, name in GameConfig.TIME_OF_DAY do
		if name ~= currentTimeOfDay or #GameConfig.TIME_OF_DAY == 1 then
			table.insert(options, name)
		end
	end
	local name = options[math.random(1, #options)]
	MapService.setTimeOfDay(name)
	return name
end

-- 이번 판 맵의 좌표 기준 (MapLayout, BeachLayout 등)
function MapService.getMapDef()
	return MapRegistry.get(currentMapId)
end

function MapService.getMapId(): string
	return currentMapId
end

function MapService.getMapIds(): { string }
	return MapRegistry.ids()
end

function MapService.getMapFolder(): Instance
	return workspace.Maps[currentMapId]
end

function MapService.getStartPositions(): { BasePart }
	local list = MapService.getMapFolder().StartLine.StartPositions:GetChildren()
	table.sort(list, function(a, b)
		return (a:GetAttribute("StartIndex") or 0) < (b:GetAttribute("StartIndex") or 0)
	end)
	return list
end

function MapService.getSafeSpawn(): BasePart
	return MapService.getMapFolder().StartLine.SafeSpawn
end

function MapService.getLobbySpawn(): BasePart
	return workspace.Lobby.LobbySpawn
end

-- 대기실 시작 자리 목록 (이름순 = 가운데부터). 없으면 발판 하나.
function MapService.getLobbySpots(): { BasePart }
	local list = {}
	local folder = workspace.Lobby:FindFirstChild("LobbySpots")
	if folder then
		for _, spot in folder:GetChildren() do
			if spot:IsA("BasePart") then
				table.insert(list, spot)
			end
		end
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
	end
	if #list == 0 then
		table.insert(list, MapService.getLobbySpawn())
	end
	return list
end

local SPOT_CLEAR_RADIUS = 2.5 -- 이 안에 다른 사람이 서 있으면 그 자리는 찬 것

-- 대기실에서 player가 설 자리. 다른 사람이 서 있지 않은 자리 중 가장 앞(가운데) 자리.
-- taken: 같은 순간에 여러 명을 옮길 때 이미 나눠 준 자리 번호 (그 번호를 채워 준다)
function MapService.lobbyCFrameFor(player: Player?, taken: { [number]: boolean }?): CFrame
	local spots = MapService.getLobbySpots()
	local others = {}
	for _, other in Players:GetPlayers() do
		local character = other ~= player and other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			table.insert(others, root.CFrame.Position)
		end
	end
	local best, bestCrowd = 1, math.huge
	for i, spot in spots do
		if not (taken and taken[i]) then
			local pos = spot.CFrame.Position
			local crowd = 0
			for _, o in others do
				if Vector3.new(o.X - pos.X, 0, o.Z - pos.Z).Magnitude < SPOT_CLEAR_RADIUS then
					crowd += 1
				end
			end
			if crowd == 0 then
				best, bestCrowd = i, 0
				break
			elseif crowd < bestCrowd then
				best, bestCrowd = i, crowd
			end
		end
	end
	if taken then
		taken[best] = true
	end
	return spots[best].CFrame
end

local function activeFolder(mapId: string): Instance?
	local maps = workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(mapId)
	if not map then
		return nil
	end
	local active = map:FindFirstChild("ActiveLayout")
	if not active then
		active = Instance.new("Folder")
		active.Name = "ActiveLayout"
		active.Parent = map
	end
	return active
end

local function layoutSource(index: number): Instance?
	local layouts = LayoutBuilder.mapFolder(currentMapId):FindFirstChild("Layouts")
	return layouts and layouts:FindFirstChild("Layout" .. index)
end

-- 소품 배치를 이번 맵에 꺼내 놓는다 (이전 배치는 치움)
function MapService.applyLayout(index: number)
	local active = activeFolder(currentMapId) :: Instance
	active:ClearAllChildren()
	local source = layoutSource(index)
	if source and source:FindFirstChild("Props") then
		for _, prop in source.Props:GetChildren() do
			prop:Clone().Parent = active
		end
	end
	currentLayout = index
	print(("[MapService] 소품 배치: %s Layout%d"):format(currentMapId, index))
end

-- 이번 판 맵을 정한다. 다른 맵에 꺼내 둔 소품은 치운다.
function MapService.setMap(mapId: string): boolean
	if not MapRegistry.get(mapId) then
		warn("[MapService] 알 수 없는 맵: " .. tostring(mapId))
		return false
	end
	if mapId ~= currentMapId then
		local oldActive = activeFolder(currentMapId)
		if oldActive then
			oldActive:ClearAllChildren()
		end
		currentMapId = mapId
		currentLayout = nil
		if currentTimeOfDay then
			applyPreset(LightingPresets[currentTimeOfDay], currentTimeOfDay) -- 맵별 조명 보정 다시 적용
		end
	end
	TerrainBuilder.applyWater(MapRegistry.get(mapId)) -- 과자 나라에서는 물이 초콜릿색
	workspace:SetAttribute("CurrentMap", mapId)
	print("[MapService] 이번 맵: " .. mapId)
	return true
end

-- 개발 테스트용: 다음 판 맵을 지정한다 (DevService, 시뮬레이션)
function MapService.forceNextMap(mapId: string?)
	forcedNextMap = mapId
	workspace:SetAttribute("NextMap", mapId)
end

-- 라운드용: 맵 목록에서 무작위로 하나 (기획서 v1.4)
function MapService.pickNextMap(): string
	local ids = MapRegistry.ids()
	local mapId = forcedNextMap or ids[math.random(1, #ids)]
	MapService.forceNextMap(nil)
	MapService.setMap(mapId)
	return mapId
end

-- 이번 맵에서 직전 라운드와 다른 배치를 무작위로 고른다
function MapService.pickNextLayout(): number
	local count = math.max(LayoutBuilder.layoutCount(currentMapId), 1)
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

-- 이번 맵·배치에서 쓸 수 있는 보물 후보 지점 (고정 + 배치별)
function MapService.getSpawnCandidates()
	local data = LayoutBuilder.mapFolder(currentMapId)
	local fixed = data:FindFirstChild("Fixed")
	local list = if fixed then LayoutBuilder.readSpawnPoints(fixed) else {}
	if currentLayout then
		local layout = layoutSource(currentLayout)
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
	-- 개발 패널이 맵 버튼을 만들 때 읽는다
	workspace:SetAttribute("MapIds", table.concat(MapRegistry.ids(), ","))
	MapRegistry.buildAll()
	LayoutBuilder.buildAll()
	MapService.pickNextMap()
	MapService.pickNextLayout()
	MapService.pickRandomTimeOfDay()
end

return MapService
