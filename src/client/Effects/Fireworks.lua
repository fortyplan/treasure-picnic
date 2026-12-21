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

local Fireworks = {}

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local POP_SOUND = "rbxasset://sounds/collide.wav"
local LAUNCH_SOUND = "rbxasset://sounds/swoosh.wav"

-- 밝은 폭죽 색 두 가지씩 (안쪽, 바깥쪽)
Fireworks.PALETTE = {
	{ Color3.fromRGB(255, 120, 220), Color3.fromRGB(255, 230, 120) },
	{ Color3.fromRGB(120, 210, 255), Color3.fromRGB(255, 255, 255) },
	{ Color3.fromRGB(255, 210, 70), Color3.fromRGB(255, 110, 80) },
	{ Color3.fromRGB(150, 255, 150), Color3.fromRGB(120, 200, 255) },
	{ Color3.fromRGB(200, 140, 255), Color3.fromRGB(255, 150, 240) },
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

local function playSound(parent: Instance, id: string, volume: number, speed: number)
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = volume
		s.PlaybackSpeed = speed
		s.RollOffMaxDistance = 400
		s.RollOffMinDistance = 25
		s.Parent = parent
		s:Play()
	end)
end

local function rand(range: NumberRange): number
	return range.Min + math.random() * (range.Max - range.Min)
end

local function burst(at: Vector3, colors: { Color3 }, timeScale: number)
	local holder = ghostPart("Burst", CFrame.new(at), Vector3.new(0.2, 0.2, 0.2))
	holder.Transparency = 1
	holder.Parent = getFolder()

	local main = Instance.new("ParticleEmitter")
	main.Name = "Sparks"
	main.Texture = SPARK_TEXTURE
	main.Color = ColorSequence.new(colors[1], colors[2])
	main.LightEmission = 1
	main.LightInfluence = 0
	main.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.7, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	main.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	main.Lifetime = NumberRange.new(1.3, 1.9)
	main.Speed = NumberRange.new(20, 26)
	main.Drag = 2.6
	main.Acceleration = Vector3.new(0, -5, 0)
	main.SpreadAngle = Vector2.new(180, 180)
	main.Rate = 0
	main.TimeScale = timeScale
	main.Parent = holder
	main:Emit(90)

	-- 반짝이며 떨어지는 잔불
	local glitter = Instance.new("ParticleEmitter")
	glitter.Name = "Glitter"
	glitter.Texture = SPARK_TEXTURE
	glitter.Color = ColorSequence.new(colors[2])
	glitter.LightEmission = 1
	glitter.LightInfluence = 0
	glitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	glitter.Lifetime = NumberRange.new(1.8, 2.6)
	glitter.Speed = NumberRange.new(6, 11)
	glitter.Drag = 1.5
	glitter.Acceleration = Vector3.new(0, -7, 0)
	glitter.SpreadAngle = Vector2.new(180, 180)
	glitter.Rate = 0
	glitter.TimeScale = timeScale
	glitter.Parent = holder
	glitter:Emit(45)

	-- 터지는 순간 주변이 번쩍
	local flash = Instance.new("PointLight")
	flash.Color = colors[1]
	flash.Range = 45
	flash.Brightness = 6
	flash.Shadows = false
	flash.Parent = holder

	playSound(holder, POP_SOUND, 0.55, (0.9 + math.random() * 0.3) * (0.55 + 0.45 * timeScale))

	task.spawn(function()
		local t0 = os.clock()
		local fade = 0.7 / timeScale
		while holder.Parent do
			local a = (os.clock() - t0) / fade
			if a >= 1 then
				flash.Brightness = 0
				break
			end
			flash.Brightness = 6 * (1 - a) * (1 - a)
			task.wait()
		end
	end)
	task.delay(3.2 / timeScale, function()
		holder:Destroy()
	end)
end

local function rocket(start: Vector3, apex: Vector3, colors: { Color3 }, timeScale: number)
	local ball = ghostPart("Rocket", CFrame.new(start), Vector3.new(0.45, 0.45, 0.45))
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = colors[2]
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.2, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.2, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(colors[2], colors[1])
	trail.LightEmission = 1
	trail.Lifetime = 0.45 / timeScale
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.FaceCamera = true
	trail.Parent = ball
	ball.Parent = getFolder()
	playSound(ball, LAUNCH_SOUND, 0.3, 1.7 * (0.55 + 0.45 * timeScale))

	local flight = 0.95 / timeScale
	local t0 = os.clock()
	while ball.Parent do
		local a = math.min(1, (os.clock() - t0) / flight)
		-- 처음엔 빠르게, 꼭대기에서 느려진다. 살짝 흔들리며 올라감
		local e = 1 - (1 - a) * (1 - a)
		local wobble = Vector3.new(math.sin(a * 17) * 0.25, 0, math.cos(a * 13) * 0.25)
		ball.CFrame = CFrame.new(start:Lerp(apex, e) + wobble * (1 - a))
		if a >= 1 then
			break
		end
		task.wait()
	end
	ball.Transparency = 1
	burst(apex, colors, timeScale)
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
		task.delay(delay + ((i - 1) * 0.22 + math.random() * 0.12) / timeScale, function()
			rocket(start, apex, colors, timeScale)
		end)
	end
end

return Fireworks
