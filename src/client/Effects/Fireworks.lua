-- Fireworks: 특별 쪽지를 찾으면 터지는 폭죽 (기획서 6.6절)
-- 이 클라이언트에만 만드는 파트라서 서버·다른 사람에게 복제되지 않는다.
-- 모두의 화면에서 각자 같은 자리에 폭죽을 띄운다 (TreasureCollected에 주운 자리가 온다).
--
--   Fireworks.launch(center, { count, radius, height, timeScale, delay })
--     center    폭죽을 둘러 쏠 가운데 (주운 자리)
--     count     몇 발 (기본 4)
--     radius    가운데에서 얼마나 떨어진 곳에서 쏘는지 (기본 8~14)
--     height    얼마나 높이 올라가서 터지는지 (기본 22~30)
--     timeScale 1이면 보통 속도, 0.4면 느린 화면 (슬로우모션 장면용)
--     delay     첫 발 전 기다림 (실제 초)
--
--   Fireworks.skyShow(center, half, { duration, shells })
--     맵 하늘 전체에서 크게 터지는 불꽃놀이 (약 12초, 마지막에 한꺼번에 터지는 피날레)
--     center/half  맵 가운데와 반 너비 (서버가 보내 준다)
--
--   Fireworks.slowFor(seconds, scale)  그동안 새로 쏘는 폭죽은 느리게 (특별 쪽지 장면의 슬로우모션)
--
-- 휴대폰(UIKit.isCompact)에서는 폭죽 수와 불꽃 알갱이 수를 줄인다.

local UIKit = require(script.Parent.Parent.UI.UIKit)

local Fireworks = {}

local generation = 0 -- clear()마다 올라간다. 예약된 폭죽은 자기 세대가 아니면 쏘지 않는다
local flatSounds: { Sound } = {}
local slowUntil = 0
local slowScale = 1
local activeLights = 0
local MAX_LIGHTS = 4 -- 동시에 번쩍이는 빛은 이만큼만 (휴대폰 부담)

-- 휴대폰은 알갱이를 줄인다
local function density(): number
	local ok, compact = pcall(UIKit.isCompact)
	return if ok and compact then 0.65 else 1
end

function Fireworks.slowFor(seconds: number, scale: number)
	slowUntil = os.clock() + seconds
	slowScale = math.clamp(scale, 0.1, 1)
end

function Fireworks.stopSlow()
	slowUntil = 0
end

local function currentScale(base: number): number
	return if os.clock() < slowUntil then math.min(base, slowScale) else base
end

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
-- 소리 (Roblox 공식 무료 음원, ProSoundEffects). 폭발음(전쟁 소리) 대신 축제 불꽃놀이 소리
--   CRACKLE: 불꽃이 터진 뒤 "타닥타닥" 반짝이는 소리 (터질 때마다, 그 자리에서)
--   WHISTLE: "피융~" 하고 올라가는 소리 묶음 (불꽃놀이 시작할 때 한 번)
--   SHOW:    멀리서 "펑… 펑…" 이어지는 불꽃놀이 분위기 (불꽃놀이 내내 낮게)
local CRACKLE_SOUNDS = { "rbxassetid://9114447277", "rbxassetid://9114447275", "rbxassetid://9114447505" }
local WHISTLE_SOUND = "rbxassetid://9114447178"
local SHOW_SOUND = "rbxassetid://9112780875"
local CHEER_SOUND = "rbxassetid://9112766176" -- 피날레 때 사람들 "와~" (시상식 환호와 같은 음원)

-- 진한 폭죽 색 (안쪽 알갱이, 흘러내리는 반짝이). 흰색은 넣지 않는다:
-- 알갱이가 겹치면 빛이 더해져서 옅은 색은 하얗게 날아가 보인다
Fireworks.PALETTE = {
	{ Color3.fromRGB(255, 40, 70), Color3.fromRGB(255, 190, 40) }, -- 빨강 + 금색
	{ Color3.fromRGB(40, 140, 255), Color3.fromRGB(80, 230, 255) }, -- 파랑 + 하늘
	{ Color3.fromRGB(60, 225, 70), Color3.fromRGB(230, 255, 60) }, -- 초록 + 연두
	{ Color3.fromRGB(170, 50, 255), Color3.fromRGB(255, 70, 200) }, -- 보라 + 분홍
	{ Color3.fromRGB(255, 130, 0), Color3.fromRGB(255, 220, 30) }, -- 주황 + 노랑
	{ Color3.fromRGB(255, 50, 170), Color3.fromRGB(140, 90, 255) }, -- 분홍 + 보라
	{ Color3.fromRGB(0, 210, 200), Color3.fromRGB(60, 120, 255) }, -- 청록 + 파랑
}

export type Options = {
	count: number?,
	radius: NumberRange?,
	height: NumberRange?,
	timeScale: number?,
	delay: number?,
}

local folder: Folder? = nil
local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "FireworksLocal"
	f.Parent = workspace
	folder = f
	return f
end

function Fireworks.getFolder(): Folder?
	return folder
end

local function ghostPart(name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	return p
end

local function playSound(parent: Instance, id: string, volume: number, speed: number, far: boolean?)
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = volume
		s.PlaybackSpeed = speed
		-- 하늘 높이 터지는 큰 폭죽은 맵 어디서나 들리게
		s.RollOffMaxDistance = if far then 1000 else 400
		s.RollOffMinDistance = if far then 140 else 25
		s.Parent = parent
		s:Play()
	end)
end

-- 화면 전체에 들리는 소리 (자리 없음). seconds가 지나면 1초 동안 줄이고 지운다
local function playFlat(id: string, volume: number, speed: number, seconds: number)
	pcall(function()
		local sound = Instance.new("Sound")
		sound.Name = "FireworksShowSound"
		sound.SoundId = id
		sound.Volume = volume
		sound.PlaybackSpeed = speed
		sound.Parent = game:GetService("SoundService")
		sound:Play()
		table.insert(flatSounds, sound)
		task.delay(seconds, function()
			for i = 1, 10 do
				if not sound.Parent then
					return -- 이미 정리됨
				end
				sound.Volume = volume * (1 - i / 10)
				task.wait(0.1)
			end
			sound:Destroy()
		end)
	end)
end

local function rand(range: NumberRange): number
	return range.Min + math.random() * (range.Max - range.Min)
end

-- size 1 = 가까운 작은 폭죽, 3쯤 = 하늘을 덮는 큰 불꽃
local function burst(at: Vector3, colors: { Color3 }, timeScale: number, size: number?)
	local k = size or 1
	local big = k > 1.5
	local dense = density()
	local holder = ghostPart("Burst", CFrame.new(at), Vector3.new(0.2, 0.2, 0.2) * k)
	holder.Transparency = 1
	holder.Parent = getFolder()

	local main = Instance.new("ParticleEmitter")
	main.Name = "Sparks"
	main.Texture = SPARK_TEXTURE
	-- 거의 끝까지 한 가지 진한 색, 꺼질 때 두 번째 색으로
	main.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors[1]),
		ColorSequenceKeypoint.new(0.75, colors[1]),
		ColorSequenceKeypoint.new(1, colors[2]),
	})
	-- 빛 더하기를 줄여서 겹쳐도 색이 하얗게 날아가지 않게 (대신 밝기를 올린다)
	main.LightEmission = if big then 0.25 else 0.5
	pcall(function()
		main.Brightness = if big then 2.2 else 1.6
	end)
	main.LightInfluence = 0
	main.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9 * k),
		NumberSequenceKeypoint.new(0.7, 0.5 * k),
		NumberSequenceKeypoint.new(1, 0),
	})
	main.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	main.Lifetime = if big then NumberRange.new(2.2, 3) else NumberRange.new(1.3, 1.9)
	main.Speed = NumberRange.new(20 * k, 26 * k)
	main.Drag = if big then 1.9 else 2.6
	main.Acceleration = Vector3.new(0, if big then -9 else -5, 0)
	main.SpreadAngle = Vector2.new(180, 180)
	main.Rate = 0
	main.TimeScale = timeScale
	if big then
		-- 공 모양으로 동그랗게 퍼지게 (작은 구 겉면에서 바깥으로)
		pcall(function()
			main.Shape = Enum.ParticleEmitterShape.Sphere
			main.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			main.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		end)
	end
	main.Parent = holder
	main:Emit(math.floor((if big then 150 else 90) * dense))

	-- 반짝이며 떨어지는 잔불
	local glitter = Instance.new("ParticleEmitter")
	glitter.Name = "Glitter"
	glitter.Texture = SPARK_TEXTURE
	glitter.Color = ColorSequence.new(colors[2])
	glitter.LightEmission = 0.4
	pcall(function()
		glitter.Brightness = 2
	end)
	glitter.LightInfluence = 0
	glitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 * k), NumberSequenceKeypoint.new(1, 0) })
	glitter.Lifetime = if big then NumberRange.new(3, 4.2) else NumberRange.new(1.8, 2.6)
	glitter.Speed = NumberRange.new(6 * k, 11 * k)
	glitter.Drag = 1.5
	glitter.Acceleration = Vector3.new(0, if big then -6 else -7, 0) -- 큰 불꽃은 버드나무처럼 천천히 흘러내린다
	glitter.SpreadAngle = Vector2.new(180, 180)
	glitter.Rate = 0
	glitter.TimeScale = timeScale
	glitter.Parent = holder
	glitter:Emit(math.floor((if big then 70 else 45) * dense))

	-- 터지는 순간 주변이 번쩍 (동시에 너무 많이 켜지지 않게)
	local flash: PointLight? = nil
	if activeLights < MAX_LIGHTS then
		activeLights += 1
		local light = Instance.new("PointLight")
		light.Color = colors[1]
		light.Range = math.min(45 * k, 60)
		light.Brightness = 6
		light.Shadows = false
		light.Parent = holder
		flash = light
	end

	playSound(
		holder,
		CRACKLE_SOUNDS[math.random(1, #CRACKLE_SOUNDS)],
		if big then 1.6 else 0.9,
		(0.9 + math.random() * 0.2) * (0.55 + 0.45 * timeScale),
		big
	)

	if flash then
		task.spawn(function()
			local t0 = os.clock()
			local fade = 0.7 / timeScale
			while holder.Parent do
				local a = (os.clock() - t0) / fade
				if a >= 1 then
					break
				end
				flash.Brightness = 6 * (1 - a) * (1 - a)
				task.wait()
			end
			if holder.Parent then
				flash.Brightness = 0
			end
			activeLights -= 1
		end)
	end
	task.delay((if big then 4.6 else 3.2) / timeScale, function()
		holder:Destroy()
	end)
end

local function rocket(start: Vector3, apex: Vector3, colors: { Color3 }, baseScale: number, size: number?)
	local k = size or 1
	local timeScale = currentScale(baseScale)
	local ball = ghostPart("Rocket", CFrame.new(start), Vector3.new(0.45, 0.45, 0.45) * math.sqrt(k))
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = colors[2]
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.2 * k, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.2 * k, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(colors[2], colors[1])
	trail.LightEmission = 0.5
	trail.Lifetime = 0.45 / timeScale
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.FaceCamera = true
	trail.Parent = ball
	ball.Parent = getFolder()

	local flight = (if k > 1.5 then 1.7 else 0.95) / timeScale
	local t0 = os.clock()
	while ball.Parent do
		local a = math.min(1, (os.clock() - t0) / flight)
		-- 처음엔 빠르게, 꼭대기에서 느려진다. 살짝 흔들리며 올라감
		local e = 1 - (1 - a) * (1 - a)
		local wobble = Vector3.new(math.sin(a * 17) * 0.25 * k, 0, math.cos(a * 13) * 0.25 * k)
		ball.CFrame = CFrame.new(start:Lerp(apex, e) + wobble * (1 - a))
		if a >= 1 then
			break
		end
		task.wait()
	end
	if not ball.Parent then
		return -- 그사이 정리됨 (라운드 끝)
	end
	ball.Transparency = 1
	burst(apex, colors, timeScale, k)
	task.delay(trail.Lifetime + 0.1, function()
		ball:Destroy()
	end)
end

function Fireworks.launch(center: Vector3, options: Options?)
	local o: Options = options or {}
	local count = o.count or 4
	local timeScale = math.clamp(o.timeScale or 1, 0.1, 1)
	local radius = o.radius or NumberRange.new(8, 14)
	local height = o.height or NumberRange.new(22, 30)
	local delay = o.delay or 0
	local turn = math.random() * math.pi * 2
	for i = 1, count do
		local angle = turn + (i - 1) / count * math.pi * 2 + (math.random() - 0.5) * 0.6
		local r = rand(radius)
		local start = center + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		local apex = start + Vector3.new((math.random() - 0.5) * 6, rand(height), (math.random() - 0.5) * 6)
		local colors = Fireworks.PALETTE[(i + math.random(0, #Fireworks.PALETTE - 1)) % #Fireworks.PALETTE + 1]
		-- 한꺼번에 말고 "퐁, 퐁퐁" 하고 조금씩 엇갈려서 쏜다
		local myGen = generation
		task.delay(delay + ((i - 1) * 0.22 + math.random() * 0.12) / timeScale, function()
			if myGen ~= generation then
				return
			end
			rocket(start, apex, colors, timeScale)
		end)
	end
end

local function randomColors()
	return Fireworks.PALETTE[math.random(1, #Fireworks.PALETTE)]
end

export type ShowOptions = { duration: number?, shells: number?, finale: number? }

-- 맵 하늘 전체 불꽃놀이. 맵 곳곳에서 쏘아 올려 높은 하늘에서 크게 터지고, 마지막에 피날레
function Fireworks.skyShow(center: Vector3, half: number, options: ShowOptions?)
	local o: ShowOptions = options or {}
	local dense = density()
	local duration = o.duration or 12
	local shells = math.max(4, math.floor((o.shells or 18) * dense))
	local finale = math.max(3, math.floor((o.finale or 7) * dense))
	local spread = half * 0.75
	local function spot(): (Vector3, Vector3)
		local x = (math.random() * 2 - 1) * spread
		local z = (math.random() * 2 - 1) * spread
		local start = center + Vector3.new(x, 25, z)
		local apex = center
			+ Vector3.new(x + (math.random() - 0.5) * 20, 80 + math.random() * 45, z + (math.random() - 0.5) * 20)
		return start, apex
	end
	local main = duration - 3
	local myGen = generation
	local speed = currentScale(1)
	local pitch = 0.55 + 0.45 * speed -- 슬로우모션 장면이면 소리도 낮게
	playFlat(WHISTLE_SOUND, 0.7, pitch, duration)
	playFlat(SHOW_SOUND, 2.5, pitch, duration + 1)
	task.delay(main + 0.6, function()
		if myGen ~= generation then
			return
		end
		playFlat(CHEER_SOUND, 0.3, 1, 4)
	end)
	for i = 1, shells do
		local at = (i - 1) / shells * main + math.random() * 0.4
		task.delay(at, function()
			if myGen ~= generation then
				return
			end
			local start, apex = spot()
			rocket(start, apex, randomColors(), 1, 2.6 + math.random() * 0.8)
		end)
	end
	-- 피날레: 짧은 사이에 여러 발이 한꺼번에
	for i = 1, finale do
		task.delay(main + 0.4 + (i - 1) * 0.18 + math.random() * 0.15, function()
			if myGen ~= generation then
				return
			end
			local start, apex = spot()
			rocket(start, apex, randomColors(), 1, 3 + math.random() * 0.6)
		end)
	end
end

-- 남은 불꽃놀이를 모두 정리한다 (라운드가 끝나 시상식·결과 화면으로 넘어갈 때)
function Fireworks.clear()
	generation += 1
	slowUntil = 0
	for _, sound in flatSounds do
		pcall(function()
			sound:Destroy()
		end)
	end
	flatSounds = {}
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return Fireworks
