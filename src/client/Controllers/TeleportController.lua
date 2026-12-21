-- TeleportController: 서버가 옮긴 위치로 내 캐릭터를 확실히 옮긴다.
-- 캐릭터 위치는 내 기기가 정하기 때문에, 놀이기구에서 막 내렸거나 대기실 외곽처럼
-- 목적지가 아직 불러와지지 않은 상황에서는 기기가 옛 위치를 다시 보내 서버의 순간이동을 덮어쓸 수 있다.
-- 서버는 순간이동할 때 플레이어 속성 TeleportTarget(CFrame)과 TeleportSeq(번호)를 남기고,
-- 여기서는 그 번호가 바뀔 때마다 내 캐릭터를 그 자리로 옮긴다 (이미 가까이 있으면 그대로).

local Players = game:GetService("Players")

local TeleportController = {}

local player = Players.LocalPlayer
local CLOSE_ENOUGH = 10
local RETRIES = { 0, 0.3, 0.8 } -- 바로, 그리고 잠시 뒤 두 번 더 확인

local function moveTo(seq: number)
	local target = player:GetAttribute("TeleportTarget")
	if typeof(target) ~= "CFrame" then
		return
	end
	for _, delay in RETRIES do
		if delay > 0 then
			task.wait(delay)
		end
		if player:GetAttribute("TeleportSeq") ~= seq then
			return -- 그사이 새 순간이동이 왔다
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not character or not root then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Sit then
			humanoid.Sit = false
		end
		local away = root.Position - target.Position
		if Vector3.new(away.X, 0, away.Z).Magnitude > CLOSE_ENOUGH then
			character:PivotTo(target)
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

function TeleportController.init()
	if not player.GetAttributeChangedSignal then
		return -- 시뮬레이터의 가짜 플레이어
	end
	player:GetAttributeChangedSignal("TeleportSeq"):Connect(function()
		local seq = player:GetAttribute("TeleportSeq")
		if typeof(seq) == "number" then
			task.spawn(moveTo, seq)
		end
	end)
end

return TeleportController
