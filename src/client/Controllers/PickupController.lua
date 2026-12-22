-- PickupController: 줍기·찾아보기 버튼과 E 키 (기획서 6.2, 4.10절)
--   * 가장 가까운 보물이 5스터드 이하면 "줍기", 아니고 뒤져 볼 소품 옆이면 "찾아보기"
--   * 화면 버튼(모바일·PC 공통) + 키보드 E / 게임패드 X (ContextActionService)
--   * 모바일: 기본 점프 버튼의 왼쪽 위, 엄지가 닿는 위치 (태블릿은 점프 버튼이 커서 더 비켜난다)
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

local button: TextButton
local touch = false
local mode: string? = nil -- "pickup" | "search"
local bound = false
local lastPress = 0
local requested: { [string]: number } = {}

local function tryPickup()
	local target = TreasureFeedbackController.getPickupTarget()
	if not target then
		return
	end
	local now = os.clock()
	if now - lastPress < PRESS_COOLDOWN then
		return
	end
	-- 같은 보물에 응답을 기다리는 중이면 다시 보내지 않음
	if requested[target.id] and now - requested[target.id] < 1 then
		return
	end
	lastPress = now
	requested[target.id] = now
	Remotes.get("RequestPickup"):FireServer(target.id)
end

local function press()
	if mode == "search" then
		SearchController.search()
	else
		tryPickup()
	end
end

local function onAction(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		press()
	end
	return Enum.ContextActionResult.Sink
end

local function touchPosition(): UDim2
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
	button.Activated:Connect(press)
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
		elseif SearchController.canSearch() then
			setMode("search")
		else
			setMode(nil)
		end
	end)
end

return PickupController
