-- CoreGuiController: Roblox 기본 UI 설정
--   * 리셋 버튼 끄기 (기획서 3.6절)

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

function CoreGuiController.init()
	task.spawn(disableResetButton)
end

return CoreGuiController
