-- 쪽지 선물 (기획서 4.8절): 선물 목록, 고르기, 입히기·벗기기

T.describe("쪽지 선물 목록", function()
	local RewardConfig = T.load("src/shared/RewardConfig")
	local Strings = T.load("src/shared/Strings")

	T.it("특별 쪽지는 모자·망토, 황금 쪽지는 손에 드는 것, 나머지는 선물 없음", function()
		for _, item in RewardConfig.poolFor("Special") do
			T.ok(item.slot == "Head" or item.slot == "Back", item.id)
		end
		for _, item in RewardConfig.poolFor("Golden") do
			T.eq(item.slot, "Hand", item.id)
		end
		for _, name in { "Normal", "Event", "Dud" } do
			T.eq(RewardConfig.poolFor(name), nil, name)
			T.eq(RewardConfig.pick(name, math.random), nil, name .. " pick")
		end
	end)
	T.it("사용자가 말한 선물이 들어 있다", function()
		for _, id in { "Balloon", "Lollipop", "CottonCandy" } do
			T.ok(RewardConfig.get(id) ~= nil, id)
		end
		local hats, capes = 0, 0
		for _, item in RewardConfig.LOOKS do
			if item.slot == "Head" then
				hats += 1
			else
				capes += 1
			end
		end
		T.ok(hats >= 3 and capes >= 1, "모자와 옷")
	end)
	T.it("모든 선물에 한국어·영어 이름", function()
		for _, list in { RewardConfig.LOOKS, RewardConfig.HELD } do
			for _, item in list do
				local entry = Strings["Reward." .. item.id]
				T.ok(entry and entry.ko and entry.en, item.id)
			end
		end
	end)
	T.it("avoid로 준 선물은 되도록 다시 고르지 않는다", function()
		for i = 1, 50 do
			local item = RewardConfig.pick("Golden", math.random, "Balloon")
			T.ok(item and item.id ~= "Balloon", "시도 " .. i)
		end
		-- random()이 1에 가까워도 목록 밖으로 나가지 않는다
		T.ok(RewardConfig.pick("Special", function()
			return 0.99999
		end) ~= nil, "끝 값")
	end)
	T.it("칸 묶음: 손은 held, 머리·등은 look", function()
		T.eq(RewardConfig.groupOf("Hand"), "held", "손")
		T.eq(RewardConfig.groupOf("Head"), "look", "머리")
		T.eq(RewardConfig.groupOf("Back"), "look", "등")
	end)
end)

T.describe("쪽지 선물 입히기", function()
	local PicnicGear = T.load("src/shared/PicnicGear")
	local RewardGear = T.load("src/shared/RewardGear")
	local RewardConfig = T.load("src/shared/RewardConfig")

	local function part(model, name, size, cframe)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cframe
		p.Parent = model
		return p
	end
	-- 사람 캐릭터처럼: 머리, 몸통, 오른손, HumanoidRootPart + 노란 모자·가방
	local function character()
		local model = Instance.new("Model")
		part(model, "HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0))
		part(model, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 5, 0))
		part(model, "UpperTorso", Vector3.new(2, 1.6, 1), CFrame.new(0, 3.6, 0))
		part(model, "RightHand", Vector3.new(0.6, 0.4, 0.6), CFrame.new(1.4, 2, 0))
		PicnicGear.addHat(model)
		PicnicGear.addBackpack(model, Color3.new(1, 1, 0))
		return model
	end

	T.it("모든 선물을 만들 수 있다", function()
		for _, list in { RewardConfig.LOOKS, RewardConfig.HELD } do
			for _, item in list do
				T.ok(RewardGear.knows(item.id), item.id)
			end
		end
	end)
	T.it("모자 선물은 노란 모자 대신, 가방은 그대로", function()
		for _, id in { "Crown", "TopHat", "PirateHat", "FlowerCrown" } do
			local model = character()
			local look = RewardGear.addLook(model, id)
			T.ok(look ~= nil, id)
			T.eq(model:FindFirstChild("KinderHat"), nil, id .. ": 노란 모자 벗음")
			T.ok(model:FindFirstChild("Backpack") ~= nil, id .. ": 가방 그대로")
			local head = model.Head
			for _, p in look:GetChildren() do
				local weld = p:FindFirstChildOfClass("Weld")
				T.ok(weld and weld.Part0 == head, id .. " " .. p.Name .. " 머리에 붙음")
				T.ok(p.CanCollide == false and p.CanQuery == false and p.Massless == true, p.Name .. " 꾸미기만")
				T.ok(p.CFrame.Position.Y > 5, id .. " " .. p.Name .. " 머리 중심보다 위")
			end
		end
	end)
	T.it("망토 선물은 가방 대신, 노란 모자는 그대로", function()
		for _, id in { "HeroCape", "RoyalCape" } do
			local model = character()
			local look = RewardGear.addLook(model, id)
			T.ok(look ~= nil, id)
			T.eq(model:FindFirstChild("Backpack"), nil, id .. ": 가방 벗음")
			T.ok(model:FindFirstChild("KinderHat") ~= nil, id .. ": 모자 그대로")
			T.ok(look:FindFirstChild("CapeBottom").CFrame.Position.Z > 0.5, "망토는 등 뒤(+Z)")
		end
	end)
	T.it(
		"왕사탕·솜사탕은 오른손 앞에 똑바로 서고(몸통에 붙여 팔 흔들림과 무관), 어깨보다 낮다",
		function()
			for _, id in { "Lollipop", "CottonCandy" } do
				local model = character()
				local held = RewardGear.addHeld(model, id)
				T.ok(held ~= nil, id)
				local hand = model.RightHand
				local highest, front = -math.huge, math.huge
				for _, p in held:GetChildren() do
					local weld = p:FindFirstChildOfClass("Weld")
					T.ok(weld and weld.Part0 == model.HumanoidRootPart, id .. " " .. p.Name .. " 몸통에 붙음")
					highest = math.max(highest, p.CFrame.Position.Y)
					front = math.min(front, p.CFrame.Position.Z)
				end
				T.ok(front < hand.CFrame.Position.Z - 0.3, id .. " 손 앞쪽(-Z) " .. front)
				local stick = held:FindFirstChild("Stick")
				T.ok(stick.CFrame.RightVector.Y > 0.95, id .. " 막대가 거의 똑바로")
				T.ok(highest > hand.CFrame.Position.Y + 0.3, id .. " 손보다 위")
				local shoulder = model.UpperTorso.CFrame.Position.Y + model.UpperTorso.Size.Y / 2
				T.ok(highest < shoulder, id .. " 어깨보다 아래 " .. highest)
			end
		end
	)
	T.it("쪽지 그림용 선물 모양: 몸 없이 선물만, 손 선물은 똑바로", function()
		for _, list in { RewardConfig.LOOKS, RewardConfig.HELD } do
			for _, item in list do
				local model, back = RewardGear.preview(item.id)
				T.ok(model ~= nil, item.id)
				T.eq(back, item.slot == "Back", item.id .. " 뒤에서 보기")
				T.eq(model:FindFirstChild("Head"), nil, item.id .. " 몸 없음")
				for _, d in model:GetDescendants() do
					T.ok(not d:IsA("JointInstance") and not d:IsA("Constraint"), item.id .. " 연결 없음")
					if d:IsA("BasePart") then
						T.ok(d.Anchored, item.id .. " 고정")
					end
				end
				local _, extent = RewardGear.bounds(model)
				T.ok(extent > 0.5 and extent < 12, item.id .. " 크기 " .. extent)
			end
		end
		local lolly = RewardGear.preview("Lollipop")
		local stick = lolly:FindFirstChild("Stick")
		T.ok(math.abs(stick.CFrame.RightVector.Y) > 0.99, "막대가 똑바로 섬")
	end)
	T.it("풍선은 손에 쥔 매듭 + 머리 위쪽에 뜬 풍선", function()
		local model = character()
		local held = RewardGear.addHeld(model, "Balloon", Color3.new(1, 0, 0))
		T.ok(held ~= nil, "풍선")
		local grip = held:FindFirstChild("Grip")
		T.ok(grip and grip:FindFirstChildOfClass("Weld").Part0 == model.RightHand, "매듭은 손에")
		local balloon = held:FindFirstChild("Balloon")
		T.ok(balloon and balloon:FindFirstChildOfClass("Weld") == nil, "풍선은 손에 붙이지 않음 (떠다님)")
		T.ok(balloon.CFrame.Position.Y > model.Head.CFrame.Position.Y, "풍선이 머리보다 위")
		T.eq(balloon.Color, Color3.new(1, 0, 0), "색")
		T.ok(balloon.CanCollide == false and balloon.CanQuery == false, "부딪히지 않음")
	end)
	T.it("apply는 머리·손을 함께 입히고 clear는 모두 벗긴다", function()
		local model = character()
		RewardGear.apply(model, { look = "Crown", held = "Balloon" })
		T.ok(model:FindFirstChild(RewardGear.LOOK_NAME) ~= nil, "머리")
		T.ok(model:FindFirstChild(RewardGear.HELD_NAME) ~= nil, "손")
		-- 다시 입혀도 하나씩만
		RewardGear.apply(model, { look = "TopHat" })
		local looks = 0
		for _, child in model:GetChildren() do
			if child.Name == RewardGear.LOOK_NAME then
				looks += 1
			end
		end
		T.eq(looks, 1, "모자 하나")
		T.eq(model:FindFirstChild(RewardGear.HELD_NAME), nil, "손 선물 없음")
		RewardGear.clear(model)
		T.eq(model:FindFirstChild(RewardGear.LOOK_NAME), nil, "벗김")
		T.eq(model.HumanoidRootPart:FindFirstChild("BalloonTarget"), nil, "풍선 목표점도 지움")
	end)
	T.it("모르는 선물이나 손이 없는 모델은 아무것도 안 함", function()
		local model = character()
		T.eq(RewardGear.addLook(model, "Nope"), nil, "모르는 모자")
		T.ok(model:FindFirstChild("KinderHat") ~= nil, "노란 모자 그대로")
		model.RightHand:Destroy()
		T.eq(RewardGear.addHeld(model, "Lollipop"), nil, "손 없음")
	end)
end)
