-- CollectionController: 개인 기록과 보물 도감 (기획서 11.3, 12절)
-- 화면 왼쪽의 "기록" 버튼으로 연다. 기록은 서버가 RecordUpdated로 보내준다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)
local TreasureConfig = require(Shared.TreasureConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local CollectionController = {}

local L = Localization.get
local F = Localization.format
local C = UIKit.COLORS

local FIELD = { Normal = "normalFound", Golden = "goldenFound", Special = "specialFound", Event = "eventFound" }

-- 참가자에게 기록 버튼을 숨기는 라운드 단계
local HIDDEN_STATES = { Countdown = true, Playing = true, Ending = true, Results = true }

local record = nil
local panel: Frame
local statsFrame: Frame
local bookFrame: Frame
local openButton: TextButton

local function clearChildren(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function refresh()
	if not panel then
		return
	end
	clearChildren(statsFrame)
	clearChildren(bookFrame)
	local r = record or {}
	local stats = {
		{ "Record.Rounds", r.roundsPlayed or 0 },
		{ "Record.Wins", r.wins or 0 },
		{ "Record.Best", r.bestScore or 0 },
		{ "Record.Total", r.totalCollected or 0 },
	}
	for i, s in stats do
		local cell =
			UIKit.frame(statsFrame, { LayoutOrder = i, Size = UDim2.new(0.5, -4, 0, 50), BackgroundColor3 = C.white })
		UIKit.corner(cell, 8)
		UIKit.label(cell, {
			Size = UDim2.new(1, -8, 0.45, 0),
			Position = UDim2.new(0, 4, 0, 2),
			Text = L(s[1]),
			Font = UIKit.FONT_BODY,
			MaxTextSize = 14,
		})
		UIKit.label(cell, {
			Size = UDim2.new(1, -8, 0.5, 0),
			Position = UDim2.new(0, 4, 0.48, 0),
			Text = tostring(s[2]),
			MaxTextSize = 22,
		})
	end
	for i, typeName in TreasureConfig.Order do
		local info = TreasureConfig.Types[typeName]
		local count = r[FIELD[typeName]] or 0
		local cell =
			UIKit.frame(bookFrame, { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = C.white })
		UIKit.corner(cell, 8)
		local swatch = UIKit.frame(cell, {
			Position = UDim2.new(0, 8, 0.5, -12),
			Size = UDim2.fromOffset(32, 24),
			BackgroundColor3 = if count > 0 then info.color else Color3.fromRGB(200, 200, 200),
		})
		UIKit.corner(swatch, 4)
		UIKit.stroke(swatch, C.ink, 1)
		UIKit.label(cell, {
			Position = UDim2.new(0, 50, 0, 0),
			Size = UDim2.new(0.5, -50, 1, 0),
			Text = if count > 0 then L(info.nameKey) else "???",
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 18,
		})
		UIKit.label(cell, {
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.new(0.5, -8, 1, 0),
			Text = if count > 0 then F("Collection.Found", { count = count }) else L("Collection.NotYet"),
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = UIKit.FONT_BODY,
			MaxTextSize = 15,
		})
	end
end

local function build()
	local gui = UIKit.screen("CollectionGui", 15)
	openButton = UIKit.button(gui, {
		Name = "Open",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.62, 0),
		Size = if UIKit.isCompact() then UDim2.fromOffset(64, 32) else UDim2.fromOffset(78, 40),
		Text = L("Record.Button"),
		MaxTextSize = 18,
	})
	UIKit.stroke(openButton, C.ink, 2)

	panel = UIKit.frame(gui, {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.85, 0.85),
		Visible = false,
	})
	UIKit.corner(panel, 16)
	UIKit.stroke(panel, C.ink, 3)
	UIKit.padding(panel, 10)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 540)
	limit.Parent = panel
	UIKit.onLayout(function(portrait)
		-- 세로에서는 화면 아래 40%가 모두 이동 조작 자리라서 버튼을 그 위로 올린다
		openButton.Position = UDim2.new(0, 8, if portrait then 0.5 else 0.62, 0)
		panel.Size = UDim2.fromScale(if portrait then 0.92 else 0.85, 0.85)
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, 0, 1, -44)
	scroll.Position = UDim2.new(0, 0, 0, 44)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = panel
	UIKit.list(scroll, 8)

	UIKit.label(panel, { Size = UDim2.new(1, -90, 0, 36), Text = L("Record.Title"), MaxTextSize = 26 })
	local close = UIKit.button(panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(84, 34),
		Text = L("Common.Close"),
		BackgroundColor3 = C.accent,
		MaxTextSize = 18,
	})

	statsFrame = UIKit.frame(scroll, {
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -4, 0, 50)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = statsFrame
	UIKit.label(
		scroll,
		{ LayoutOrder = 2, Size = UDim2.new(1, -8, 0, 30), Text = L("Collection.Title"), MaxTextSize = 22 }
	)
	bookFrame = UIKit.frame(scroll, {
		LayoutOrder = 3,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	UIKit.list(bookFrame, 6)
	-- 지금 들어와 있는 서버의 게임 버전 (새로 게시한 내용이 보이는지 확인할 때)
	local okVersion, placeVersion = pcall(function()
		return game.PlaceVersion
	end)
	UIKit.label(scroll, {
		Name = "Version",
		LayoutOrder = 99,
		Size = UDim2.new(1, -8, 0, 22),
		Text = F(
			"Record.Version",
			{ version = if okVersion and placeVersion ~= nil then tostring(placeVersion) else "?" }
		),
		Font = UIKit.FONT_BODY,
		TextTransparency = 0.45,
		MaxTextSize = 14,
	})

	openButton.Activated:Connect(function()
		panel.Visible = not panel.Visible
		refresh()
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function CollectionController.init()
	build()
	refresh()
	Remotes.get("RecordUpdated").OnClientEvent:Connect(function(newRecord)
		record = newRecord
		refresh()
	end)
	-- 보물찾기 중에는 버튼을 숨겨 화면을 가리지 않는다 (11.2절: 큰 UI 상시 표시 안 함).
	-- "그만!" 문구와 시상식·결과 화면이 끝날 때까지 숨기고, 대기실로 돌아오면 다시 보인다
	local function refreshButton()
		local hidden = ClientState.isInRound() and HIDDEN_STATES[ClientState.round.state] == true
		openButton.Visible = not hidden
		if hidden then
			panel.Visible = false
		end
	end
	ClientState.onRound(refreshButton)
	-- 참가 표시(InRound)가 라운드 신호보다 늦게 도착해도 버튼이 남지 않게
	Players.LocalPlayer:GetAttributeChangedSignal("InRound"):Connect(refreshButton)
end

return CollectionController
