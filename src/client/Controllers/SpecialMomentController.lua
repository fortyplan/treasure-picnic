-- SpecialMomentController: 특별 쪽지를 찾은 순간의 장면 (기획서 6.6절)
--
--   모두의 화면: 주운 자리 둘레에서 폭죽이 올라가 터진다 (봇이 주워도)
--   주운 사람 화면 (약 6초, "건너뛰기"로 바로 끝낼 수 있다):
--     * 위아래 검은 띠(영화 화면) + "특별 쪽지 발견!"
--     * 내 아바타가 쪽지 쪽으로 몸을 돌려 쭈그려 앉아 줍고, 일어나 두 손으로 펼쳐 읽다가
--       깜짝 놀라 쪽지를 번쩍 들고 폴짝 뛴다 (머리 위 "!")
--     * 카메라는 아바타 둘레를 한 바퀴(360도) 천천히 돌며, 놀라는 순간 얼굴 앞에서 잠깐 멈춘다
--     * 폭죽·반짝이는 느린 속도(슬로우모션)로 터지고 소리도 낮게 늘어진다
--     * 장면이 끝나면 카메라·조작을 돌려 놓고, 화면 가운데 쪽지 펼치기(NoteRevealController)를 보여 준다
--   그동안 내 캐릭터는 이 화면에서만 제자리에 멈춘다 (점수는 이미 서버가 처리했다).
--   동작은 애니메이션 에셋 없이 관절(Motor6D.Transform)을 직접 움직인다. R15 전체, R6는 팔만.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)
local TreasureConfig = require(Shared.TreasureConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local Fireworks = require(script.Parent.Parent.Effects.Fireworks)
local AudioController = require(script.Parent.AudioController)

local SpecialMomentController = {}

local player = Players.LocalPlayer
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

-- 장면 시간표 (초)
SpecialMomentController.DURATION = 6
local T_GRAB_START, T_GRAB = 1.15, 1.45 -- 손을 뻗어 쪽지를 집는 구간
local T_HOLD = 2.25 -- 일어나 두 손으로 든다
local T_UNFOLD_A, T_UNFOLD_B, T_UNFOLD_C = 2.4, 2.65, 2.95 -- 가로로, 세로로 펼친다
local T_GASP = 3.35 -- 깜짝! (카메라가 얼굴 앞에 온다)
local SLOW = 0.4 -- 폭죽·반짝이 속도 (1 = 보통)

-- 관절 각도 (도). 없는 관절은 0 (기본 자세). root = 몸 전체 위아래 (스터드)
-- R15 관절 축: X+ = 팔·다리를 앞으로 들기, 허리·목 X+ = 뒤로 젖히기, 무릎 X- = 굽히기,
--              오른팔 Z+ / 왼팔 Z- = 옆으로 벌리기
type Pose = { [string]: any }
local STAND: Pose = {}
local REACH: Pose = {
	root = -1.04, -- 다리를 굽힌 만큼 몸을 내려 발이 땅에 붙게
	Waist = { -38, 0, 0 },
	Neck = { -20, 0, 0 },
	RightShoulder = { 66, 0, -4 },
	RightElbow = { 10, 0, 0 },
	LeftShoulder = { 18, 0, -10 },
	LeftElbow = { 25, 0, 0 },
	RightHip = { 72, 0, 0 },
	RightKnee = { -105, 0, 0 },
	RightAnkle = { 33, 0, 0 },
	LeftHip = { 60, 0, 0 },
	LeftKnee = { -112, 0, 0 },
	LeftAnkle = { 52, 0, 0 },
}
local HOLD: Pose = {
	Waist = { -6, 0, 0 },
	Neck = { -22, 0, 0 },
	RightShoulder = { 58, 0, -14 },
	RightElbow = { 48, 0, 0 },
	LeftShoulder = { 58, 0, 14 },
	LeftElbow = { 48, 0, 0 },
}
local READ: Pose = {
	Waist = { -12, 0, 0 },
	Neck = { -27, 0, 0 },
	RightShoulder = { 64, 0, -2 },
	RightElbow = { 38, 0, 0 },
	LeftShoulder = { 64, 0, 2 },
	LeftElbow = { 38, 0, 0 },
}
local GASP: Pose = {
	root = 0.75,
	Waist = { 15, 0, 0 },
	Neck = { 24, 0, 0 },
	RightShoulder = { 155, 0, 12 },
	RightElbow = { 8, 0, 0 },
	LeftShoulder = { 128, 0, -40 },
	LeftElbow = { 24, 0, 0 },
	RightHip = { 22, 0, 0 },
	RightKnee = { -38, 0, 0 },
	LeftHip = { -6, 0, 0 },
	LeftKnee = { -24, 0, 0 },
}
local SURPRISE: Pose = {
	Waist = { 10, 0, 0 },
	Neck = { 18, 0, 0 },
	RightShoulder = { 152, 0, 10 },
	RightElbow = { 6, 0, 0 },
	LeftShoulder = { 124, 0, -42 },
	LeftElbow = { 30, 0, 0 },
}
local SURPRISE_END: Pose = {
	Waist = { 8, 0, 0 },
	Neck = { 14, 10, 0 },
	RightShoulder = { 150, 0, 14 },
	RightElbow = { 10, 0, 0 },
	LeftShoulder = { 134, 0, -34 },
	LeftElbow = { 22, 0, 0 },
}
SpecialMomentController.KEYFRAMES = {
	{ 0, STAND },
	{ 0.35, STAND },
	{ T_GRAB_START, REACH },
	{ T_GRAB, REACH },
	{ T_HOLD, HOLD },
	{ T_UNFOLD_C, READ },
	{ T_GASP, GASP },
	{ T_GASP + 0.35, SURPRISE },
	{ SpecialMomentController.DURATION, SURPRISE_END },
}

local R15_JOINTS = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	RightAnkle = "RightFoot",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
	LeftAnkle = "LeftFoot",
}

type Scene = {
	t: number,
	character: Model,
	root: BasePart,
	rootWasAnchored: boolean,
	baseCFrame: CFrame,
	humanoid: Humanoid?,
	motors: { [string]: Motor6D },
	r6: boolean,
	rightHand: BasePart?,
	leftHand: BasePart?,
	head: BasePart?,
	note: Model?,
	noteFrom: CFrame,
	sheet: Part?,
	exclaim: BillboardGui?,
	gui: ScreenGui,
	flash: Frame,
	world: Folder,
	effects: { Instance },
	camera: Camera,
	saved: { cameraType: any, fov: number, subject: Instance? },
	controls: any,
	connections: { RBXScriptConnection },
	stage: number,
	gaspDone: boolean,
}

local scene: Scene? = nil
local doneCallbacks: { () -> () } = {}

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function angleOf(pose: Pose, name: string): { number }
	return pose[name] or { 0, 0, 0 }
end

-- 시간표에서 지금 자세 (앞뒤 자세를 부드럽게 섞는다)
function SpecialMomentController.poseAt(t: number): (Pose, Pose, number)
	local frames = SpecialMomentController.KEYFRAMES
	for i = 1, #frames - 1 do
		local a, b = frames[i], frames[i + 1]
		if t < b[1] then
			return a[2], b[2], smooth((t - a[1]) / math.max(b[1] - a[1], 1e-3))
		end
	end
	local last = frames[#frames][2]
	return last, last, 1
end

local function rotation(v: { number }): CFrame
	return CFrame.Angles(math.rad(v[1]), math.rad(v[2]), math.rad(v[3]))
end

local function applyPose(s: Scene)
	local a, b, k = SpecialMomentController.poseAt(s.t)
	if s.r6 then
		-- R6: 어깨만 (팔을 앞으로 드는 각도를 어깨 축으로)
		local right = s.motors["Right Shoulder"]
		local left = s.motors["Left Shoulder"]
		local ra = lerp(angleOf(a, "RightShoulder")[1], angleOf(b, "RightShoulder")[1], k)
		local la = lerp(angleOf(a, "LeftShoulder")[1], angleOf(b, "LeftShoulder")[1], k)
		if right then
			right.Transform = CFrame.Angles(0, 0, math.rad(ra))
		end
		if left then
			left.Transform = CFrame.Angles(0, 0, -math.rad(la))
		end
		return
	end
	for name, motor in s.motors do
		local va, vb = angleOf(a, name), angleOf(b, name)
		local cf = rotation({ lerp(va[1], vb[1], k), lerp(va[2], vb[2], k), lerp(va[3], vb[3], k) })
		if name == "Root" then
			cf = CFrame.new(0, lerp(a.root or 0, b.root or 0, k), 0) * cf
		end
		motor.Transform = cf
	end
end

local function findMotors(character: Model): ({ [string]: Motor6D }, boolean)
	local motors = {}
	for name, partName in R15_JOINTS do
		local part = character:FindFirstChild(partName)
		local motor = part and part:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			motors[name] = motor
		end
	end
	if next(motors) then
		return motors, false
	end
	local torso = character:FindFirstChild("Torso")
	if torso then
		for _, name in { "Right Shoulder", "Left Shoulder" } do
			local motor = torso:FindFirstChild(name)
			if motor and motor:IsA("Motor6D") then
				motors[name] = motor
			end
		end
	end
	return motors, true
end

local function ghost(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-- 주운 쪽지 모양이 화면에 없으면 (스트리밍·지연) 접힌 쪽지를 새로 만든다
local function makeFoldedNote(parent: Instance, at: CFrame): Model
	local info = TreasureConfig.Types.Special
	local model = Instance.new("Model")
	model.Name = "MomentNote"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(1.0, 0.12, 1.0)
	body.Color = info.color
	body.Material = Enum.Material.SmoothPlastic
	ghost(body)
	body.Parent = model
	local strip = Instance.new("Part")
	strip.Name = "Strip"
	strip.Size = Vector3.new(0.34, 0.16, 1.2)
	strip.Color = Color3.new(info.color.R * 0.92, info.color.G * 0.92, info.color.B * 0.92)
	strip.Material = Enum.Material.SmoothPlastic
	ghost(strip)
	strip.CFrame = CFrame.new(0.2, 0.02, -0.1) * CFrame.Angles(0, math.rad(-38), 0)
	strip.Parent = model
	model.PrimaryPart = body
	model:PivotTo(at)
	model.Parent = parent
	return model
end

-- 펼친 쪽지 (점점 커진다). 앞면에 별과 점수
local function makeSheet(parent: Instance, score: number): Part
	local info = TreasureConfig.Types.Special
	local sheet = Instance.new("Part")
	sheet.Name = "Sheet"
	sheet.Size = Vector3.new(0.9, 0.06, 0.9)
	sheet.Color = info.color
	sheet.Material = Enum.Material.SmoothPlastic
	sheet.Transparency = 1
	ghost(sheet)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Top
	surface.CanvasSize = Vector2.new(200, 150)
	surface.LightInfluence = 0
	surface.Parent = sheet
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = UIKit.FONT
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.TextStrokeTransparency = 0.2
	text.TextStrokeColor3 = Color3.fromRGB(150, 40, 130)
	text.Text = "★ +" .. tostring(score) .. " ★"
	text.Visible = false
	text.Parent = surface
	local light = Instance.new("PointLight")
	light.Color = info.glowColor
	light.Range = 10
	light.Brightness = 0
	light.Shadows = false
	light.Parent = sheet
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = SPARKLE_TEXTURE
	sparkle.Color = ColorSequence.new(info.glowColor)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Speed = NumberRange.new(1.5, 4)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rate = 0
	sparkle.TimeScale = SLOW
	sparkle.Parent = sheet
	sheet.Parent = parent
	return sheet
end

local function makeExclaim(head: BasePart?, parent: Instance): BillboardGui?
	if not head then
		return nil
	end
	local board = Instance.new("BillboardGui")
	board.Name = "Exclaim"
	board.Size = UDim2.fromScale(2.2, 2.2)
	board.StudsOffsetWorldSpace = Vector3.new(0.9, 2.4, 0)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Adornee = head
	board.Enabled = false
	board.Parent = parent
	UIKit.label(board, {
		Name = "Mark",
		Size = UDim2.fromScale(1, 1),
		Text = "!",
		TextColor3 = Color3.fromRGB(255, 220, 60),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = Color3.fromRGB(150, 40, 130),
		MaxTextSize = 200,
	})
	return board
end

local PORTRAIT_ASPECT = 0.8
local stopLayout: (() -> ())? = nil

local function buildGui(): (ScreenGui, Frame)
	local gui = UIKit.screen("SpecialMomentGui", 18)
	gui.IgnoreGuiInset = true
	local compact = UIKit.isCompact()
	local barH = if compact then 0.1 else 0.12
	for _, spec in { { "BarTop", 0 }, { "BarBottom", 1 } } do
		UIKit.frame(gui, {
			Name = spec[1],
			AnchorPoint = Vector2.new(0, spec[2]),
			Position = UDim2.fromScale(0, spec[2]),
			Size = UDim2.fromScale(1, barH),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0,
		})
	end
	local title = UIKit.label(gui, {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, barH / 2),
		Size = UDim2.fromScale(0.6, barH * 0.8),
		Text = "✨ " .. Localization.get("Moment.Found") .. " ✨",
		TextColor3 = TreasureConfig.Types.Special.glowColor,
		MaxTextSize = if compact then 24 else 34,
		ZIndex = 3,
	})
	local skip = UIKit.button(gui, {
		Name = "Skip",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 1 - barH / 2, 0),
		Size = UDim2.fromOffset(if compact then 92 else 116, if compact then 30 else 36),
		Text = Localization.get("Moment.Skip"),
		MaxTextSize = 18,
		ZIndex = 3,
	})
	skip.Activated:Connect(function()
		SpecialMomentController.finish()
	end)
	stopLayout = UIKit.onLayout(function(portrait)
		-- 세로: 위 띠를 Roblox 버튼 줄 아래까지 늘리고, 제목은 버튼과 겹치지 않게 띠 아래쪽에
		local bar = gui:FindFirstChild("BarTop") :: Frame
		if portrait then
			bar.Size = UDim2.new(1, 0, 0, UIKit.BELOW_TOPBAR + 44)
			title.Position = UDim2.new(0.5, 0, 0, UIKit.BELOW_TOPBAR + 20)
			title.Size = UDim2.new(0.92, 0, 0, 36)
		else
			-- 휴대폰: 맨 위 HUD 한 줄(50까지)이 띠 아래로 반쯤 삐져나오지 않게
			bar.Size = if compact then UDim2.new(1, 0, 0, 54) else UDim2.fromScale(1, barH)
			title.Position = if compact then UDim2.new(0.5, 0, 0, 27) else UDim2.fromScale(0.5, barH / 2)
			title.Size = UDim2.fromScale(0.6, barH * 0.8)
		end
	end)
	local flash = UIKit.frame(gui, {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
	})
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, flash
end

local function lightingEffect(className: string, props: { [string]: any }): Instance?
	local ok, effect = pcall(function()
		local e = Instance.new(className)
		e.Name = "SpecialMoment" .. className
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = game:GetService("Lighting")
		return e
	end)
	return if ok then effect else nil
end

-- 오른손에 쥔 자리 / 두 손 사이 / 번쩍 든 자리
local function rightHandHold(s: Scene): CFrame
	local hand = s.rightHand
	if hand then
		return hand.CFrame * CFrame.new(0, -0.45, -0.1) * CFrame.Angles(math.rad(90), 0, 0)
	end
	return s.root.CFrame * CFrame.new(0.8, -0.5, -1)
end

local function betweenHands(s: Scene): CFrame
	local r, l = s.rightHand, s.leftHand
	local look = s.root.CFrame.LookVector
	local mid = if r and l
		then (r.CFrame.Position + l.CFrame.Position) / 2 + look * 0.35
		else (s.root.CFrame * CFrame.new(0, 0.6, -1.3)).Position
	local headPos = if s.head then s.head.CFrame.Position else (s.root.CFrame * CFrame.new(0, 2, 0)).Position
	-- 쪽지 앞면(위쪽 면)이 얼굴을 보게
	return CFrame.lookAt(mid, headPos) * CFrame.Angles(math.rad(-90), 0, 0)
end

local function raisedHigh(s: Scene): CFrame
	local look = s.root.CFrame.LookVector
	local base = if s.rightHand
		then s.rightHand.CFrame.Position + Vector3.new(0, 0.75, 0)
		else (s.root.CFrame * CFrame.new(0.9, 3.2, -0.4)).Position
	-- 앞면이 앞(카메라가 서는 쪽)을 보게, 살짝 기울여 든다
	return CFrame.lookAt(base, base + look) * CFrame.Angles(math.rad(-90), 0, math.rad(-12))
end

local function setNoteVisible(model: Model?, on: boolean)
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if on then 0 else 1
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			(d :: any).Enabled = on
		elseif d:IsA("SelectionBox") then
			d.Visible = on
		end
	end
end

local function updateNote(s: Scene)
	local t = s.t
	local note = s.note
	local sheet = s.sheet
	if note and t < T_UNFOLD_A then
		local target
		if t < T_GRAB_START then
			target = s.noteFrom
		elseif t < T_GRAB then
			-- 손으로 쏙 빨려 들어온다
			target = s.noteFrom:Lerp(rightHandHold(s), smooth((t - T_GRAB_START) / (T_GRAB - T_GRAB_START)))
		elseif t < T_HOLD then
			target = rightHandHold(s):Lerp(betweenHands(s), smooth((t - T_GRAB) / (T_HOLD - T_GRAB)))
		else
			target = betweenHands(s)
		end
		note:PivotTo(target)
		if s.stage < 1 and t >= T_GRAB then
			s.stage = 1
			AudioController.play("MomentGrab")
		end
	elseif note and t >= T_UNFOLD_A and s.stage < 2 then
		s.stage = 2
		AudioController.play("NoteUnfold")
		setNoteVisible(note, false)
	end
	if not sheet then
		return
	end
	if t < T_UNFOLD_A then
		return
	end
	-- 펼치기: 가로로 한 번, 세로로 한 번
	local wide = smooth((t - T_UNFOLD_A) / (T_UNFOLD_B - T_UNFOLD_A))
	local tall = smooth((t - T_UNFOLD_B) / (T_UNFOLD_C - T_UNFOLD_B))
	sheet.Transparency = 0
	sheet.Size = Vector3.new(lerp(0.9, 1.9, wide), 0.06, lerp(0.9, 1.45, tall))
	local light = sheet:FindFirstChildOfClass("PointLight")
	if light then
		light.Brightness = lerp(0.5, 3, tall)
	end
	if t < T_UNFOLD_C + 0.05 then
		sheet.CFrame = betweenHands(s)
	elseif t < T_GASP then
		sheet.CFrame = betweenHands(s):Lerp(raisedHigh(s), smooth((t - (T_GASP - 0.3)) / 0.3))
	else
		sheet.CFrame = raisedHigh(s)
	end
	if s.stage < 3 and t >= T_UNFOLD_C then
		s.stage = 3
		local surface = sheet:FindFirstChildOfClass("SurfaceGui")
		local text = surface and surface:FindFirstChildOfClass("TextLabel")
		if text then
			text.Visible = true
		end
		local sparkle = sheet:FindFirstChild("Sparkle") :: ParticleEmitter?
		if sparkle then
			sparkle:Emit(40)
			sparkle.Rate = 18
		end
		AudioController.play("MomentReveal")
	end
end

-- 카메라: 등 뒤(평소 카메라 자리)에서 출발해 옆을 돌아 놀라는 순간 얼굴 앞에 오고,
-- 그 뒤 나머지 반 바퀴를 천천히 돈다. 처음엔 조금 위에서, 놀랄 때는 낮은 각도로 올려다본다.
function SpecialMomentController.cameraAt(t: number, base: CFrame, rootDrop: number): (CFrame, number)
	local look = base.LookVector
	local back = math.atan2(-look.X, -look.Z) -- 등 뒤 방향 각도
	local turn
	if t < T_GASP then
		turn = math.pi * smooth(t / T_GASP)
	else
		turn = math.pi + math.pi * smooth((t - T_GASP) / (SpecialMomentController.DURATION - T_GASP))
	end
	local a1 = smooth(t / T_GASP)
	local a2 = smooth((t - T_GASP) / (SpecialMomentController.DURATION - T_GASP))
	local radius = lerp(lerp(11, 7, a1), 8.5, a2)
	local height = lerp(lerp(3, 0.2, a1), 1.4, a2)
	local fov = lerp(lerp(55, 42, a1), 47, a2)
	local angle = back + turn
	local center = base.Position + Vector3.new(0, 1.1 + rootDrop * 0.6, 0)
	local eye = center + Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius)
	-- 놀랄 때는 조금 올려다봐서 뒤쪽 하늘의 불꽃놀이가 화면에 들어오게
	local target = center + Vector3.new(0, lerp(lerp(0, 2, a1), 1.2, a2), 0)
	return CFrame.lookAt(eye, target), fov
end

local function step(dt: number)
	local s = scene
	if not s then
		return
	end
	s.t += dt
	local t = s.t
	if t >= SpecialMomentController.DURATION then
		SpecialMomentController.finish()
		return
	end
	if not s.character.Parent or (s.humanoid and (s.humanoid :: Humanoid).Health <= 0) then
		SpecialMomentController.finish()
		return
	end
	-- 몸은 제자리, 쪽지를 바라보는 방향
	s.root.CFrame = s.baseCFrame
	local a, b, k = SpecialMomentController.poseAt(t)
	local drop = lerp(a.root or 0, b.root or 0, k)
	local camCF, fov = SpecialMomentController.cameraAt(t, s.baseCFrame, drop)
	s.camera.CFrame = camCF
	s.camera.FieldOfView = UIKit.fitFov(fov, PORTRAIT_ASPECT) -- 세로 화면에서도 벌린 팔까지 보이게
	updateNote(s)

	if not s.gaspDone and t >= T_GASP then
		s.gaspDone = true
		if s.exclaim then
			s.exclaim.Enabled = true
		end
		AudioController.play("MomentGasp")
	end
	if s.exclaim and s.gaspDone then
		-- "!"가 톡 커졌다가 살짝 흔들린다
		local since = t - T_GASP
		local pop = if since < 0.2 then lerp(0.4, 1.25, since / 0.2) else 1 + 0.08 * math.sin(since * 9)
		s.exclaim.Size = UDim2.fromScale(2.2 * pop, 2.2 * pop)
	end
	-- 펼치는 순간 하얗게 번쩍
	local sinceReveal = t - T_UNFOLD_C
	s.flash.BackgroundTransparency = if sinceReveal >= 0 and sinceReveal < 0.45
		then lerp(0.35, 1, sinceReveal / 0.45)
		else 1
end

function SpecialMomentController.isPlaying(): boolean
	return scene ~= nil
end

-- 장면이 끝나면 한 번 부른다. 장면 중이 아니면 바로 부른다.
function SpecialMomentController.whenDone(fn: () -> ())
	if not scene then
		fn()
		return
	end
	table.insert(doneCallbacks, fn)
end

function SpecialMomentController.finish()
	local s = scene
	if not s then
		return
	end
	scene = nil
	Fireworks.stopSlow()
	for _, c in s.connections do
		c:Disconnect()
	end
	for _, motor in s.motors do
		pcall(function()
			motor.Transform = CFrame.new()
		end)
	end
	pcall(function()
		s.root.Anchored = s.rootWasAnchored
	end)
	if s.controls then
		pcall(function()
			s.controls:Enable()
		end)
	end
	local camera = s.camera
	camera.CameraType = s.saved.cameraType
	camera.FieldOfView = s.saved.fov
	if s.humanoid and s.humanoid.Parent then
		camera.CameraSubject = s.humanoid
	elseif s.saved.subject then
		camera.CameraSubject = s.saved.subject
	end
	for _, e in s.effects do
		e:Destroy()
	end
	s.world:Destroy()
	if stopLayout then
		stopLayout()
		stopLayout = nil
	end
	s.gui:Destroy()
	local callbacks = doneCallbacks
	doneCallbacks = {}
	for _, fn in callbacks do
		task.spawn(fn)
	end
end

function SpecialMomentController.canPlay(): boolean
	if scene or ClientState.round.state ~= "Playing" then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root ~= nil and (humanoid == nil or humanoid.Health > 0) and workspace.CurrentCamera ~= nil
end

-- 내가 특별 쪽지를 주웠을 때. noteModel은 화면에 놓여 있던 쪽지 모양 (없으면 새로 만든다)
-- 장면을 시작하면 true. 시작하지 못하면 false (쪽지는 부른 쪽이 평소처럼 처리)
function SpecialMomentController.play(info, noteModel: Model?): boolean
	if not SpecialMomentController.canPlay() then
		return false
	end
	local character = player.Character :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera :: Camera

	local world = Instance.new("Folder")
	world.Name = "SpecialMomentLocal"
	world.Parent = workspace

	-- 쪽지 쪽으로 몸을 돌린다
	local rootCF = root.CFrame
	local notePos = if noteModel
		then noteModel:GetPivot().Position
		elseif typeof(info.position) == "Vector3" then info.position
		else (rootCF * CFrame.new(0, -2.8, -2)).Position
	local flat = Vector3.new(notePos.X, rootCF.Position.Y, notePos.Z)
	local baseCF = if (flat - rootCF.Position).Magnitude > 0.5
		then CFrame.lookAt(rootCF.Position, flat)
		else CFrame.new(rootCF.Position) * rootCF.Rotation
	-- 쪽지가 너무 멀면 (줍기 직후 몇 걸음 움직였을 때) 발 앞에 놓인 것으로 보여 준다
	if (notePos - rootCF.Position).Magnitude > 7 then
		notePos = (baseCF * CFrame.new(0.3, -2.8, -2)).Position
	end
	local note = noteModel
	if note then
		note.Parent = world
	else
		note = makeFoldedNote(world, CFrame.new(notePos))
	end

	local motors, r6 = findMotors(character)
	local s: Scene = {
		t = 0,
		character = character,
		root = root,
		rootWasAnchored = root.Anchored,
		baseCFrame = baseCF,
		humanoid = humanoid,
		motors = motors,
		r6 = r6,
		rightHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?,
		leftHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?,
		head = character:FindFirstChild("Head") :: BasePart?,
		note = note,
		noteFrom = (note :: Model):GetPivot(),
		sheet = nil,
		exclaim = nil,
		gui = nil :: any,
		flash = nil :: any,
		world = world,
		effects = {},
		camera = camera,
		saved = { cameraType = camera.CameraType, fov = camera.FieldOfView, subject = camera.CameraSubject },
		controls = nil,
		connections = {},
		stage = 0,
		gaspDone = false,
	}
	s.sheet = makeSheet(world, info.score or TreasureConfig.Types.Special.score)
	s.exclaim = makeExclaim(s.head, world)
	s.gui, s.flash = buildGui()
	for _, e in
		{
			lightingEffect("ColorCorrectionEffect", { Saturation = 0.18, Contrast = 0.08, Brightness = 0.02 }),
			lightingEffect("DepthOfFieldEffect", { FarIntensity = 0.35, FocusDistance = 8, InFocusRadius = 7 }),
		}
	do
		table.insert(s.effects, e)
	end

	-- 조작 멈추기: 이 화면에서만 제자리 (몸통을 잠깐 고정)
	pcall(function()
		local scripts = (player :: any):FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local controls = (require :: any)(module):GetControls()
			controls:Disable()
			s.controls = controls
		end
	end)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	root.CFrame = baseCF
	if humanoid then
		pcall(function()
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				for _, track in animator:GetPlayingAnimationTracks() do
					track:Stop(0.15)
				end
			end
		end)
	end

	camera.CameraType = Enum.CameraType.Scriptable
	scene = s

	-- 화면(카메라·쪽지)은 그리기 직전에, 관절은 걷기 애니메이션이 적용된 다음에 덮어쓴다
	table.insert(s.connections, RunService.RenderStepped:Connect(step))
	local poseSignal = nil
	for _, name in { "PreSimulation", "Stepped" } do
		local ok, signal = pcall(function()
			return (RunService :: any)[name]
		end)
		if ok and signal ~= nil then
			poseSignal = signal
			break
		end
	end
	if poseSignal then
		table.insert(
			s.connections,
			poseSignal:Connect(function()
				if scene == s then
					applyPose(s)
				end
			end)
		)
	else
		table.insert(
			s.connections,
			RunService.Heartbeat:Connect(function()
				if scene == s then
					applyPose(s)
				end
			end)
		)
	end

	-- 느린 폭죽: 처음 한 무리는 쪽지를 펼칠 때, 두 번째 무리는 깜짝 놀랄 때 터진다.
	-- 장면 동안 새로 쏘는 폭죽(하늘 불꽃놀이 포함)은 모두 느리게
	Fireworks.slowFor(SpecialMomentController.DURATION, SLOW)
	local center = baseCF.Position
	Fireworks.launch(center, {
		count = 3,
		radius = NumberRange.new(13, 18),
		height = NumberRange.new(8, 12),
		timeScale = SLOW,
		delay = 0.2,
	})
	Fireworks.launch(center, {
		count = 4,
		radius = NumberRange.new(12, 18),
		height = NumberRange.new(9, 13),
		timeScale = SLOW,
		delay = 0.85,
	})
	AudioController.play("MomentStart")
	return true
end

function SpecialMomentController.init()
	-- 누가 특별 쪽지를 주우면 (봇 포함) 모두의 화면에서 맵 하늘 전체 불꽃놀이.
	-- 주운 사람은 장면 동안 느리게 보인다 (play가 먼저 불려서 slowFor가 걸려 있다)
	Remotes.get("TreasureCollected").OnClientEvent:Connect(function(info)
		if typeof(info) ~= "table" or info.treasureType ~= "Special" then
			return
		end
		if ClientState.round.state ~= "Playing" then
			return
		end
		local center: Vector3? = if typeof(info.skyCenter) == "Vector3"
			then info.skyCenter
			elseif typeof(info.position) == "Vector3" then info.position
			else nil
		if not center and info.collectorId == ClientState.myId then
			-- 자리가 안 왔으면 내 캐릭터 자리 둘레에서
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			center = if root then root.CFrame.Position else nil
		end
		if center then
			local half = if typeof(info.skyHalf) == "number" then info.skyHalf else 150
			Fireworks.skyShow(center, half)
		end
	end)
	ClientState.onRound(function(payload)
		if payload.state ~= "Playing" then
			SpecialMomentController.finish()
			Fireworks.clear() -- 남은 불꽃놀이가 시상식·결과 화면까지 이어지지 않게
		end
	end)
end

return SpecialMomentController
