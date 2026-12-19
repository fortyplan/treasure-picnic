-- LobbyController: 대기실 놀이 요소 (기획서 3.5절)
--   * 트램펄린: 태그 "Trampoline"이 붙은 파트를 밟으면 위로 튕겨 준다
-- 캐릭터 물리는 각자의 클라이언트가 계산하므로 튕기기도 클라이언트에서 처리한다.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local LobbyController = {}

local player = Players.LocalPlayer
local BOUNCE_COOLDOWN = 0.4
local lastBounce = 0

local function onTouched(pad: BasePart, hit: BasePart)
	local character = player.Character
	if not character or not hit:IsDescendantOf(character) then
		return
	end
	local now = os.clock()
	if now - lastBounce < BOUNCE_COOLDOWN then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	lastBounce = now
	local power = pad:GetAttribute("BouncePower") or 90
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, power, velocity.Z)
end

local function setupPad(pad: Instance)
	if pad:IsA("BasePart") then
		pad.Touched:Connect(function(hit)
			onTouched(pad, hit)
		end)
	end
end

function LobbyController.init()
	for _, pad in CollectionService:GetTagged("Trampoline") do
		setupPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("Trampoline"):Connect(setupPad)
end

return LobbyController
