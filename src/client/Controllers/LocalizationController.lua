-- LocalizationController: "TextKey" 속성이 달린 TextLabel/TextButton을 플레이어 언어로 바꾼다
-- 서버가 만든 월드 표지판처럼 클라이언트 코드가 직접 만들지 않은 텍스트에 쓴다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local LocalizationController = {}

local ATTRIBUTE = Localization.TEXT_KEY_ATTRIBUTE

local function apply(instance: Instance)
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		local key = instance:GetAttribute(ATTRIBUTE)
		if typeof(key) == "string" then
			instance.Text = Localization.get(key)
		end
	end
end

function LocalizationController.init()
	for _, descendant in workspace:GetDescendants() do
		apply(descendant)
	end
	workspace.DescendantAdded:Connect(apply)
end

return LocalizationController
