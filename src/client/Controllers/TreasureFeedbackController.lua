-- TreasureFeedbackController: 근접 반응 (기획서 5.2, 5.3절)
--   18스터드 이하: 화면 가장자리 전체가 은은하게 빛남
--    9스터드 이하: 작은 종소리 + 빛 강화
--    5스터드 이하: 줍기 버튼 표시 (PickupController)
-- 방향은 알려주지 않는다 (화면 전체에 고르게). 가장 가까운 보물 하나만 기준.
-- 벽·장애물 너머면 레이캐스트 1회로 확인해서 반응을 약하게.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)

local Reach = require(script.Parent.Parent.Reach)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local TreasureRenderController = require(script.Parent.TreasureRenderController)
local AudioController = require(script.Parent.AudioController)

local TreasureFeedbackController = {}

local player = Players.LocalPlayer
local edges = {}
local currentGlow = 0
local lastChime: { [string]: number } = {}

-- 가장 가까운 보물 (수평 거리, 높이 차 제한 포함) — PickupController도 사용
local nearest = nil
local nearestDistance = math.huge
local pickupTarget: Reach.Target? = nil -- 줍기 버튼이 가리키는 쪽지

function TreasureFeedbackController.getNearest()
	return nearest, nearestDistance
end

-- 줍기 버튼용. 놀이대 위처럼 높이 차가 커서 주울 수 없는 쪽지는 빼고 가장 가까운 것 (6.3절)
-- 옆에서 점프한 동안은 reachable = false로 잠깐 남는다 (Reach)
function TreasureFeedbackController.getPickupTarget(): Reach.Target?
	return pickupTarget
end

-- 빛 두께: 화면의 짧은 변 기준 비율. 기기마다 해상도·비율이 달라도
-- 네 변의 두께가 같아 보이도록 픽셀로 계산한다.
local EDGE_THICKNESS = 0.14
local lastViewport = Vector2.zero

local function resizeEdges()
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.zero
	if viewport == lastViewport or viewport.X <= 0 or viewport.Y <= 0 then
		return
	end
	lastViewport = viewport
	local thickness = math.floor(math.min(viewport.X, viewport.Y) * EDGE_THICKNESS)
	edges[1].Size = UDim2.new(1, 0, 0, thickness)
	edges[2].Size = UDim2.new(1, 0, 0, thickness)
	edges[3].Size = UDim2.new(0, thickness, 1, 0)
	edges[4].Size = UDim2.new(0, thickness, 1, 0)
end

local function buildEdges()
	local gui = UIKit.screen("ProximityGlow", 1)
	-- 화면 끝까지: 위쪽 메뉴 줄(IgnoreGuiInset)뿐 아니라 아이폰 노치·홈 바 같은
	-- 안전 영역 여백(ScreenInsets 기본값 CoreUISafeInsets)도 무시한다.
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	local specs = {
		{ Vector2.new(0, 0), UDim2.new(1, 0, 0.12, 0), 90 }, -- 위
		{ Vector2.new(0, 1), UDim2.new(1, 0, 0.12, 0), -90 }, -- 아래
		{ Vector2.new(0, 0), UDim2.new(0.08, 0, 1, 0), 0 }, -- 왼쪽
		{ Vector2.new(1, 0), UDim2.new(0.08, 0, 1, 0), 180 }, -- 오른쪽
	}
	for i, spec in specs do
		local f = UIKit.frame(gui, {
			Name = "Edge" .. i,
			AnchorPoint = spec[1],
			Position = UDim2.fromScale(spec[1].X, spec[1].Y),
			Size = spec[2],
			BackgroundColor3 = Color3.fromRGB(255, 225, 120),
			BackgroundTransparency = 1,
		})
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = spec[3]
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = f
		table.insert(edges, f)
	end
	resizeEdges()
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function setGlow(target: number, dt: number)
	resizeEdges() -- 화면 회전·창 크기 변경 대응 (바뀌었을 때만 계산)
	-- 부드럽게 바뀌도록
	currentGlow += (target - currentGlow) * math.min(1, dt * 6)
	local transparency = 1 - currentGlow
	for _, f in edges do
		f.BackgroundTransparency = transparency
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function isOccluded(from: Vector3, to: Vector3, character: Model): boolean
	local exclude = { character, TreasureRenderController.getFolder() }
	local bots = workspace:FindFirstChild("Bots")
	if bots then
		table.insert(exclude, bots)
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(from, to - from, rayParams)
	return hit ~= nil
end

local function update(dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	nearest, nearestDistance = nil, math.huge
	if not root then
		pickupTarget = nil
		setGlow(0, dt)
		return
	end
	local position = root.Position
	local candidates = {}
	for _, info in TreasureRenderController.getVisible() do
		table.insert(candidates, info)
		local p = info.position
		local flat = Vector3.new(p.X - position.X, 0, p.Z - position.Z).Magnitude
		local height = math.abs(p.Y - position.Y)
		if height <= GameConfig.COLLECT_MAX_HEIGHT_DIFF + 6 and flat < nearestDistance then
			nearest, nearestDistance = info, flat
		end
	end
	pickupTarget = Reach.pick(
		candidates,
		position,
		GameConfig.COLLECT_DISTANCE,
		GameConfig.COLLECT_MAX_HEIGHT_DIFF,
		pickupTarget,
		os.clock()
	)

	local glow = 0
	if nearest and nearestDistance <= GameConfig.NEARBY_DISTANCE then
		glow = if nearestDistance <= GameConfig.CLOSE_DISTANCE then 0.55 else 0.25
		if isOccluded(position, nearest.position + Vector3.new(0, 0.3, 0), character :: Model) then
			glow *= GameConfig.OCCLUDED_FEEDBACK_SCALE
		elseif nearestDistance <= GameConfig.CLOSE_DISTANCE then
			local now = os.clock()
			if not lastChime[nearest.id] or now - lastChime[nearest.id] > GameConfig.CHIME_COOLDOWN then
				lastChime[nearest.id] = now
				AudioController.play("Chime")
			end
		end
	end
	setGlow(glow, dt)
end

function TreasureFeedbackController.init()
	buildEdges()
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.05 then
			update(accumulator)
			accumulator = 0
		end
	end)
end

return TreasureFeedbackController
