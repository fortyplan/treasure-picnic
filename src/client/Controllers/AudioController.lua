-- AudioController: 효과음 재생 (기획서 5.2, 6.5, 9.2절)
-- 소리 ID는 shared/AudioConfig.lua에서 바꾼다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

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

-- 계속 나는 소리(박수, 환호성)를 틀고, 서서히 끄는 함수를 돌려준다
function AudioController.start(name: string, looped: boolean?): () -> ()
	local base = getSound(name)
	if not base then
		return function() end
	end
	local sound = base:Clone()
	sound.Name = name .. "Playing"
	sound.Looped = looped == true
	sound.Parent = base.Parent
	sound:Play()
	return function()
		TweenService:Create(sound, TweenInfo.new(0.8), { Volume = 0 }):Play()
		task.delay(0.9, function()
			sound:Destroy()
		end)
	end
end

-- 처음 재생할 때 늦게 나지 않도록 미리 받아 둔다
function AudioController.preload()
	local sounds = {}
	for name in AudioConfig do
		table.insert(sounds, getSound(name))
	end
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(sounds)
		end)
	end)
end

return AudioController
