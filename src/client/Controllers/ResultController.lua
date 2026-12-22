-- ResultController: 라운드 결과 화면 (기획서 10.4절)
-- 시상식(PodiumController)을 보는 사람은 시상식이 끝난 뒤에 열린다.
-- 순위, 이름([BOT] 구분), 점수, 총 보물 수, 종류별 개수, 우승자 표시

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local PodiumController = require(script.Parent.PodiumController)

local ResultController = {}

local L = Localization.get
local F = Localization.format
local C = UIKit.COLORS

local gui: ScreenGui
local panel: Frame
local rowsFrame: ScrollingFrame
local note: TextLabel

local lastResult = nil

local function hide()
	panel.Visible = false
end

local function addRow(order: number, row)
	local mine = row.participantId == ClientState.myId
	local tall = UIKit.isPortrait() -- 세로: 줄을 조금 높여서 종류별 개수가 한 줄을 다 쓰게
	local line = UIKit.frame(rowsFrame, {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, if tall then 48 else 40),
		BackgroundColor3 = if mine then Color3.fromRGB(255, 240, 190) else C.white,
	})
	UIKit.corner(line, 8)
	local name = row.name .. (if mine then (" (" .. L("Result.You") .. ")") else "")
	UIKit.label(line, {
		Size = UDim2.new(0.12, 0, 1, 0),
		Text = (if row.isWinner then "👑" else "") .. tostring(row.rank),
		MaxTextSize = 20,
	})
	UIKit.label(line, {
		Position = UDim2.new(0.12, 0, 0, 2),
		Size = UDim2.new(0.5, 0, 0.55, 0),
		Text = name,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if row.isBot then Color3.fromRGB(110, 110, 125) else C.ink,
		MaxTextSize = 18,
	})
	UIKit.label(line, {
		Position = UDim2.new(0.12, 0, 0.55, 0),
		Size = UDim2.new(if tall then 0.86 else 0.6, 0, 0.42, 0),
		Text = F("Result.Detail", row),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = UIKit.FONT_BODY,
		MaxTextSize = 12,
	})
	UIKit.label(line, {
		Position = UDim2.new(if tall then 0.62 else 0.72, 0, 0, 0),
		Size = UDim2.new(if tall then 0.38 else 0.28, -6, if tall then 0.58 else 1, 0),
		Text = F("HUD.Points", { score = row.score }) .. "  ·  " .. tostring(row.count),
		TextXAlignment = Enum.TextXAlignment.Right,
		MaxTextSize = 18,
	})
end

local function render(result)
	lastResult = result
	for _, child in rowsFrame:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, row in result.rows do
		addRow(i, row)
	end
	if not result.winsCounted then
		note.Text = L("Result.NoWinFewHumans")
	elseif result.winnerCount == 0 and result.rows[1] and result.rows[1].isBot then
		note.Text = L("Result.NoWinBot")
	else
		note.Text = ""
	end
	panel.Visible = true
end

-- 시상식을 보는 중이면 끝난 뒤에 연다 (10.5절)
local shownSerial = 0
local function show(result)
	shownSerial += 1
	local serial = shownSerial
	PodiumController.whenDone(function()
		if serial == shownSerial and ClientState.round.state == "Results" then
			render(result)
		end
	end)
end

local function build()
	gui = UIKit.screen("ResultGui", 20)
	panel = UIKit.frame(gui, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.85),
		Visible = false,
	})
	UIKit.corner(panel, 16)
	UIKit.stroke(panel, C.ink, 3)
	UIKit.padding(panel, 10)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 620)
	limit.Parent = panel
	UIKit.onLayout(function(portrait)
		panel.Size = UDim2.fromScale(if portrait then 0.94 else 0.9, if portrait then 0.9 else 0.85)
		if lastResult and panel.Visible then
			render(lastResult)
		end
	end)

	UIKit.label(panel, { Size = UDim2.new(1, -90, 0, 40), Text = L("Result.Title"), MaxTextSize = 30 })
	local close = UIKit.button(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(84, 36),
		Text = L("Result.Close"),
		BackgroundColor3 = C.accent,
		MaxTextSize = 18,
	})
	close.Activated:Connect(hide)
	note = UIKit.label(panel, {
		Position = UDim2.new(0, 0, 0, 42),
		Size = UDim2.new(1, 0, 0, 22),
		Font = UIKit.FONT_BODY,
		MaxTextSize = 15,
	})
	rowsFrame = Instance.new("ScrollingFrame")
	rowsFrame.Position = UDim2.new(0, 0, 0, 68)
	rowsFrame.Size = UDim2.new(1, 0, 1, -68)
	rowsFrame.BackgroundTransparency = 1
	rowsFrame.BorderSizePixel = 0
	rowsFrame.ScrollBarThickness = 6
	rowsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rowsFrame.CanvasSize = UDim2.new()
	rowsFrame.Parent = panel
	UIKit.list(rowsFrame, 4)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function ResultController.init()
	build()
	Remotes.get("ResultUpdated").OnClientEvent:Connect(show)
	ClientState.onRound(function(payload)
		if payload.state ~= "Results" then
			hide()
		end
	end)
end

return ResultController
