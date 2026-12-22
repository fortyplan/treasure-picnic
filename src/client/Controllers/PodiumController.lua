-- PodiumController: 라운드 끝 시상식 장면 (기획서 10.5절)
--
--   * 서버가 PodiumShown을 보내면 (나를 시상대나 관객 자리로 옮긴 뒤) 카메라를 시상대로 돌린다
--   * 1·2·3등 머리 위에 메달·이름·점수, 하늘에서 색종이
--   * 내가 1~3등이면 내 캐릭터가 환호 동작
--   * PODIUM_SECONDS가 지나거나 "결과 보기"를 누르면 카메라를 돌려 놓고 결과표를 연다
--   * 이름·숫자만 서버가 주고, 문구는 이 클라이언트 언어로 (34절)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local AudioController = require(script.Parent.AudioController)

local PodiumController = {}

local L = Localization.get
local F = Localization.format
local C = UIKit.COLORS

PodiumController.MEDALS = { "🥇", "🥈", "🥉" }
PodiumController.CHEER = { R15 = 507770677, R6 = 129423030 }
PodiumController.FOV = 45
-- 세로 화면: 1·2·3등이 좌우로 다 들어오게 카메라를 뒤로 빼고 시야각을 넓힌다 (무대 바닥 안에서)
PodiumController.PORTRAIT = { FROM = 1.25, TO = 1.5, ASPECT = 0.85 }

local active = false
local session = 0 -- 늦게 도착한 타이머가 다음 시상식을 끄지 않게
local doneCallbacks: { () -> () } = {}
local saved: { cameraType: any, fov: number }? = nil
local worldFolder: Folder? = nil
local gui: ScreenGui? = nil
local myRankLabel: TextLabel? = nil
local stopLayouts: { () -> () } = {}
local cheerTrack: AnimationTrack? = nil
local stopSounds: { () -> () } = {}

function PodiumController.isActive(): boolean
	return active
end

-- 시상식이 끝나면 한 번 부른다. 시상식 중이 아니면 바로 부른다.
function PodiumController.whenDone(fn: () -> ())
	if not active then
		fn()
		return
	end
	table.insert(doneCallbacks, fn)
end

local function myHumanoid(): Humanoid?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function finish()
	if not active then
		return
	end
	active = false
	session += 1
	for _, stop in stopLayouts do
		stop()
	end
	stopLayouts = {}
	local camera = workspace.CurrentCamera
	if camera and saved then
		camera.CameraType = saved.cameraType
		camera.FieldOfView = saved.fov
		local humanoid = myHumanoid()
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
	saved = nil
	for _, stop in stopSounds do
		stop()
	end
	stopSounds = {}
	if cheerTrack then
		pcall(function()
			(cheerTrack :: AnimationTrack):Stop(0.3)
		end)
		cheerTrack = nil
	end
	if worldFolder then
		worldFolder:Destroy()
		worldFolder = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
		myRankLabel = nil
	end
	local callbacks = doneCallbacks
	doneCallbacks = {}
	for _, fn in callbacks do
		task.spawn(fn)
	end
end

local function invisiblePart(parent: Instance, name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- 머리 위 이름표 (스터드 단위 크기라 멀리서도 비율이 같다)
local function nameTag(parent: Instance, slot)
	local anchor =
		invisiblePart(parent, "Tag" .. slot.place, CFrame.new(slot.top + Vector3.new(0, 6.6, 0)), Vector3.one)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.new(9, 0, 2.6, 0)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Adornee = anchor
	board.Parent = anchor
	local mine = slot.participantId == ClientState.myId
	local name = slot.name .. (if mine then (" (" .. L("Result.You") .. ")") else "")
	UIKit.label(board, {
		Name = "Name",
		Size = UDim2.fromScale(1, 0.55),
		Text = (PodiumController.MEDALS[slot.place] or "") .. " " .. name,
		TextColor3 = if mine then C.gold else C.white,
		TextStrokeTransparency = 0.1,
		MaxTextSize = 40,
	})
	UIKit.label(board, {
		Name = "Score",
		Position = UDim2.fromScale(0, 0.55),
		Size = UDim2.fromScale(1, 0.45),
		Text = F("HUD.Points", { score = slot.score }),
		TextColor3 = C.white,
		TextStrokeTransparency = 0.2,
		MaxTextSize = 30,
	})
end

local function confetti(parent: Instance, payload)
	local look = payload.cameraLook :: Vector3
	local source = invisiblePart(
		parent,
		"Confetti",
		CFrame.new(Vector3.new(look.X, payload.floorY + 20, look.Z + 3)),
		Vector3.new(34, 1, 10)
	)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Confetti"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 110)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 205, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(110, 210, 120)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 170, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 120, 240)),
	})
	emitter.Size = NumberSequence.new(0.35)
	emitter.Lifetime = NumberRange.new(4, 6)
	emitter.Speed = NumberRange.new(1, 4)
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.Acceleration = Vector3.new(0, -4, 0)
	emitter.Drag = 0.6
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.LightEmission = 0.2
	emitter.Rate = 30
	pcall(function()
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	end)
	emitter.Parent = source
	emitter:Emit(120)
end

local function playCheer()
	local humanoid = myHumanoid()
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not animator then
		return
	end
	local id = if humanoid.RigType == Enum.HumanoidRigType.R6
		then PodiumController.CHEER.R6
		else PodiumController.CHEER.R15
	pcall(function()
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local track = (animator :: Animator):LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		track:Play(0.2)
		cheerTrack = track
	end)
end

local function buildGui(onMe: boolean)
	local screen = UIKit.screen("PodiumGui", 19)
	local compact = UIKit.isCompact()
	local title = UIKit.label(screen, {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, if compact then 0.02 else 0.05),
		Size = UDim2.fromScale(0.6, if compact then 0.1 else 0.09),
		Text = "🏆 " .. L("Podium.Title"),
		TextColor3 = C.gold,
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.ink,
		MaxTextSize = if compact then 30 else 46,
	})
	local rank = UIKit.label(screen, {
		Name = "MyRank",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.97),
		Size = UDim2.fromScale(0.5, if compact then 0.07 else 0.06),
		Text = if onMe then L("Podium.YouOnPodium") else "",
		TextColor3 = C.white,
		TextStrokeTransparency = 0.1,
		MaxTextSize = if compact then 20 else 28,
	})
	myRankLabel = rank
	local skip = UIKit.button(screen, {
		Name = "Skip",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(if compact then 96 else 120, if compact then 34 else 40),
		Text = L("Podium.Skip"),
		BackgroundColor3 = C.accent,
		MaxTextSize = 18,
	})
	skip.Activated:Connect(finish)
	table.insert(
		stopLayouts,
		UIKit.onLayout(function(portrait)
			title.Size = UDim2.fromScale(if portrait then 0.92 else 0.6, if compact then 0.1 else 0.09)
			-- 휴대폰: 오른쪽 아래 점프 버튼과 겹치지 않게. 가로는 그 왼쪽, 세로는 가운데
			if portrait then
				skip.AnchorPoint = Vector2.new(0.5, 1)
				skip.Position = UDim2.new(0.5, 0, 1, -24)
				rank.Position = UDim2.new(0.5, 0, 1, -100)
			else
				skip.AnchorPoint = Vector2.new(1, 1)
				skip.Position = UDim2.new(1, if UIKit.isTouch() then -UIKit.jumpButtonWidth() else -12, 1, -12)
				rank.Position = UDim2.fromScale(0.5, 0.97)
			end
			rank.Size = UDim2.fromScale(if portrait then 0.92 else 0.5, if compact then 0.07 else 0.06)
		end)
	)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

-- 결과가 오면 (시상대에 없는) 내 순위를 아래에 보여 준다
local function onResult(result)
	if not active or not myRankLabel then
		return
	end
	for _, row in result.rows or {} do
		if row.participantId == ClientState.myId then
			if row.rank > 3 or myRankLabel.Text == "" then
				myRankLabel.Text = F("Podium.MyRank", { rank = row.rank, score = row.score })
			end
			return
		end
	end
end

function PodiumController.show(payload)
	finish() -- 혹시 남아 있던 이전 장면 정리
	if ClientState.round.state ~= "Results" then
		return
	end
	active = true
	session += 1
	local mySession = session

	local camera = workspace.CurrentCamera
	saved = { cameraType = camera.CameraType, fov = camera.FieldOfView }
	camera.CameraType = Enum.CameraType.Scriptable
	local duration = payload.duration or 7
	local startedAt = os.clock()
	-- 장면 중에 화면을 돌리면 그 방향에 맞는 자리에서 남은 시간만큼 이어서 다가간다
	table.insert(
		stopLayouts,
		UIKit.onLayout(function(portrait)
			local look: Vector3 = payload.cameraLook
			local from: Vector3, to: Vector3 = payload.cameraFrom, payload.cameraTo
			if portrait then
				from = look + (from - look) * PodiumController.PORTRAIT.FROM
				to = look + (to - look) * PodiumController.PORTRAIT.TO
			end
			camera.FieldOfView = UIKit.fitFov(PodiumController.FOV, PodiumController.PORTRAIT.ASPECT)
			local left = math.max(0.1, duration - (os.clock() - startedAt))
			camera.CFrame = CFrame.lookAt(from:Lerp(to, 1 - left / duration), look)
			TweenService:Create(
				camera,
				TweenInfo.new(left, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{ CFrame = CFrame.lookAt(to, look) }
			):Play()
		end)
	)

	local folder = Instance.new("Folder")
	folder.Name = "PodiumLocal"
	folder.Parent = workspace
	worldFolder = folder
	local onMe = false
	for _, slot in payload.slots do
		nameTag(folder, slot)
		if slot.participantId == ClientState.myId then
			onMe = true
		end
	end
	confetti(folder, payload)
	buildGui(onMe)
	if onMe then
		playCheer()
	end
	AudioController.play("Podium")
	-- 박수(한 번, 약 6초)와 환호성(끝날 때까지). 시상식이 끝나거나 건너뛰면 서서히 꺼진다
	stopSounds = { AudioController.start("PodiumApplause"), AudioController.start("PodiumCheer", true) }

	task.delay(duration, function()
		if session == mySession then
			finish()
		end
	end)
end

function PodiumController.init()
	Remotes.get("PodiumShown").OnClientEvent:Connect(PodiumController.show)
	Remotes.get("ResultUpdated").OnClientEvent:Connect(onResult)
	ClientState.onRound(function(payload)
		if payload.state ~= "Results" then
			finish()
		end
	end)
end

return PodiumController
