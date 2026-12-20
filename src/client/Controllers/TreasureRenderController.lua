-- TreasureRenderController: 서버가 알려준 보물만 이 화면에 그린다 (기획서 4.2, 4.5절)
-- 보물 파트는 이 클라이언트에만 있다 (서버·다른 사람에게 복제되지 않음).
-- 밤에도 보이도록 모든 쪽지에 은은한 빛(PointLight)을 넣는다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local function makePart(info)
	local config = TreasureConfig.Types[info.type]
	local part = Instance.new("Part")
	part.Name = info.id
	part.Size = config.size
	part.Color = config.color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(info.position) * CFrame.Angles(0, math.random() * math.pi * 2, math.rad(8))

	local light = Instance.new("PointLight")
	light.Color = config.glowColor
	light.Range = if info.type == "Normal" then 5 else 8
	light.Brightness = if info.type == "Normal" then 0.8 else 1.4
	light.Shadows = false
	light.Parent = part

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = SPARKLE_TEXTURE
	sparkle.Color = ColorSequence.new(config.glowColor)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.6, 1.1)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rate = if info.type == "Normal" then 1.5 elseif info.type == "Event" then 8 else 4
	sparkle.Parent = part

	if info.type == "Special" or info.type == "Event" then
		local outline = Instance.new("SelectionBox")
		outline.Adornee = part
		outline.Color3 = config.glowColor
		outline.LineThickness = 0.03
		outline.SurfaceTransparency = 1
		outline.Transparency = 0.3
		outline.Parent = part
	end
	part.Parent = folder
	return part
end

local function add(list)
	for _, info in list do
		if not visible[info.id] and TreasureConfig.Types[info.type] then
			info.part = makePart(info)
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

-- 내가 주운 보물: 짧은 반짝임 연출 후 제거 (6.5절)
local function playCollectEffect(info, treasureType: string)
	local part = info.part
	if not part then
		return
	end
	info.part = nil
	part.Parent = folder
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
	burst.Parent = part
	burst:Emit(if treasureType == "Special" then 60 elseif treasureType == "Normal" or isDud then 15 else 30)
	TweenService:Create(part, TweenInfo.new(0.35), { Transparency = 1, Size = part.Size * 1.6 }):Play()
	task.delay(1, function()
		part:Destroy()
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

	-- 살짝 떠서 흔들리는 움직임
	local t0 = os.clock()
	RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		for _, info in visible do
			local part = info.part
			if part then
				local bob = math.sin(t * 2 + info.position.X) * 0.12
				part.CFrame = CFrame.new(info.position + Vector3.new(0, bob, 0))
					* CFrame.Angles(0, t * 0.6 + info.position.Z, math.rad(8))
			end
		end
	end)
end

return TreasureRenderController
