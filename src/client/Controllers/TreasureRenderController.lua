-- TreasureRenderController: 서버가 알려준 보물만 이 화면에 그린다 (기획서 4.2, 4.5절)
-- 보물 파트는 이 클라이언트에만 있다 (서버·다른 사람에게 복제되지 않음).
-- 밤에도 보이도록 모든 쪽지에 은은한 빛(PointLight)을 넣는다.
-- 쪽지는 서버가 정한 자리·모양(pose)대로 가만히 놓여 있다 (바위 밑, 틈, 가지 위, 의자 위 등).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local TreasureConfig = require(Shared.TreasureConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local AudioController = require(script.Parent.AudioController)

local TreasureRenderController = {}

local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local DUD_PUFF_COLOR = Color3.fromRGB(170, 170, 170) -- 꽝 쪽지를 주웠을 때 회색 연기

local folder: Folder
-- id → { id, type, position, part }
local visible = {}

function TreasureRenderController.getVisible()
	return visible
end

function TreasureRenderController.getFolder(): Folder
	return folder
end

-- 내가 주운 쪽지를 다른 연출이 넘겨받을 때 (특별 쪽지 장면, 6.6절).
-- fn(info, model)이 true를 돌려주면 쪽지 모양은 그쪽이 맡고, 여기서는 사라지는 연출을 하지 않는다.
local collectHook: ((any, Model?) -> boolean)? = nil
function TreasureRenderController.setCollectHook(fn: (any, Model?) -> boolean)
	collectHook = fn
end

-- 진짜 보물찾기 쪽지처럼 접은 모양 (네모 봉투 접기 + 띠를 끼워 넣은 모양)
--   Body: 네모 몸통, Crease1/2: 대각선 접은 자국, Strip: 비스듬히 끼운 띠
-- 크기는 config.size(가로·세로)를 기준으로 한다.
local function shade(color: Color3, k: number): Color3
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

local function notePart(model: Model, name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

-- 숨긴 모양별 기울기 (로컬, 방향 회전 뒤에 곱한다)
local POSE_TILT = {
	Ground = CFrame.Angles(math.rad(3), 0, math.rad(-2)),
	Seat = CFrame.Angles(0, 0, math.rad(2)),
	Tuck = CFrame.Angles(0, 0, math.rad(8)), -- 바위 쪽(-X)이 살짝 들려서 밑으로 밀어 넣은 느낌
	Wedge = CFrame.Angles(math.rad(76), 0, math.rad(6)), -- 틈에 세워서 끼움
	Branch = CFrame.Angles(math.rad(4), 0, math.rad(25)), -- 가지 기울기를 따라 비스듬히
}

function TreasureRenderController.noteCFrame(info): CFrame
	local yaw = if typeof(info.yaw) == "number"
		then info.yaw
		else (info.position.X * 7.3 + info.position.Z * 3.1) % (math.pi * 2)
	local tilt = POSE_TILT[info.pose] or POSE_TILT.Ground
	return CFrame.new(info.position) * CFrame.Angles(0, yaw, 0) * tilt
end

local function makeNote(info): Model
	local config = TreasureConfig.Types[info.type]
	local model = Instance.new("Model")
	model.Name = info.id
	local side = math.max(config.size.X, config.size.Z)
	local thick = 0.1
	local body = notePart(model, "Body", Vector3.new(side * 0.8, thick, side * 0.8), config.color)
	local crease = shade(config.color, 0.8)
	local diagonal = side * 0.8 * math.sqrt(2) * 0.98
	local origin = CFrame.new()
	body.CFrame = origin
	for i, angle in { 45, -45 } do
		local line = notePart(model, "Crease" .. i, Vector3.new(diagonal, 0.01, 0.04), crease)
		line.CFrame = origin * CFrame.new(0, thick / 2 + 0.006, 0) * CFrame.Angles(0, math.rad(angle), 0)
	end
	local strip =
		notePart(model, "Strip", Vector3.new(side * 0.32, thick * 1.4, side * 1.25), shade(config.color, 0.93))
	strip.CFrame = origin * CFrame.new(side * 0.2, thick * 0.3, -side * 0.12) * CFrame.Angles(0, math.rad(-38), 0)
	local edge = notePart(model, "StripEdge", Vector3.new(0.03, thick * 1.45, side * 1.25), shade(config.color, 0.75))
	edge.CFrame = strip.CFrame * CFrame.new(-side * 0.16, 0, 0)
	model.PrimaryPart = body

	local light = Instance.new("PointLight")
	light.Color = config.glowColor
	light.Range = if info.type == "Normal" then 5 else 8
	light.Brightness = if info.type == "Normal" then 0.8 else 1.4
	light.Shadows = false
	light.Parent = body

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = SPARKLE_TEXTURE
	sparkle.Color = ColorSequence.new(config.glowColor)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.6, 1.1)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rate = if info.type == "Normal" then 1.5 elseif info.type == "Event" then 8 else 4
	sparkle.Parent = body

	if info.type == "Special" or info.type == "Event" then
		local outline = Instance.new("SelectionBox")
		outline.Adornee = body
		outline.Color3 = config.glowColor
		outline.LineThickness = 0.03
		outline.SurfaceTransparency = 1
		outline.Transparency = 0.3
		outline.Parent = body
	end
	model:PivotTo(TreasureRenderController.noteCFrame(info))
	model.Parent = folder
	return model
end

local function add(list)
	for _, info in list do
		if not visible[info.id] and TreasureConfig.Types[info.type] then
			info.part = makeNote(info)
			visible[info.id] = info
		end
	end
end

local function remove(id: string)
	local info = visible[id]
	if info then
		visible[id] = nil
		if info.part then
			info.part:Destroy()
		end
	end
end

function TreasureRenderController.clear()
	for id in visible do
		remove(id)
	end
end

-- 내가 주운 보물: 쪽지가 살짝 떠올랐다가 반짝이며 사라진다 (6.5절). 펼쳐 읽는 연출은 NoteRevealController
local function playCollectEffect(info, treasureType: string)
	local model = info.part
	if not model then
		return
	end
	info.part = nil
	local body = model.PrimaryPart
	if body then
		local burst = Instance.new("ParticleEmitter")
		burst.Texture = SPARKLE_TEXTURE
		-- 꽝 쪽지는 회색 연기처럼 "퍽" 하고 사라진다
		local isDud = treasureType == "Dud"
		burst.Color = ColorSequence.new(if isDud then DUD_PUFF_COLOR else TreasureConfig.Types[treasureType].glowColor)
		burst.LightEmission = 1
		burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		burst.Lifetime = NumberRange.new(0.4, 0.8)
		burst.Speed = NumberRange.new(6, 12)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Rate = 0
		burst.Parent = body
		burst:Emit(if treasureType == "Special" then 60 elseif treasureType == "Normal" or isDud then 15 else 30)
	end
	-- 손으로 집어 든 것처럼 위로 떠오르며 똑바로 선다
	local from = model:GetPivot()
	local to = CFrame.new(from.Position + Vector3.new(0, 1.8, 0)) * CFrame.Angles(math.rad(70), 0, 0)
	task.spawn(function()
		local t0 = os.clock()
		while model.Parent do
			local a = math.min(1, (os.clock() - t0) / 0.35)
			model:PivotTo(from:Lerp(to, 1 - (1 - a) * (1 - a)))
			if a >= 1 then
				break
			end
			task.wait()
		end
	end)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			TweenService
				:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.3), {
					Transparency = 1,
				})
				:Play()
		end
	end
	task.delay(1, function()
		model:Destroy()
	end)
end

function TreasureRenderController.init()
	folder = Instance.new("Folder")
	folder.Name = "LocalTreasures"
	folder.Parent = workspace

	Remotes.get("TreasureVisible").OnClientEvent:Connect(add)
	Remotes.get("TreasureHidden").OnClientEvent:Connect(function(ids)
		for _, id in ids do
			remove(id)
		end
	end)
	Remotes.get("TreasureCollected").OnClientEvent:Connect(function(info)
		local local_ = visible[info.treasureId]
		if info.collectorId == ClientState.myId then
			AudioController.play("Collect" .. info.treasureType)
			if collectHook then
				local model = local_ and local_.part
				local ok, taken = pcall(collectHook, info, model)
				if not ok then
					warn("[TreasureRender] 특별 쪽지 장면 오류: " .. tostring(taken))
				end
				if ok and taken then
					visible[info.treasureId] = nil
					if local_ then
						local_.part = nil
					end
					return
				end
			end
			if local_ then
				visible[info.treasureId] = nil
				playCollectEffect(local_, info.treasureType)
				return
			end
		end
		remove(info.treasureId)
	end)
	ClientState.onRound(function(payload)
		if payload.state ~= "Playing" then
			TreasureRenderController.clear()
		end
	end)
end

return TreasureRenderController
