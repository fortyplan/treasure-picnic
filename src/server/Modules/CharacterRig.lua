-- CharacterRig: 봇과 꾸밈 NPC가 함께 쓰는 사람 모델 만들기
-- Roblox 기본 아바타(R15)를 색만 바꿔 만든다. 실패하면(테스트 환경 등) 단순 블록 모델을 쓴다.

local Players = game:GetService("Players")

local CharacterRig = {}

CharacterRig.SHIRT_COLORS = {
	Color3.fromRGB(240, 120, 120),
	Color3.fromRGB(120, 180, 240),
	Color3.fromRGB(250, 200, 90),
	Color3.fromRGB(140, 210, 140),
	Color3.fromRGB(200, 150, 230),
	Color3.fromRGB(250, 160, 200),
}
CharacterRig.SKIN_COLORS = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 96),
	Color3.fromRGB(141, 85, 54),
}
CharacterRig.DEFAULT_PANTS = Color3.fromRGB(70, 80, 110)

-- 간단한 대체 모델 (아바타 생성이 실패했을 때)
function CharacterRig.buildFallback(): Model
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = model
	local body = Instance.new("Part")
	body.Name = "Torso"
	body.Size = Vector3.new(2, 2, 1)
	body.Massless = true
	body.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.Massless = true
	head.Parent = model
	head.CFrame = root.CFrame * CFrame.new(0, 1.6, 0)
	for _, p in { body, head } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.HipHeight = 2
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

-- colors: { skin, shirt, pants } (없으면 무작위 피부·셔츠, 기본 바지)
function CharacterRig.build(colors: { skin: Color3?, shirt: Color3?, pants: Color3? }?, label: string?): Model
	local c = colors or {}
	local skin = c.skin or CharacterRig.SKIN_COLORS[math.random(1, #CharacterRig.SKIN_COLORS)]
	local shirt = c.shirt or CharacterRig.SHIRT_COLORS[math.random(1, #CharacterRig.SHIRT_COLORS)]
	local pants = c.pants or CharacterRig.DEFAULT_PANTS
	local ok, model = pcall(function()
		local description = Instance.new("HumanoidDescription")
		description.HeadColor = skin
		description.LeftArmColor = skin
		description.RightArmColor = skin
		description.TorsoColor = shirt
		description.LeftLegColor = pants
		description.RightLegColor = pants
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn(
			("[%s] 아바타 생성 실패, 단순 모델 사용: %s"):format(label or "CharacterRig", tostring(model))
		)
		model = CharacterRig.buildFallback()
	end
	return model
end

return CharacterRig
