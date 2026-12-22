-- AmbienceController: 지금 있는 장소에 어울리는 배경 소리 (기획서 4.11절)
-- 소리 목록은 shared/AmbienceConfig.lua. 장소나 시간대가 바뀌면 서서히 줄이고 새 소리를 서서히 키운다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AmbienceConfig = require(ReplicatedStorage:WaitForChild("Shared").AmbienceConfig)
local ClientState = require(script.Parent.Parent.ClientState)

local AmbienceController = {}

local folder: Folder
local currentKey: string? = nil
local token = 0 -- 장소가 바뀌면 이전 장소의 "가끔 나는 소리" 반복을 멈춘다
local playing: { Sound } = {}

local function fade(sound: Sound, volume: number)
	TweenService:Create(sound, TweenInfo.new(AmbienceConfig.FADE_SECONDS), { Volume = volume }):Play()
end

local function stopAll()
	local old = playing
	playing = {}
	for _, sound in old do
		fade(sound, 0)
		task.delay(AmbienceConfig.FADE_SECONDS + 0.1, function()
			sound:Destroy()
		end)
	end
end

local function makeSound(layer): Sound
	local sound = Instance.new("Sound")
	sound.Name = layer.name
	sound.SoundId = layer.id
	sound.PlaybackSpeed = layer.speed or 1
	if layer.lowCut then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = -40
		eq.MidGain = 0
		eq.HighGain = 0
		eq.Parent = sound
	end
	sound.Parent = folder
	table.insert(playing, sound)
	return sound
end

local function startLayer(layer)
	local sound = makeSound(layer)
	local every = layer.every
	if not every then
		sound.Looped = true
		sound.Volume = 0
		sound:Play()
		fade(sound, layer.volume)
		return
	end
	local my = token
	task.spawn(function()
		task.wait(1 + math.random() * every.Min)
		while my == token do
			sound.Volume = layer.volume * (0.6 + math.random() * 0.4)
			sound.PlaybackSpeed = (layer.speed or 1) * (0.92 + math.random() * 0.16)
			sound:Play()
			task.wait(every.Min + math.random() * (every.Max - every.Min))
		end
	end)
end

local function refresh()
	local round = ClientState.round
	-- mapId는 신호에 없을 때도 있어서 서버가 정한 CurrentMap 값도 본다
	local mapId = round.mapId or workspace:GetAttribute("CurrentMap")
	local place = AmbienceConfig.placeFor(round.state, ClientState.isInRound(), mapId)
	local key = if place then place .. "/" .. (if round.timeOfDay == "Night" then "Night" else "Day") else nil
	if key == currentKey then
		return
	end
	currentKey = key
	token += 1
	stopAll()
	for _, layer in (place and AmbienceConfig.PLACES[place]) or {} do
		if AmbienceConfig.plays(layer, round.timeOfDay) then
			startLayer(layer)
		end
	end
end

function AmbienceController.current(): string?
	return currentKey
end

function AmbienceController.init()
	folder = Instance.new("Folder")
	folder.Name = "TP_Ambience"
	folder.Parent = SoundService
	ClientState.onRound(refresh)
	-- InRound 값은 라운드 신호보다 늦게 올 수 있다
	game:GetService("Players").LocalPlayer:GetAttributeChangedSignal("InRound"):Connect(refresh)
	refresh()
end

return AmbienceController
