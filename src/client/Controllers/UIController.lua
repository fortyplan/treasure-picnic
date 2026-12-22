-- UIController: 대기실 안내, 게임 진행 화면(HUD), 중앙 알림, 카운트다운 (기획서 11절)
--
-- 화면 배치 (11.1절)
--   상단: 남은 시간, 현재 순위       하단: 내 점수, 보물 개수
--   오른쪽: 상위 순위표(접기 가능)   중앙: 짧은 알림
--   휴대폰: 가로는 맨 위 한 줄, 세로는 Roblox 버튼 줄 바로 아래 한 줄 (11.2절)
-- 줍기 버튼은 PickupController가 따로 그린다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)
local RewardConfig = require(Shared.RewardConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local AudioController = require(script.Parent.AudioController)
local NpcController = require(script.Parent.NpcController)

local UIController = {}

local L = Localization.get
local F = Localization.format
local C = UIKit.COLORS
local equippedGift: string? = nil -- 이번 판에 입은 쪽지 선물 이름 (출발 뒤 알림)

local gui: ScreenGui
local lobbyPanel: Frame
local lobbyTitle: TextLabel
local lobbySub: TextLabel
local hud: Frame
local timerLabel: TextLabel
local rankLabel: TextLabel
local scoreLabel: TextLabel
local countLabel: TextLabel
local standingsFrame: Frame
local standingsList: Frame
local standingsOpen = true
local announceLabel: TextLabel
local bigLabel: TextLabel
local announceToken = 0
local bigSize = UDim2.fromScale(0.4, 0.18)
local BAR_WIDTH = 236 -- 휴대폰 HUD 한 줄

function UIController.announce(text: string, color: Color3?, seconds: number?)
	announceToken += 1
	local token = announceToken
	announceLabel.Text = text
	announceLabel.TextColor3 = color or C.white
	announceLabel.Visible = true
	announceLabel.TextTransparency = 0
	task.delay(seconds or 2.2, function()
		if token == announceToken then
			announceLabel.Visible = false
		end
	end)
end

local function showBig(text: string, seconds: number)
	bigLabel.Text = text
	bigLabel.Visible = true
	bigLabel.Size = UDim2.fromScale(math.min(1, bigSize.X.Scale * 1.25), bigSize.Y.Scale * 1.22)
	TweenService:Create(bigLabel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = bigSize }):Play()
	task.delay(seconds, function()
		if bigLabel.Text == text then
			bigLabel.Visible = false
		end
	end)
end

local function build()
	gui = UIKit.screen("GameGui", 5)
	-- 휴대폰: HUD를 작게 만들고 위쪽 한 줄로 모은다 (시야 가림 줄이기)
	local compact = UIKit.isCompact()
	-- 휴대폰은 Roblox 기본 버튼 줄 높이까지 써서 HUD를 그 줄에 끼워 넣는다
	gui.IgnoreGuiInset = compact

	-- 대기실 안내 (상단 가운데)
	lobbyPanel = UIKit.frame(gui, {
		Name = "LobbyPanel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if compact then 12 else 8),
		Size = UDim2.new(0.5, 0, 0, if compact then 42 else 64),
		BackgroundTransparency = if compact then 0.25 else 0.1,
	})
	UIKit.corner(lobbyPanel, 12)
	UIKit.stroke(lobbyPanel, C.ink, 2)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = if compact then Vector2.new(300, 42) else Vector2.new(460, 64)
	limit.Parent = lobbyPanel
	lobbyTitle = UIKit.label(
		lobbyPanel,
		{ Size = UDim2.new(1, -16, 0.6, 0), Position = UDim2.new(0, 8, 0, 2), MaxTextSize = 26 }
	)
	lobbySub = UIKit.label(lobbyPanel, {
		Size = UDim2.new(1, -16, 0.38, 0),
		Position = UDim2.new(0, 8, 0.6, 0),
		Font = UIKit.FONT_BODY,
		MaxTextSize = 16,
	})

	-- 게임 HUD
	local bar: Frame? = nil
	hud = UIKit.frame(gui, { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	if compact then
		-- 휴대폰: Roblox 기본 버튼 줄(화면 맨 위)과 같은 높이에 얇은 알약 하나로 모은다
		--   [0:43 2위/10명 | 점수 100 6개]  → 게임 화면은 거의 가리지 않는다
		local pill = UIKit.frame(hud, {
			Name = "Bar",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 16),
			Size = UDim2.fromOffset(BAR_WIDTH, 34),
			BackgroundTransparency = 0.3,
		})
		bar = pill
		UIKit.corner(pill, 17)
		-- 칸은 비율로 나눈다 (좁은 세로 화면에서 알약이 줄어들 수 있음)
		local top = UIKit.frame(pill, {
			Name = "Top",
			Position = UDim2.fromScale(10 / BAR_WIDTH, 0),
			Size = UDim2.fromScale(104 / BAR_WIDTH, 1),
			BackgroundTransparency = 1,
		})
		timerLabel = UIKit.label(
			top,
			{ Size = UDim2.new(0.48, 0, 0.8, 0), Position = UDim2.fromScale(0, 0.1), MaxTextSize = 22 }
		)
		rankLabel = UIKit.label(top, {
			Size = UDim2.new(0.52, 0, 0.6, 0),
			Position = UDim2.fromScale(0.48, 0.2),
			Font = UIKit.FONT_BODY,
			MaxTextSize = 13,
		})
		UIKit.frame(pill, {
			Name = "Divider",
			Position = UDim2.fromScale(117 / BAR_WIDTH, 0.2),
			Size = UDim2.new(0, 2, 0.6, 0),
			BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.6,
		})
		local bottom = UIKit.frame(pill, {
			Name = "Bottom",
			Position = UDim2.fromScale(122 / BAR_WIDTH, 0),
			Size = UDim2.fromScale(104 / BAR_WIDTH, 1),
			BackgroundTransparency = 1,
		})
		scoreLabel = UIKit.label(
			bottom,
			{ Size = UDim2.new(0.58, 0, 0.7, 0), Position = UDim2.fromScale(0, 0.15), MaxTextSize = 16 }
		)
		countLabel = UIKit.label(bottom, {
			Size = UDim2.new(0.42, 0, 0.6, 0),
			Position = UDim2.fromScale(0.58, 0.2),
			Font = UIKit.FONT_BODY,
			MaxTextSize = 13,
		})
	else
		local top = UIKit.frame(hud, {
			Name = "Top",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 6),
			Size = UDim2.fromOffset(170, 70),
			BackgroundTransparency = 0.1,
		})
		UIKit.corner(top, 12)
		UIKit.stroke(top, C.ink, 2)
		timerLabel =
			UIKit.label(top, { Size = UDim2.new(1, -10, 0.62, 0), Position = UDim2.new(0, 5, 0, 2), MaxTextSize = 34 })
		rankLabel = UIKit.label(top, {
			Size = UDim2.new(1, -10, 0.34, 0),
			Position = UDim2.new(0, 5, 0.62, 0),
			Font = UIKit.FONT_BODY,
			MaxTextSize = 16,
		})

		local bottom = UIKit.frame(hud, {
			Name = "Bottom",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.fromOffset(240, 46),
			BackgroundTransparency = 0.1,
		})
		UIKit.corner(bottom, 12)
		UIKit.stroke(bottom, C.ink, 2)
		scoreLabel = UIKit.label(
			bottom,
			{ Size = UDim2.new(0.55, -6, 1, -8), Position = UDim2.new(0, 6, 0, 4), MaxTextSize = 24 }
		)
		countLabel = UIKit.label(bottom, {
			Size = UDim2.new(0.45, -6, 1, -8),
			Position = UDim2.new(0.55, 0, 0, 4),
			Font = UIKit.FONT_BODY,
			MaxTextSize = 18,
		})
	end

	-- 오른쪽 순위표 (접기 가능). 펼침·접힘 표시는 +/- (게임 글꼴에 ▾▸ 모양이 없어 안 보였음)
	standingsFrame = UIKit.frame(hud, {
		Name = "Standings",
		AnchorPoint = Vector2.new(1, 0),
		-- 휴대폰: 오른쪽 맨 위, 기본 버튼 줄 높이에 작은 버튼으로. 펼치면 넓어진다
		Position = if compact then UDim2.new(1, -12, 0, 16) else UDim2.new(1, -8, 0, 80),
		Size = UDim2.new(0, if compact then 84 else 170, 0, 30),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.dark,
		BackgroundTransparency = 0.35,
	})
	UIKit.corner(standingsFrame, 10)
	UIKit.padding(standingsFrame, if compact then 3 else 6)
	UIKit.list(standingsFrame, 4)
	local toggle = UIKit.button(standingsFrame, {
		Name = "Toggle",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, if compact then 28 else 24),
		Text = L("HUD.Standings") .. " -",
		MaxTextSize = 16,
	})
	standingsList = UIKit.frame(standingsFrame, {
		Name = "List",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	UIKit.list(standingsList, 2)
	-- 휴대폰: 순위표 너비와, 세로에서 그 왼쪽에 놓이는 HUD 한 줄의 너비
	local function layoutTopRow(portrait: boolean)
		if not compact or not bar then
			return
		end
		local y = if portrait then UIKit.BELOW_TOPBAR else 16
		local width = if not standingsOpen then 84 elseif portrait then 140 else 160
		standingsFrame.Position = UDim2.new(1, -12, 0, y)
		standingsFrame.Size = UDim2.new(0, width, 0, 30)
		if portrait then
			local camera = workspace.CurrentCamera
			local room = (if camera then camera.ViewportSize.X else 375) - width - 12 * 2 - 8
			bar.AnchorPoint = Vector2.new(0, 0)
			bar.Position = UDim2.new(0, 12, 0, y)
			bar.Size = UDim2.fromOffset(math.clamp(room, 120, BAR_WIDTH), 34)
		else
			bar.AnchorPoint = Vector2.new(0.5, 0)
			bar.Position = UDim2.new(0.5, 0, 0, y)
			bar.Size = UDim2.fromOffset(BAR_WIDTH, 34)
		end
	end
	toggle.Activated:Connect(function()
		standingsOpen = not standingsOpen
		standingsList.Visible = standingsOpen
		layoutTopRow(UIKit.isPortrait())
		toggle.Text = L("HUD.Standings") .. (if standingsOpen then " -" else " +")
	end)
	-- 휴대폰이나 좁은 화면에서는 처음부터 접어 둔다 (11.2절)
	local camera = workspace.CurrentCamera
	if compact or (camera and camera.ViewportSize.X < 700) then
		standingsOpen = false
		standingsList.Visible = false
		toggle.Text = L("HUD.Standings") .. " +"
	end

	-- 중앙 알림 (짧게)
	announceLabel = UIKit.label(gui, {
		Name = "Announce",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, if compact then 0.25 else 0.3),
		Size = UDim2.fromScale(0.7, 0.07),
		TextColor3 = C.white,
		TextStrokeTransparency = 0.3,
		Visible = false,
		MaxTextSize = if compact then 24 else 32,
	})
	bigLabel = UIKit.label(gui, {
		Name = "Big",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.4, 0.18),
		TextColor3 = C.gold,
		TextStrokeTransparency = 0.2,
		Visible = false,
		MaxTextSize = 96,
	})
	UIKit.onLayout(function(portrait)
		layoutTopRow(portrait)
		if portrait then
			-- 대기실 안내가 Roblox 버튼과 겹치지 않게 그 아래로, 글자 칸은 좌우로 넓게
			lobbyPanel.Position = UDim2.new(0.5, 0, 0, UIKit.BELOW_TOPBAR)
			lobbyPanel.Size = UDim2.new(0.9, 0, 0, 42)
			-- NPC 대화 상자와 펼친 순위표보다 아래
			announceLabel.Position = UDim2.new(0.5, 0, 0, 236)
			bigLabel.Position = UDim2.new(0.5, 0, 0.4, 90)
			announceLabel.Size = UDim2.fromScale(0.92, 0.08)
			bigSize = UDim2.fromScale(0.8, 0.14)
		else
			lobbyPanel.Position = UDim2.new(0.5, 0, 0, if compact then 12 else 8)
			lobbyPanel.Size = UDim2.new(0.5, 0, 0, if compact then 42 else 64)
			announceLabel.Position = UDim2.fromScale(0.5, if compact then 0.25 else 0.3)
			announceLabel.Size = UDim2.fromScale(0.7, 0.07)
			bigLabel.Position = UDim2.fromScale(0.5, 0.42)
			bigSize = UDim2.fromScale(0.4, 0.18)
		end
		bigLabel.Size = bigSize
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function refreshStandings()
	for _, child in standingsList:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for i, row in ClientState.standings do
		if i > 5 then
			break
		end
		local mine = row.participantId == ClientState.myId
		UIKit.label(standingsList, {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 20),
			Text = ("%d. %s  %d"):format(row.rank, row.name, row.score),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if mine then C.gold elseif row.isBot then C.bot else C.white,
			Font = UIKit.FONT_BODY,
			MaxTextSize = 15,
		})
	end
	local me = ClientState.myStanding()
	if me then
		rankLabel.Text = F("HUD.Rank", { rank = me.rank, total = #ClientState.standings })
		scoreLabel.Text = F("HUD.Score", { score = me.score })
		countLabel.Text = F("HUD.Count", { count = me.count })
	else
		rankLabel.Text = ""
		scoreLabel.Text = F("HUD.Score", { score = 0 })
		countLabel.Text = F("HUD.Count", { count = 0 })
	end
end

local lastCountdownShown = -1

-- 휴대폰 가로: 알림 자리가 NPC 대화 상자와 겹쳐서, 대화가 떠 있는 동안에는 그 아래로 내린다.
-- (세로는 알림이 처음부터 대화 상자 아래에 있고, PC는 대화 상자가 화면 아래쪽에 있다)
local DIALOG_BOTTOM = 136 -- 버튼 줄 58 + 여백 8 + 대화 상자 70
local function refreshAnnouncePlace()
	if not UIKit.isCompact() or UIKit.isPortrait() then
		return
	end
	local place = if NpcController.isDialogShowing()
		then UDim2.new(0.5, 0, 0.035, DIALOG_BOTTOM + 8)
		else UDim2.fromScale(0.5, 0.25)
	if announceLabel.Position ~= place then
		announceLabel.Position = place
	end
end

-- 매 프레임 같은 글자를 다시 넣지 않도록 (모바일 성능, 기획서 11.2절)
local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function refreshEveryFrame()
	refreshAnnouncePlace()
	local round = ClientState.round
	local inRound = ClientState.isInRound()
	local state = round.state
	local left = ClientState.secondsLeft()
	local playingView = inRound and (state == "Countdown" or state == "Playing" or state == "Ending")

	hud.Visible = playingView
	lobbyPanel.Visible = not playingView and state ~= "Results"

	if playingView then
		if state == "Countdown" then
			setText(timerLabel, UIKit.formatTime(GameConfig.ROUND_SECONDS))
			local n = left and math.ceil(left) or 0
			if n ~= lastCountdownShown and n >= 1 and n <= 5 then
				lastCountdownShown = n
				showBig(tostring(n), 0.9)
				AudioController.play("Tick")
			end
		else
			setText(timerLabel, UIKit.formatTime(left or 0))
		end
		local urgent = round.isFinalEvent and state == "Playing"
		timerLabel.TextColor3 = if urgent then Color3.fromRGB(230, 70, 90) else C.ink
	else
		lastCountdownShown = -1
		if state == "Waiting" then
			if left then
				setText(lobbyTitle, F("Lobby.NextRound", { seconds = math.ceil(left) }))
			else
				setText(lobbyTitle, L("Lobby.WaitingForPlayers"))
			end
		elseif state == "Preparing" then
			setText(lobbyTitle, L("Lobby.Preparing"))
		else
			setText(lobbyTitle, L("Lobby.RoundInProgress"))
		end
		setText(lobbySub, F("Lobby.Players", { count = round.humans or #Players:GetPlayers() }))
	end
end

function UIController.init()
	build()
	refreshStandings()
	ClientState.onStandings(refreshStandings)
	ClientState.onRound(function(payload)
		if not ClientState.isInRound() then
			return
		end
		if payload.state == "Countdown" then
			if typeof(payload.mapId) == "string" then
				UIController.announce(F("Map.Announce", { map = L("Map." .. payload.mapId) }), C.white, 3)
			else
				UIController.announce(L("State.Countdown"), C.white, 2)
			end
		elseif payload.state == "Playing" and not payload.isFinalEvent then
			showBig(L("State.Go"), 1.2)
			AudioController.play("Go")
			-- 지난 판 쪽지 선물을 입었으면 출발 뒤에 알려 준다 (4.8절)
			local gift = equippedGift
			equippedGift = nil
			if gift then
				task.delay(1.4, function()
					UIController.announce(F("Reward.Equipped", { items = gift }), C.gold, 3)
				end)
			end
		elseif payload.state == "Ending" then
			showBig(L("State.Ending"), 2.5)
			AudioController.play("End")
		end
	end)
	Remotes.get("RewardEquipped").OnClientEvent:Connect(function(items)
		if typeof(items) ~= "table" then
			return
		end
		local names = {}
		for _, id in { items.look, items.held } do
			if typeof(id) == "string" and RewardConfig.get(id) then
				table.insert(names, L("Reward." .. id))
			end
		end
		equippedGift = if #names > 0 then table.concat(names, " + ") else nil
	end)
	Remotes.get("FinalEventStarted").OnClientEvent:Connect(function()
		if ClientState.isInRound() then
			UIController.announce(L("Event.FinalStart"), C.sky, 3.5)
			AudioController.play("FinalEvent")
		end
	end)
	Remotes.get("TreasureCollected").OnClientEvent:Connect(function(info)
		if info.collectorId == ClientState.myId then
			return -- 내가 주운 쪽지는 NoteRevealController가 쪽지를 펼쳐서 보여 준다 (꽝 문구 포함)
		elseif info.treasureType == "Special" then
			-- 특별 쪽지는 전체 알림 (획득자 이름만, 위치는 알리지 않음)
			UIController.announce(F("Collect.SpecialAnnounce", { name = info.collectorName }), C.white, 2.5)
		end
	end)
	RunService.RenderStepped:Connect(refreshEveryFrame)
end

return UIController
