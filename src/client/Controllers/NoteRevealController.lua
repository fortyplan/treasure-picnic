-- NoteRevealController: 내가 쪽지를 주우면 화면 가운데에서 접힌 쪽지를 펼쳐 내용을 보여 준다
--   1) 접힌 쪽지(네모 + 끼운 띠)가 톡 튀어나온다
--   2) 띠를 빼낸다
--   3) 가로로 한 번, 세로로 한 번 펼친다 (접은 자국이 남는다)
--   4) 쪽지에 적힌 내용: 종류와 점수, 꽝이면 웃긴 낙서 문구
--   5) 잠시 뒤 작아지며 사라진다
-- 화면 입력은 막지 않는다 (버튼이 아니라 Frame이라 터치가 그대로 지나간다).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)
local RewardConfig = require(Shared.RewardConfig)
local RewardGear = require(Shared.RewardGear)
local TreasureConfig = require(Shared.TreasureConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local AudioController = require(script.Parent.AudioController)
local SpecialMomentController = require(script.Parent.SpecialMomentController)

local NoteRevealController = {}

local DUD_LINES = { "Reveal.Dud1", "Reveal.Dud2", "Reveal.Dud3", "Reveal.Dud4" }
local HOLD_SECONDS = 1.7

local gui: ScreenGui
local holder: Frame
local scale: UIScale
local folded: Frame
local strip: Frame
local sheet: Frame
local titleLabel: TextLabel
local scoreLabel: TextLabel
local messageLabel: TextLabel
local token = 0
local setGiftLayout: (boolean) -> ()
local clearGift: () -> ()
local giftView: ViewportFrame
local giftCamera: Camera
local giftModel: Model? = nil
local giftSpin: RBXScriptConnection? = nil
local sheetH = 200 -- 이번 쪽지를 펼친 높이 (선물 쪽지는 그림 자리만큼 더 길다)
local GIFT_HEIGHT_RATIO = 1.45
local paperW, paperH, foldSide = 300, 200, 84

local function tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	delay: number?
)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay or 0)
	local t = TweenService:Create(object, info, goal)
	t:Play()
	return t
end

local function line(parent: Instance, name: string, size: UDim2, rotation: number, transparency: number): Frame
	return UIKit.frame(parent, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = size,
		Rotation = rotation,
		BackgroundColor3 = UIKit.COLORS.ink,
		BackgroundTransparency = transparency,
		ZIndex = 3,
	})
end

local function build()
	gui = UIKit.screen("NoteRevealGui", 8)
	local compact = UIKit.isCompact()
	if compact then
		paperW, paperH, foldSide = 220, 146, 64
	end
	holder = UIKit.frame(gui, {
		Name = "Holder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, if compact then 0.5 else 0.42),
		Size = UDim2.fromOffset(paperW, paperH),
		BackgroundTransparency = 1,
		Visible = false,
	})
	scale = Instance.new("UIScale")
	scale.Parent = holder
	UIKit.onLayout(function(portrait)
		-- 세로: 가운데 있는 내 캐릭터를 덜 가리게 조금 위로
		holder.Position = UDim2.fromScale(0.5, if portrait then 0.34 elseif compact then 0.5 else 0.42)
	end)

	-- 1) 접힌 쪽지: 네모 몸통 + 대각선 접은 자국 + 비스듬히 끼운 띠
	folded = UIKit.frame(holder, {
		Name = "Folded",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(foldSide, foldSide),
		Rotation = -8,
		ZIndex = 2,
	})
	UIKit.stroke(folded, UIKit.COLORS.ink, 2)
	local diagonal = foldSide * math.sqrt(2) * 0.96
	line(folded, "CreaseA", UDim2.fromOffset(diagonal, 2), 45, 0.55)
	line(folded, "CreaseB", UDim2.fromOffset(diagonal, 2), -45, 0.55)
	strip = UIKit.frame(folded, {
		Name = "Strip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, foldSide * 0.2, 0.5, foldSide * 0.08),
		Size = UDim2.fromOffset(foldSide * 0.34, foldSide * 1.3),
		Rotation = 38,
		ZIndex = 4,
	})
	UIKit.stroke(strip, UIKit.COLORS.ink, 2)

	-- 3) 펼친 쪽지. 펼치는 동안 글자가 잘려 보이도록 ClipsDescendants
	sheet = UIKit.frame(holder, {
		Name = "Sheet",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(paperW, paperH),
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 2,
	})
	UIKit.corner(sheet, 4)
	UIKit.stroke(sheet, UIKit.COLORS.ink, 2)
	-- 접었던 자국 (가운데 십자 + 대각선)
	line(sheet, "FoldV", UDim2.new(0, 2, 1, 0), 0, 0.8)
	line(sheet, "FoldH", UDim2.new(1, 0, 0, 2), 0, 0.8)
	titleLabel = UIKit.label(sheet, {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.1),
		Size = UDim2.fromScale(0.86, 0.3),
		ZIndex = 4,
		MaxTextSize = if compact then 26 else 34,
	})
	scoreLabel = UIKit.label(sheet, {
		Name = "Score",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.6, 0.34),
		ZIndex = 4,
		MaxTextSize = if compact then 40 else 54,
	})
	messageLabel = UIKit.label(sheet, {
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.86, 0.42),
		Font = UIKit.FONT_BODY,
		ZIndex = 4,
		TextWrapped = true,
		MaxTextSize = if compact then 18 else 24,
	})
	-- 선물 그림 (4.8절): 선물 모양을 작은 3D 창에 띄워 천천히 돌린다
	giftView = Instance.new("ViewportFrame")
	giftView.Name = "GiftView"
	giftView.AnchorPoint = Vector2.new(0.5, 0)
	giftView.BackgroundTransparency = 1
	giftView.Ambient = Color3.fromRGB(170, 170, 170)
	giftView.LightColor = Color3.fromRGB(255, 255, 255)
	giftView.LightDirection = Vector3.new(-1, -1, 1)
	giftView.ZIndex = 4
	giftView.Visible = false
	giftView.Parent = sheet
	giftCamera = Instance.new("Camera")
	giftCamera.FieldOfView = 30
	giftCamera.Parent = giftView
	giftView.CurrentCamera = giftCamera
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function setTextTransparency(value: number)
	titleLabel.TextTransparency = value
	scoreLabel.TextTransparency = value
	messageLabel.TextTransparency = value
end

-- 내용을 채운다. 꽝 쪽지는 일반 쪽지 색으로 접혀 있다가 펼치면 웃긴 낙서가 나온다
local function fill(treasureType: string, score: number)
	local shownType = TreasureConfig.publicType(treasureType)
	local color = TreasureConfig.Types[shownType].color
	folded.BackgroundColor3 = color
	strip.BackgroundColor3 = Color3.new(color.R * 0.92, color.G * 0.92, color.B * 0.92)
	sheet.BackgroundColor3 = color
	if TreasureConfig.isDud(treasureType) then
		titleLabel.Text = Localization.get("Reveal.DudTitle")
		titleLabel.TextColor3 = Color3.fromRGB(120, 120, 130)
		scoreLabel.Text = ""
		messageLabel.Text = Localization.get(DUD_LINES[math.random(1, #DUD_LINES)])
		messageLabel.Visible = true
	else
		titleLabel.Text =
			Localization.format("Collect.You", { treasure = Localization.get("Treasure." .. treasureType) })
		titleLabel.TextColor3 = UIKit.COLORS.ink
		scoreLabel.Text = Localization.format("Collect.Popup", { score = score })
		scoreLabel.TextColor3 = if treasureType == "Normal" then UIKit.COLORS.ink else Color3.fromRGB(200, 60, 40)
		messageLabel.Text = ""
		messageLabel.Visible = false
	end
	clearGift()
	-- 선물이 나오는 쪽지(특별·황금)는 처음부터 그림 자리를 둔 배치로 펼친다
	local hasGift = RewardConfig.poolFor(treasureType) ~= nil
	sheetH = if hasGift then math.floor(paperH * GIFT_HEIGHT_RATIO) else paperH
	setGiftLayout(hasGift)
end

-- 선물 쪽지 배치 (4.8절): 위에 쪽지 이름, 가운데 큰 선물 그림, 그 아래 "다음 판에 ○○!", 맨 아래 작은 점수
function setGiftLayout(on: boolean)
	giftView.Visible = on
	if on then
		titleLabel.Position = UDim2.fromScale(0.5, 0.05)
		titleLabel.Size = UDim2.fromScale(0.86, 0.16)
		giftView.Position = UDim2.fromScale(0.5, 0.21)
		giftView.Size = UDim2.fromScale(0.62, 0.47)
		messageLabel.Position = UDim2.fromScale(0.5, 0.68)
		messageLabel.Size = UDim2.fromScale(0.9, 0.15)
		scoreLabel.Position = UDim2.fromScale(0.5, 0.84)
		scoreLabel.Size = UDim2.fromScale(0.4, 0.12)
	else
		titleLabel.Position = UDim2.fromScale(0.5, 0.1)
		titleLabel.Size = UDim2.fromScale(0.86, 0.3)
		messageLabel.Position = UDim2.fromScale(0.5, 0.42)
		messageLabel.Size = UDim2.fromScale(0.86, 0.42)
		scoreLabel.Position = UDim2.fromScale(0.5, 0.42)
		scoreLabel.Size = UDim2.fromScale(0.6, 0.34)
	end
	messageLabel.TextColor3 = if on then Color3.fromRGB(150, 70, 200) else UIKit.COLORS.ink
end

function clearGift()
	if giftSpin then
		giftSpin:Disconnect()
		giftSpin = nil
	end
	if giftModel then
		giftModel:Destroy()
		giftModel = nil
	end
end

-- 선물 모양을 3D 창 가운데에 놓고 카메라를 맞춘다. 좌우로 천천히 흔들어 입체로 보이게
local function showGiftModel(itemId: string)
	clearGift()
	local model, backView = RewardGear.preview(itemId)
	if not model then
		return
	end
	local center, extent = RewardGear.bounds(model)
	local base = model:GetPivot()
	model.Parent = giftView
	giftModel = model
	local facing = if backView then 1 else -1 -- 캐릭터 앞은 -Z, 망토는 등(+Z)에서 본다
	local distance = extent / (2 * math.tan(math.rad(giftCamera.FieldOfView / 2))) * 1.05
	local eye = center + Vector3.new(if backView then 0.8 else 0.3, 0.25, facing).Unit * distance
	giftCamera.CFrame = CFrame.lookAt(eye, center)
	local started = os.clock()
	giftSpin = RunService.RenderStepped:Connect(function()
		if not holder.Visible or giftModel ~= model then
			return
		end
		local angle = math.sin((os.clock() - started) * 1.6) * math.rad(28)
		model:PivotTo(CFrame.new(center) * CFrame.Angles(0, angle, 0) * CFrame.new(-center) * base)
	end)
end

-- 방금 펼친 쪽지에 받은 선물을 보여 준다 (TreasureCollected 바로 뒤에 RewardEarned가 온다)
function NoteRevealController.showGift(itemId: string)
	if not RewardConfig.get(itemId) or not holder.Visible then
		return
	end
	setGiftLayout(true)
	messageLabel.Text = Localization.format("Reward.NextRound", { item = Localization.get("Reward." .. itemId) })
	messageLabel.Visible = true
	pcall(showGiftModel, itemId) -- 그림이 안 만들어져도 글자는 보인다
end

function NoteRevealController.show(treasureType: string, score: number)
	if not TreasureConfig.Types[treasureType] then
		return
	end
	token += 1
	local my = token
	fill(treasureType, score)

	-- 최종 모습으로 먼저 맞춰 두고(트윈이 없어도 내용이 보이게), 애니메이션 시작 상태로 되돌린다
	holder.Visible = true
	folded.Visible = true
	folded.Rotation = -8
	strip.Position = UDim2.new(0.5, foldSide * 0.2, 0.5, foldSide * 0.08)
	strip.Rotation = 38
	strip.BackgroundTransparency = 0
	sheet.Visible = false
	sheet.Size = UDim2.fromOffset(paperW, sheetH)
	setTextTransparency(0)
	scale.Scale = 0.3

	-- 1) 톡 튀어나오기
	tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(folded, 0.22, { Rotation = 4 }, Enum.EasingStyle.Back)
	-- 2) 띠 빼내기
	AudioController.play("NoteSlide")
	tween(strip, 0.22, {
		Position = UDim2.new(0.5, foldSide * 0.9, 0.5, -foldSide * 0.7),
		Rotation = 70,
		BackgroundTransparency = 1,
	}, Enum.EasingStyle.Quad, 0.3)
	task.delay(0.55, function()
		if my ~= token then
			return
		end
		-- 3) 가로로 펼치고, 세로로 펼친다
		AudioController.play("NoteUnfold")
		folded.Visible = false
		sheet.Visible = true
		sheet.Size = UDim2.fromOffset(foldSide, foldSide)
		setTextTransparency(1)
		tween(sheet, 0.2, { Size = UDim2.fromOffset(paperW, foldSide) })
		tween(sheet, 0.22, { Size = UDim2.fromOffset(paperW, sheetH) }, Enum.EasingStyle.Back, 0.22)
		for _, label in { titleLabel, scoreLabel, messageLabel } do
			tween(label, 0.25, { TextTransparency = 0 }, Enum.EasingStyle.Quad, 0.4)
		end
	end)
	-- 5) 잠시 보여 주고 작아지며 사라지기
	local hold = HOLD_SECONDS
		+ (if TreasureConfig.isDud(treasureType) or RewardConfig.poolFor(treasureType) then 0.6 else 0)
	task.delay(0.55 + 0.45 + hold, function()
		if my ~= token then
			return
		end
		tween(scale, 0.2, { Scale = 0.2 }, Enum.EasingStyle.Quad)
		task.delay(0.2, function()
			if my == token then
				holder.Visible = false
			end
		end)
	end)
end

function NoteRevealController.isShowing(): boolean
	return holder ~= nil and holder.Visible
end

function NoteRevealController.init()
	build()
	-- 특별 쪽지 장면(6.6절) 중에는 쪽지 펼치기와 선물 그림을 장면이 끝날 때까지 미룬다
	local waitingForMoment = false
	local pendingGift: string? = nil
	Remotes.get("TreasureCollected").OnClientEvent:Connect(function(info)
		if info.collectorId ~= ClientState.myId then
			return
		end
		if SpecialMomentController.isPlaying() then
			waitingForMoment = true
			pendingGift = nil
			SpecialMomentController.whenDone(function()
				waitingForMoment = false
				if ClientState.round.state ~= "Playing" then
					return
				end
				NoteRevealController.show(info.treasureType, info.score or 0)
				if pendingGift then
					NoteRevealController.showGift(pendingGift)
					pendingGift = nil
				end
			end)
			return
		end
		NoteRevealController.show(info.treasureType, info.score or 0)
	end)
	Remotes.get("RewardEarned").OnClientEvent:Connect(function(info)
		if typeof(info) == "table" and typeof(info.itemId) == "string" then
			if waitingForMoment then
				pendingGift = info.itemId
				return
			end
			NoteRevealController.showGift(info.itemId)
		end
	end)
	ClientState.onRound(function(payload)
		if payload.state ~= "Playing" then
			token += 1
			holder.Visible = false
		end
	end)
end

return NoteRevealController
