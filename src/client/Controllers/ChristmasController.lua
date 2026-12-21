-- ChristmasController: 크리스마스 에디션 눈 내림 (기획서 v1.12, 4.9절)
--
-- 크리스마스 에디션이 켜져 있으면 (EventTheme.christmas) 내 화면에만 눈이 내린다.
-- 카메라 위 넓은 판 하나에서 눈송이 입자를 뿌리고, 판은 0.2초마다 카메라를 따라간다.
-- 휴대폰(작은 화면·터치)은 눈송이 수를 절반으로 줄인다. 쪽지 반짝임을 가리지 않게 작고 옅게.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventTheme = require(Shared.EventTheme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local ChristmasController = {}

ChristmasController.HEIGHT = 35 -- 카메라 위 이만큼에서 눈이 시작한다
ChristmasController.AREA = 140 -- 눈이 내리는 판 크기 (가로·세로)
ChristmasController.RATE_PC = 70
ChristmasController.RATE_PHONE = 35
ChristmasController.FOLLOW_INTERVAL = 0.2

local cloud: Part? = nil
local emitter: ParticleEmitter? = nil

local function makeCloud(): Part
	local part = Instance.new("Part")
	part.Name = "ChristmasSnowfall"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(ChristmasController.AREA, 1, ChristmasController.AREA)

	local e = Instance.new("ParticleEmitter")
	e.Name = "Snow"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds" -- 부드러운 동그라미 → 작게 줄이면 눈송이
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	e.LightEmission = 0.2
	e.LightInfluence = 0.6
	e.Size = NumberSequence.new(0.28)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.15),
		NumberSequenceKeypoint.new(0.85, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(6, 8)
	e.Speed = NumberRange.new(5, 7)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(10, 10)
	e.Acceleration = Vector3.new(0.6, 0, 0.3) -- 살랑 바람
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Rate = if UIKit.isCompact() then ChristmasController.RATE_PHONE else ChristmasController.RATE_PC
	e.Parent = part
	emitter = e
	return part
end

-- 카메라 위로 판을 옮긴다
function ChristmasController.follow()
	local camera = workspace.CurrentCamera
	if not (cloud and camera) then
		return
	end
	local p = camera.CFrame.Position
	cloud.CFrame = CFrame.new(p.X, p.Y + ChristmasController.HEIGHT, p.Z)
end

function ChristmasController.isSnowing(): boolean
	return cloud ~= nil and cloud.Parent ~= nil and emitter ~= nil and emitter.Enabled
end

function ChristmasController.init()
	if not EventTheme.christmas() then
		return
	end
	local ok, err = pcall(function()
		cloud = makeCloud();
		(cloud :: Part).Parent = workspace.CurrentCamera or workspace -- 카메라 밑 파트는 내 화면에만 있다
		ChristmasController.follow()
	end)
	if not ok then
		warn("[ChristmasController] 눈 효과를 만들지 못했습니다: " .. tostring(err))
		return
	end
	task.spawn(function()
		while cloud do
			ChristmasController.follow()
			task.wait(ChristmasController.FOLLOW_INTERVAL)
		end
	end)
end

return ChristmasController
