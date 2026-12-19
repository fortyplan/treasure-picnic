-- AudioController: 효과음 재생 (기획서 5.2, 6.5, 9.2절)
-- 소리 ID는 shared/AudioConfig.lua에서 바꾼다. 지금은 Roblox 기본 내장 소리를 임시로 쓴다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local AudioConfig = require(ReplicatedStorage:WaitForChild("Shared").AudioConfig)

local AudioController = {}

local folder: Folder? = nil
local cache: { [string]: Sound } = {}

local function getSound(name: string): Sound?
	if cache[name] then
		return cache[name]
	end
	local info = AudioConfig[name]
	if not info then
		return nil
	end
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "TP_Sounds"
		folder.Parent = SoundService
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = info.id
	sound.Volume = info.volume or 0.5
	sound.PlaybackSpeed = info.speed or 1
	sound.Parent = folder
	cache[name] = sound
	return sound
end

function AudioController.play(name: string)
	local sound = getSound(name)
	if sound then
		SoundService:PlayLocalSound(sound)
	end
end

return AudioController
