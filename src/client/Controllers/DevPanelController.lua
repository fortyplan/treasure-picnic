-- DevPanelController: Studio 테스트 전용 패널
--   * 시간대 전환 버튼 (낮 / 노을 / 밤)
--   * 다음 판 맵 지정 버튼 (소풍 공원 / 햇살 해변)
--   * 순간이동 버튼 (대기실 / 출발선 / 안전 지점)
--   * 단계 건너뛰기 (대기 시간, 카운트다운, 라운드를 바로 끝냄)
-- Studio에서만 보인다. 게시된 게임에서는 만들어지지 않는다.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Remotes = require(Shared.Remotes)
local Localization = require(Shared.Localization)

local DevPanelController = {}

local function makeButton(parent: Instance, text: string, order: number, onClick: () -> ())
	local button = Instance.new("TextButton")
	button.Name = text
	button.LayoutOrder = order
	button.Size = UDim2.new(1, 0, 0, 30)
	button.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
	button.TextColor3 = Color3.fromRGB(60, 45, 30)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.Text = text
	button.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	button.Activated:Connect(onClick)
	button.Parent = parent
	return button
end

local function build()
	local remote = Remotes.get("DevCommand")

	local gui = Instance.new("ScreenGui")
	gui.Name = "DevPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 10, 0.5, 0)
	frame.Size = UDim2.fromOffset(150, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	frame.BackgroundTransparency = 0.25
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(padding :: any)[side] = UDim.new(0, 8)
	end
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local title = Instance.new("TextLabel")
	title.LayoutOrder = 0
	title.Size = UDim2.new(1, 0, 0, 36)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextWrapped = true
	title.Parent = frame
	title.Size = UDim2.new(1, 0, 0, 54)
	local function mapName(id: unknown): string
		return if typeof(id) == "string" then Localization.get("Map." .. id) else "-"
	end
	local function refreshTitle()
		local current = Lighting:GetAttribute("TimeOfDay")
		local value = if typeof(current) == "string" then Localization.get("TimeOfDay." .. current) else "-"
		local mapLine = Localization.format("Dev.Map", { value = mapName(workspace:GetAttribute("CurrentMap")) })
		local nextMap = workspace:GetAttribute("NextMap")
		if typeof(nextMap) == "string" then
			mapLine ..= " → " .. mapName(nextMap)
		end
		title.Text = Localization.get("Dev.Title")
			.. "\n"
			.. Localization.format("Dev.TimeOfDay", { value = value })
			.. "\n"
			.. mapLine
	end
	refreshTitle()
	Lighting:GetAttributeChangedSignal("TimeOfDay"):Connect(refreshTitle)
	workspace:GetAttributeChangedSignal("CurrentMap"):Connect(refreshTitle)
	workspace:GetAttributeChangedSignal("NextMap"):Connect(refreshTitle)

	local order = 1
	for _, name in GameConfig.TIME_OF_DAY do
		makeButton(
			frame,
			Localization.format("Dev.TimeOfDay", { value = Localization.get("TimeOfDay." .. name) }),
			order,
			function()
				remote:FireServer("SetTimeOfDay", name)
			end
		)
		order += 1
	end
	local mapIds = workspace:GetAttribute("MapIds")
	if typeof(mapIds) == "string" then
		for _, id in string.split(mapIds, ",") do
			makeButton(frame, Localization.format("Dev.NextMap", { map = mapName(id) }), order, function()
				remote:FireServer("NextMap", id)
			end)
			order += 1
		end
	end
	for _, target in
		{
			{ "Lobby", "Dev.TeleportLobby" },
			{ "StartLine", "Dev.TeleportStartLine" },
			{ "SafeSpawn", "Dev.TeleportSafeSpawn" },
		}
	do
		makeButton(frame, Localization.get(target[2]), order, function()
			remote:FireServer("Teleport", target[1])
		end)
		order += 1
	end
	makeButton(frame, Localization.get("Dev.SkipStage"), order, function()
		remote:FireServer("SkipStage", "")
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function DevPanelController.init()
	if not (RunService:IsStudio() and GameConfig.DEV.ENABLE_DEV_PANEL) then
		return
	end
	task.spawn(build)
end

return DevPanelController
