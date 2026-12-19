-- MapService: 맵 준비와 시간대(낮·노을·밤) 관리 (기획서 4.3절)
--
-- Task 1 범위
--   * 서버 시작 시 대기실과 공원 골격을 준비한다 (Workspace에 없으면 MapBuilder로 만든다)
--   * 시간대를 바꾸는 setTimeOfDay / pickRandomTimeOfDay 제공
-- Task 2에서 소품 배치(Layout) 순환이 여기에 추가된다.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local Modules = script.Parent.Parent.Modules
local MapBuilder = require(Modules.MapBuilder)
local LightingPresets = require(Modules.LightingPresets)

local MapService = {}

local currentTimeOfDay: string? = nil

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

function MapService.init()
	removeTemplateLeftovers()
	MapBuilder.build()
	MapService.pickRandomTimeOfDay()
end

return MapService
