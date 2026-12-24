-- SearchController: 바위·덤불·상자 뒤져서 찾기 화면 (기획서 v1.15, 4.10절)
--
--   * 가까이 가면 뒤져 볼 수 있는 소품 위에 돋보기가 뜬다 (소품에 가려도 보임)
--   * 더 가까우면 줍기 버튼 자리에 "찾아보기"가 나온다 (버튼은 PickupController가 그린다)
--   * 누르면 SEARCH.SECONDS 동안 제자리에 멈춰 뒤지고(소품이 흔들림) 결과가 나온다. 상자는 뚜껑이 열린다
--   * 이미 뒤진 곳은 이번 판 동안 내 화면에서 돋보기가 사라진다
-- 쪽지가 들어 있는지는 이 클라이언트도 모른다. 돋보기는 빈 곳과 있는 곳이 똑같다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.Parent.ClientState)
local Reach = require(script.Parent.Parent.Reach)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local AudioController = require(script.Parent.AudioController)

local SearchController = {}

local C = UIKit.COLORS
local SEARCH = GameConfig.SEARCH
local SCAN_INTERVAL = 0.1
local ICON_LIFT = Vector3.new(0, 1.5, 0) -- 소품 맨 위에서 이만큼 위에 돋보기
local EMPTY_LINES = { "Search.Empty1", "Search.Empty2", "Search.Empty3", "Search.Empty4" }
local EMPTY_SECONDS = 1.3
local RESULT_TIMEOUT = 1.5 -- 서버 답이 이만큼 늦으면 포기하고 다시 누를 수 있게
local LID_ANGLE = math.rad(105)
local LID_SECONDS = 0.35

local player = Players.LocalPlayer
local folder: Folder

type Badge = { part: BasePart, gui: BillboardGui }
type Active = { id: string, model: Model, pivot: CFrame, started: number }

local badges: { [string]: Badge } = {}
local searched: { [string]: boolean } = {} -- 이번 판에 내가 뒤져 본 곳
local active: Active? = nil
local heldRoot: BasePart? = nil -- 뒤지는 동안 멈춰 세운 내 몸
local target: Reach.Target? = nil -- 찾아보기 버튼이 가리키는 소품
local targetModel: Model? = nil

---------------------------------------------------------------------------
-- 돋보기 그림
---------------------------------------------------------------------------
local function anchorPart(position: Vector3): Part
	local p = Instance.new("Part")
	p.Name = "SearchAnchor"
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(position)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = folder
	return p
end

local function billboard(parent: BasePart, width: number, height: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(width, height)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = parent
	gui.Parent = parent
	return gui
end

-- 글꼴에 없는 그림 문자를 피하려고 동그라미와 막대로 직접 그린다
local function makeBadge(position: Vector3): Badge
	local part = anchorPart(position + ICON_LIFT)
	local gui = billboard(part, 40, 40)
	gui.Name = "Magnifier"
	local disc = UIKit.frame(gui, {
		Name = "Disc",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = C.paper,
		BackgroundTransparency = 0.1,
	})
	UIKit.corner(disc).CornerRadius = UDim.new(0.5, 0)
	UIKit.stroke(disc, C.gold, 2)
	local handle = UIKit.frame(disc, {
		Name = "Handle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.69, 0.69),
		Size = UDim2.fromScale(0.34, 0.13),
		BackgroundColor3 = C.ink,
		Rotation = 45,
	})
	UIKit.corner(handle, 3)
	local lens = UIKit.frame(disc, {
		Name = "Lens",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.42, 0.42),
		Size = UDim2.fromScale(0.4, 0.4),
		BackgroundColor3 = C.sky,
		BackgroundTransparency = 0.35,
	})
	UIKit.corner(lens).CornerRadius = UDim.new(0.5, 0)
	UIKit.stroke(lens, C.ink, 3)
	return { part = part, gui = gui }
end

local function removeBadge(id: string)
	local badge = badges[id]
	if badge then
		badges[id] = nil
		badge.part:Destroy()
	end
end

-- "아무것도 없네!" 말풍선
local function showEmpty(position: Vector3)
	local part = anchorPart(position + ICON_LIFT)
	local gui = billboard(part, 150, 34)
	gui.Name = "Empty"
	local label = UIKit.label(gui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.1,
		BackgroundColor3 = C.paper,
		Text = Localization.get(EMPTY_LINES[math.random(1, #EMPTY_LINES)]),
		MaxTextSize = 18,
	})
	UIKit.corner(label, 12)
	UIKit.padding(label, 6)
	task.delay(EMPTY_SECONDS, function()
		part:Destroy()
	end)
end

---------------------------------------------------------------------------
-- 소품 움직임 (내 화면에서만)
---------------------------------------------------------------------------
local function openLid(model: Model)
	local hinge = model:GetAttribute("Hinge")
	if typeof(hinge) ~= "CFrame" then
		return -- 바위·덤불처럼 뚜껑이 없는 소품
	end
	local lids = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Lid") then
			table.insert(lids, { part = p, offset = hinge:Inverse() * p.CFrame })
		end
	end
	task.spawn(function()
		local t0 = os.clock()
		while model.Parent do
			local a = math.min(1, (os.clock() - t0) / LID_SECONDS)
			local turned = hinge * CFrame.Angles(LID_ANGLE * (1 - (1 - a) * (1 - a)), 0, 0)
			for _, lid in lids do
				lid.part.CFrame = turned * lid.offset
			end
			if a >= 1 then
				break
			end
			task.wait()
		end
	end)
end

-- 뒤지는 동안 제자리에 멈춘다 (내 화면에서 몸 중심만 고정)
local function hold()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and not root.Anchored then
		root.Anchored = true
		heldRoot = root
	end
end

-- 다시 움직일 수 있게 한다. 다른 장면(특별 쪽지)이 몸을 고정하기 전에도 부른다
function SearchController.release()
	if heldRoot then
		heldRoot.Anchored = false
		heldRoot = nil
	end
end

local function stopActive()
	SearchController.release()
	local current = active
	if not current then
		return
	end
	active = nil
	if current.model.Parent then
		current.model:PivotTo(current.pivot) -- 흔들던 소품을 제자리로
	end
end

---------------------------------------------------------------------------
-- 가까운 소품 찾기
---------------------------------------------------------------------------
local function currentProps(): { Instance }
	local maps = workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(workspace:GetAttribute("CurrentMap") or "")
	local layout = map and map:FindFirstChild("ActiveLayout")
	return if layout then layout:GetChildren() else {}
end

local function scan()
	local previous = target
	target, targetModel = nil, nil
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local shown = {}
	if root and ClientState.round.state == "Playing" and ClientState.isInRound() then
		local here = root.Position
		local candidates = {}
		local models = {}
		for _, model in currentProps() do
			local id = model:GetAttribute("SearchId")
			local at = model:GetAttribute("SearchPos")
			if not id or not at or searched[id] then
				continue
			end
			local flat = Vector3.new(at.X - here.X, 0, at.Z - here.Z).Magnitude
			if flat > SEARCH.ICON_DISTANCE then
				continue
			end
			local roomMin, roomMax = model:GetAttribute("RoomMin"), model:GetAttribute("RoomMax")
			if roomMin and roomMax and not Reach.inRoom(here, roomMin, roomMax) then
				continue -- 벽 바깥이나 다른 층
			end
			shown[id] = true
			badges[id] = badges[id] or makeBadge(at)
			table.insert(candidates, { id = id, position = at })
			models[id] = model
		end
		target = Reach.pick(candidates, here, SEARCH.DISTANCE, GameConfig.COLLECT_MAX_HEIGHT_DIFF, previous, os.clock())
		targetModel = if target then models[target.id] else nil
	end
	for id, badge in badges do
		if not shown[id] then
			removeBadge(id)
		else
			-- 지금 뒤질 수 있는 것은 조금 크게
			local big = (target ~= nil and target.id == id) or (active ~= nil and active.id == id)
			badge.gui.Size = if big then UDim2.fromOffset(52, 52) else UDim2.fromOffset(40, 40)
		end
	end
end

local function animate()
	local current = active
	if not current then
		return
	end
	local t = os.clock() - current.started
	if t > RESULT_TIMEOUT or not current.model.Parent then
		stopActive()
		return
	end
	if t >= SEARCH.SECONDS then
		SearchController.release() -- 서버 답이 늦어도 이 시간보다 오래 붙잡지 않는다
	end
	-- 결과가 나올 때까지 뒤적뒤적: 좌우로 기울며 떨린다
	local tilt = math.sin(t * 26) * math.rad(3)
	current.model:PivotTo(current.pivot * CFrame.Angles(tilt * 0.6, 0, tilt))
end

---------------------------------------------------------------------------
-- PickupController가 쓰는 것
---------------------------------------------------------------------------

-- 지금 "찾아보기" 버튼이 가리키는 소품. 뒤지는 중이면 없다
function SearchController.getTarget(): Reach.Target?
	return if active then nil else target
end

function SearchController.search()
	local model = targetModel
	if not target or not target.reachable or not model or active then
		return
	end
	local id = target.id
	active = { id = id, model = model, pivot = model:GetPivot(), started = os.clock() }
	hold()
	AudioController.play("SearchRustle")
	Remotes.get("RequestSearch"):FireServer(id)
end

local function onResult(payload)
	local current = active
	if not current or current.id ~= payload.spotId then
		return
	end
	stopActive()
	if payload.result == "cancelled" then
		return -- 너무 멀었다. 돋보기는 그대로 두고 다시 할 수 있다
	end
	searched[current.id] = true
	removeBadge(current.id)
	openLid(current.model)
	if payload.result == "empty" then
		AudioController.play("SearchEmpty")
		local at = current.model:GetAttribute("SearchPos")
		if typeof(at) == "Vector3" then
			showEmpty(at)
		end
	end
	scan()
end

function SearchController.init()
	folder = Instance.new("Folder")
	folder.Name = "LocalSearch"
	folder.Parent = workspace

	Remotes.get("SearchResult").OnClientEvent:Connect(onResult)
	ClientState.onRound(function(payload)
		if payload.state ~= "Playing" then
			stopActive()
			searched = {}
			scan()
		end
	end)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= SCAN_INTERVAL then
			accumulator = 0
			scan()
		end
		animate()
	end)
end

return SearchController
