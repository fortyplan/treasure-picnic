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

function TreasureFeedbackController.getNearest()
	return nearest, nearestDistance
end

local function buildEdges()
	local gui = UIKit.screen("ProximityGlow", 1)
	gui.IgnoreGuiInset = true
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
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function setGlow(target: number, dt: number)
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
		setGlow(0, dt)
		return
	end
	local position = root.Position
	for _, info in TreasureRenderController.getVisible() do
		local p = info.position
		local flat = Vector3.new(p.X - position.X, 0, p.Z - position.Z).Magnitude
		if math.abs(p.Y - position.Y) <= GameConfig.COLLECT_MAX_HEIGHT_DIFF + 6 and flat < nearestDistance then
			nearest, nearestDistance = info, flat
		end
	end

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
