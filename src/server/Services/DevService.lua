-- DevService: Studio 테스트 전용 명령 (시간대 전환, 다음 판 맵 지정, 순간이동, 단계 건너뛰기)
--
-- RunService:IsStudio()가 true일 때만 켜진다. 게시된 실제 게임에서는 아무 일도 하지 않는다.
-- 클라이언트 DevPanelController의 버튼이 DevCommand RemoteEvent로 요청을 보낸다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local RoundService = require(Services.RoundService)

local DevService = {}

local function teleport(player: Player, where: string)
	if where == "Lobby" then
		PlayerService.teleportCharacter(player, MapService.getLobbySpawn().CFrame)
	elseif where == "StartLine" then
		local positions = MapService.getStartPositions()
		local index = (player.UserId % #positions) + 1
		PlayerService.teleportCharacter(player, positions[index].CFrame)
	elseif where == "SafeSpawn" then
		PlayerService.teleportCharacter(player, MapService.getSafeSpawn().CFrame)
	end
end

local function onDevCommand(player: Player, action: unknown, value: unknown)
	if typeof(action) ~= "string" or typeof(value) ~= "string" then
		return
	end
	if action == "SetTimeOfDay" then
		if table.find(GameConfig.TIME_OF_DAY, value) then
			MapService.setTimeOfDay(value)
		end
	elseif action == "NextMap" then
		if table.find(MapService.getMapIds(), value) then
			MapService.forceNextMap(value)
		end
	elseif action == "Teleport" then
		teleport(player, value)
	elseif action == "SkipStage" then
		RoundService.devSkip()
	end
end

function DevService.init()
	if not (RunService:IsStudio() and GameConfig.DEV.ENABLE_DEV_PANEL) then
		return
	end
	Remotes.get("DevCommand").OnServerEvent:Connect(onDevCommand)
	print("[DevService] Studio 테스트 명령 켜짐")
end

return DevService
