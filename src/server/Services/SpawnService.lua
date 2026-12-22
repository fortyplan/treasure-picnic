-- SpawnService: 출발선 배치, 카운트다운 중 이동 제한 (기획서 3.4절)
-- 참가자(사람·봇)를 같은 출발선의 10개 위치에 겹치지 않게 놓는다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)

local SpawnService = {}

local frozen = false
local startSlot: { [string]: number } = {} -- participantId → 출발 위치 번호

local function humanoidOf(participant): Humanoid?
	local model = if participant.isBot
		then participant.botModel
		else (participant.player and participant.player.Character)
	return model and model:FindFirstChildOfClass("Humanoid")
end

local function applyFreeze(participant)
	local humanoid = humanoidOf(participant)
	if not humanoid then
		return
	end
	if frozen then
		PlayerService.freezeMovement(humanoid)
	else
		PlayerService.applyMovement(humanoid, if participant.isBot then GameConfig.BOT.SPEED_RATIO else 1)
	end
end

function SpawnService.startCFrame(participantId: string): CFrame
	local positions = MapService.getStartPositions()
	local slot = startSlot[participantId] or 1
	return positions[((slot - 1) % #positions) + 1].CFrame
end

-- 출발 위치 번호를 무작위로 섞는다 (들어온 순서대로 왼쪽부터 서지 않게)
function SpawnService.shuffledSlots(count: number, positionCount: number): { number }
	local slots = {}
	for i = 1, math.max(count, positionCount) do
		slots[i] = i
	end
	-- 자리가 참가자보다 많으면 전체 자리 중에서 고른다
	for i = #slots, 2, -1 do
		local j = math.random(1, i)
		slots[i], slots[j] = slots[j], slots[i]
	end
	return slots
end

-- 출발 위치를 무작위로 배정하고 옮긴다
function SpawnService.placeAtStart()
	startSlot = {}
	local participants = ScoreService.list()
	local slots = SpawnService.shuffledSlots(#participants, #MapService.getStartPositions())
	for i, participant in participants do
		startSlot[participant.participantId] = slots[i]
		local cf = SpawnService.startCFrame(participant.participantId)
		if participant.isBot then
			if participant.botModel then
				participant.botModel:PivotTo(cf + Vector3.new(0, 3, 0))
			end
		elseif participant.player then
			PlayerService.teleportCharacter(participant.player, cf)
		end
	end
end

function SpawnService.setFrozen(value: boolean)
	frozen = value
	for _, participant in ScoreService.list() do
		applyFreeze(participant)
	end
end

function SpawnService.isFrozen(): boolean
	return frozen
end

-- 새로 생긴 캐릭터(사망 후 등)에 현재 제한 상태 적용
function SpawnService.refresh(participant)
	applyFreeze(participant)
end

-- taken: 여러 명을 한꺼번에 보낼 때 이미 나눠 준 대기실 자리 (겹치지 않게)
function SpawnService.sendToLobby(player: Player, taken: { [number]: boolean }?)
	PlayerService.teleportCharacter(player, MapService.lobbyCFrameFor(player, taken))
end

function SpawnService.sendAllHumansToLobby()
	local taken = {}
	for _, player in Players:GetPlayers() do
		SpawnService.sendToLobby(player, taken)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			PlayerService.applyMovement(humanoid)
		end
	end
end

return SpawnService
