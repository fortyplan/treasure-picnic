-- CoreGuiController: Roblox 기본 UI 설정
--   * 리셋 버튼 끄기 (기획서 3.6절)
--   * 휴대폰은 가로 화면으로 고정 (기울이는 방향에 따라 좌우만 뒤집힘)

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local CoreGuiController = {}

local function disableResetButton()
	-- 기본 UI가 준비되기 전에는 SetCore가 실패할 수 있어서 몇 번 다시 시도한다
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCore("ResetButtonCallback", false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
	warn("[CoreGuiController] 리셋 버튼을 끄지 못했습니다")
end

local function forceLandscape()
	-- default.project.json에서 StarterGui.ScreenOrientation도 가로로 두지만,
	-- 이미 접속한 PlayerGui에도 한 번 더 넣어 둔다 (PC에는 영향 없음)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	pcall(function()
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
end

function CoreGuiController.init()
	forceLandscape()
	task.spawn(disableResetButton)
end

return CoreGuiController
