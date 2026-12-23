-- PickupController: 줍기·찾아보기 버튼과 E 키 (기획서 6.2, 4.10절)
--   * 가장 가까운 보물이 5스터드 이하면 "줍기", 아니고 뒤져 볼 소품 옆이면 "찾아보기"
--   * 화면 버튼(모바일·PC 공통) + 키보드 E / 게임패드 X (ContextActionService)
--   * 모바일 가로: 기본 점프 버튼의 왼쪽 위, 엄지가 닿는 위치 (태블릿은 점프 버튼이 커서 더 비켜난다)
--   * 모바일 세로: 오른쪽 끝, 이동 조작 자리(아래 40%) 바로 위
--   * 손가락이 닿는 순간 눌린 것으로 친다. Activated는 손을 뗄 때 와서, 달리면서 누르면
--     떼기 전에 쪽지를 지나쳐 버튼이 사라지고 눌림도 함께 사라졌다
--   * 바로 처리할 수 없을 때 누른 것(점프 중, 앞 요청의 답을 기다리는 중)은 잠깐 기억했다가 처리한다
--   * 서버에는 보물 ID만 보낸다. 연타해도 서버가 중복을 막는다

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local UIKit = require(script.Parent.Parent.UI.UIKit)
local SearchController = require(script.Parent.SearchController)
local TreasureFeedbackController = require(script.Parent.TreasureFeedbackController)

local PickupController = {}

local ACTION = "TP_Pickup"
local PRESS_COOLDOWN = 0.2
local RESEND_SECONDS = 0.35 -- 같은 쪽지를 다시 요청하기까지. 거절되면 답이 오지 않아서 길면 버튼이 먹통처럼 보인다
local REMEMBER_SECONDS = 0.6 -- 누른 것을 기억하는 시간
local TOUCH_MARGIN = 14 -- 보이는 동그라미보다 넓게 눌리는 폭 (점프 버튼이 없는 왼쪽·위)
local TOUCH_MARGIN_NEAR_JUMP = 6 -- 점프 버튼 쪽(오른쪽·아래)

local button: TextButton
local touch = false
local mode: string? = nil -- "pickup" | "search"
local bound = false
local lastPress = 0
local requested: { [string]: number } = {}
local remembered: { mode: string, id: string, untilTime: number }? = nil

local function currentTarget()
	return if mode == "search" then SearchController.getTarget() else TreasureFeedbackController.getPickupTarget()
end

-- 지금 보낼 수 있으면 보내고 true
local function send(id: string): boolean
	if mode == "search" then
		SearchController.search()
		return true
	end
	local now = os.clock()
	if now - lastPress < PRESS_COOLDOWN then
		return false
	end
	-- 같은 보물에 응답을 기다리는 중이면 다시 보내지 않음
	if requested[id] and now - requested[id] < RESEND_SECONDS then
		return false
	end
	lastPress = now
	requested[id] = now
	Remotes.get("RequestPickup"):FireServer(id)
	return true
end

local function press()
	local target = currentTarget()
	if not target or not mode then
		return
	end
	remembered = nil
	if not target.reachable or not send(target.id) then
		remembered = { mode = mode, id = target.id, untilTime = os.clock() + REMEMBER_SECONDS }
	end
end

-- 기억해 둔 눌림: 같은 대상이 아직 앞에 있고 손이 닿으면 보낸다
local function flushRemembered()
	local waiting = remembered
	if not waiting then
		return
	end
	if os.clock() > waiting.untilTime then
		remembered = nil
		return
	end
	local target = currentTarget()
	if mode == waiting.mode and target and target.id == waiting.id and target.reachable and send(target.id) then
		remembered = nil
	end
end

-- 손가락·마우스가 버튼 위에서 처음 닿았을 때만 (다른 곳을 누른 채 미끄러져 들어온 것은 Change로 온다)
local function onInputBegan(input: InputObject)
	local kind = input.UserInputType
	if
		input.UserInputState == Enum.UserInputState.Begin
		and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1)
	then
		press()
	end
end

local function onAction(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		press()
	end
	return Enum.ContextActionResult.Sink
end

local function touchPosition(): UDim2
	if UIKit.isPortrait() then
		-- 세로에서는 화면 아래 40% 전체(좌우 끝까지)가 이동 조작 자리라, 그 안에 두면 누른 손가락이
		-- 이동으로 먹힐 수 있다. 바로 위 오른쪽 끝에 둔다
		return UDim2.new(1, -16, 0.6, -20)
	end
	return UDim2.new(1, -UIKit.jumpButtonWidth(), 1, if UIKit.hasBigJumpButton() then -150 else -96)
end

local function build()
	local gui = UIKit.screen("PickupGui", 6)
	touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local compact = UIKit.isCompact()
	local touchSize = if compact then 64 else 86
	button = UIKit.button(gui, {
		Name = "Pickup",
		AnchorPoint = Vector2.new(1, 1),
		-- 터치: 점프 버튼(오른쪽 아래)의 왼쪽 위. PC: 화면 아래 가운데보다 오른쪽
		Position = if touch then touchPosition() else UDim2.new(0.5, 190, 1, -70),
		Size = UDim2.fromOffset(if touch then touchSize else 120, if touch then touchSize else 52),
		BackgroundColor3 = UIKit.COLORS.gold,
		Text = "",
		Visible = false,
		MaxTextSize = 26,
	})
	if touch then
		-- 동그란 버튼 (UIKit.button이 만든 모서리를 바꾼다. UICorner가 둘이면 하나만 먹는다)
		(button:FindFirstChild("Corner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
		button.BackgroundTransparency = 0.1
	end
	UIKit.stroke(button, UIKit.COLORS.ink, 3)
	if touch then
		-- 눌리는 자리는 보이는 동그라미보다 조금 넓게
		local pad = Instance.new("TextButton")
		pad.Name = "TouchArea"
		pad.Text = ""
		pad.BackgroundTransparency = 1
		pad.Position = UDim2.fromOffset(-TOUCH_MARGIN, -TOUCH_MARGIN)
		pad.Size = UDim2.new(1, TOUCH_MARGIN + TOUCH_MARGIN_NEAR_JUMP, 1, TOUCH_MARGIN + TOUCH_MARGIN_NEAR_JUMP)
		pad.Parent = button
		pad.InputBegan:Connect(onInputBegan)
	else
		button.InputBegan:Connect(onInputBegan)
	end
	if touch then
		UIKit.onLayout(function()
			button.Position = touchPosition()
		end)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function setMode(newMode: string?)
	if newMode == mode then
		return
	end
	mode = newMode
	local available = newMode ~= nil
	button.Visible = available
	if newMode == "search" then
		button.Text = if touch
			then Localization.get("Search.ButtonTouch")
			else Localization.get("Search.Button") .. "  [E]"
		button.BackgroundColor3 = UIKit.COLORS.sky
	elseif newMode == "pickup" then
		button.Text = Localization.get("Pickup.Button") .. (if touch then "" else "  [E]")
		button.BackgroundColor3 = UIKit.COLORS.gold
	end
	if available and not bound then
		ContextActionService:BindAction(ACTION, onAction, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
		bound = true
	elseif not available and bound then
		ContextActionService:UnbindAction(ACTION)
		bound = false
	end
end

function PickupController.init()
	build()
	RunService.Heartbeat:Connect(function()
		-- 눈에 보이는 쪽지가 먼저
		if TreasureFeedbackController.getPickupTarget() then
			setMode("pickup")
		elseif SearchController.getTarget() then
			setMode("search")
		else
			setMode(nil)
		end
		flushRemembered()
	end)
end

return PickupController
