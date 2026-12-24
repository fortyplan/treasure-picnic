-- 쪽지 선물 (기획서 4.8절): 선물 목록, 고르기, 입히기·벗기기

T.describe("쪽지 선물 목록", function()
	local RewardConfig = T.load("src/shared/RewardConfig")
	local Strings = T.load("src/shared/Strings")

	T.it("특별 쪽지는 모자·망토, 황금 쪽지는 손에 드는 것, 나머지는 선물 없음", function()
		for _, item in RewardConfig.poolFor("Special") do
			T.ok(item.slot == "Head" or item.slot == "Back" or item.slot == "Body", item.id)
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
		for _, id in { "Balloon", "Lollipop", "CottonCandy", "Pinwheel" } do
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
		for _, list in { RewardConfig.LOOKS, RewardConfig.HELD, RewardConfig.CHRISTMAS_LOOKS } do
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
	T.it(
		"크리스마스 에디션 동안만 산타 모자·루돌프가 특별 쪽지 선물에 들어간다",
		function()
			local EventTheme = T.load("src/shared/EventTheme")
			local GameConfig = T.load("src/shared/GameConfig")
			local realNow = EventTheme.now
			local function has(id)
				for _, item in RewardConfig.poolFor("Special") do
					if item.id == id then
						return true
					end
				end
				return false
			end
			EventTheme.now = function()
				return GameConfig.CHRISTMAS_UNTIL - 3600
			end
			local on = EventTheme.christmas()
			local santa, rudolph, christmasPicks = has("SantaHat") and has("SantaSuit"), has("Rudolph"), 0
			for i = 1, 400 do
				local item = RewardConfig.pick("Special", math.random)
				if item and (item.id == "SantaHat" or item.id == "Rudolph" or item.id == "SantaSuit") then
					christmasPicks += 1
				end
			end
			for _, item in RewardConfig.poolFor("Golden") do
				T.ok(
					item.id ~= "SantaHat" and item.id ~= "Rudolph" and item.id ~= "SantaSuit",
					"황금 쪽지에는 없음"
				)
			end
			EventTheme.now = function()
				return GameConfig.CHRISTMAS_UNTIL + 1
			end
			local afterSanta, afterRudolph = has("SantaHat") or has("SantaSuit"), has("Rudolph")
			local afterPick = false
			for i = 1, 200 do
				local item = RewardConfig.pick("Special", math.random)
				if item and (item.id == "SantaHat" or item.id == "Rudolph" or item.id == "SantaSuit") then
					afterPick = true
				end
			end
			EventTheme.now = realNow
			if on then
				T.ok(santa and rudolph, "기간 중에는 들어 있음")
				T.ok(
					christmasPicks > 140 and christmasPicks < 260,
					"기간 중 절반쯤 (" .. christmasPicks .. "/400)"
				)
			end
			T.ok(not afterSanta and not afterRudolph and not afterPick, "끝나는 날이 지나면 빠짐")
		end
	)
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
		PicnicGear.addBag(model, Color3.new(1, 1, 0))
		return model
	end

	T.it("모든 선물을 만들 수 있다", function()
		for _, list in { RewardConfig.LOOKS, RewardConfig.HELD, RewardConfig.CHRISTMAS_LOOKS } do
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
			T.ok(model:FindFirstChild("PicnicBag") ~= nil, id .. ": 가방 그대로")
			local head = model.Head
			for _, p in look:GetChildren() do
				local weld = p:FindFirstChildOfClass("Weld")
				T.ok(weld and weld.Part0 == head, id .. " " .. p.Name .. " 머리에 붙음")
				T.ok(p.CanCollide == false and p.CanQuery == false and p.Massless == true, p.Name .. " 꾸미기만")
				T.ok(p.CFrame.Position.Y > 5, id .. " " .. p.Name .. " 머리 중심보다 위")
			end
		end
	end)
	T.it("산타 모자는 끝이 뒤로 늘어지고, 루돌프는 뿔이 위에 코가 얼굴 앞에", function()
		local model = character()
		local santa = RewardGear.addLook(model, "SantaHat")
		T.ok(santa ~= nil, "산타 모자")
		T.eq(model:FindFirstChild("KinderHat"), nil, "노란 모자 벗음")
		T.ok(santa.Pompom.CFrame.Position.Z > 0.3, "방울이 뒤쪽(+Z)")
		T.ok(santa.Pompom.CFrame.Position.Y > 5.6, "방울이 머리 위")

		model = character()
		local rudolph = RewardGear.addLook(model, "Rudolph")
		T.ok(rudolph ~= nil, "루돌프")
		T.eq(model:FindFirstChild("KinderHat"), nil, "노란 모자 벗음")
		local nose = rudolph:FindFirstChild("Nose")
		T.ok(nose and nose.CFrame.Position.Z < -0.6, "코가 얼굴 앞(-Z)")
		T.ok(math.abs(nose.CFrame.Position.Y - 5) < 0.3, "코가 얼굴 가운데 높이")
		local left, right = 0, 0
		for _, p in rudolph:GetChildren() do
			if p:IsA("BasePart") then
				local weld = p:FindFirstChildOfClass("Weld")
				T.ok(weld and weld.Part0 == model.Head, p.Name .. " 머리에 붙음")
				if p.Name == "AntlerTip" then
					T.ok(p.CFrame.Position.Y > 5.8, "뿔 끝이 머리 위")
					if p.CFrame.Position.X < 0 then
						left += 1
					else
						right += 1
					end
				end
			end
		end
		T.ok(left == 3 and right == 3, "뿔 양쪽에 하나씩")
	end)
	T.it("산타 옷은 모자·가방 대신, 부위마다 옷 조각이 붙고 벗으면 다 사라진다", function()
		local model = character()
		for _, name in
			{
				"LeftUpperArm",
				"LeftLowerArm",
				"RightUpperArm",
				"RightLowerArm",
				"LowerTorso",
				"LeftUpperLeg",
				"LeftFoot",
			}
		do
			part(model, name, Vector3.new(0.9, 1, 0.9), CFrame.new(0, 2, 0))
		end
		local details = Instance.new("Model")
		details.Name = "UniformDetails"
		details.Parent = model
		local bear = part(details, "BearFace", Vector3.new(0.1, 0.3, 0.3), CFrame.new(0, 3.6, -0.53))
		local suit = RewardGear.addLook(model, "SantaSuit")
		T.eq(bear.Transparency, 1, "원복 곰돌이 패치 숨김")
		T.ok(suit ~= nil, "산타 옷")
		T.eq(model:FindFirstChild("KinderHat"), nil, "노란 모자 벗음")
		T.eq(model:FindFirstChild(PicnicGear.BAG_NAME), nil, "가방 벗음")
		T.ok(suit:FindFirstChild("SantaSuitHat") ~= nil, "산타 모자도 씀")
		for _, name in { "UpperTorso", "LeftUpperArm", "RightLowerArm", "RightHand", "LowerTorso", "LeftFoot" } do
			local cloth = suit:FindFirstChild("Suit" .. name)
			local weld = cloth and cloth:FindFirstChildOfClass("Weld")
			T.ok(weld and weld.Part0 == model[name], name .. " 옷 조각이 그 부위에 붙음")
			T.ok(cloth.Size.X > model[name].Size.X, name .. " 몸보다 조금 큼")
		end
		for _, d in suit:GetDescendants() do
			if d:IsA("BasePart") then
				T.ok(d:FindFirstChildOfClass("Weld") ~= nil, d.Name .. " 붙어 있음")
				T.ok(d.CanCollide == false and d.Massless == true, d.Name .. " 꾸미기만")
			end
		end
		local color = model.UpperTorso.Color
		RewardGear.clear(model)
		T.eq(model:FindFirstChild(RewardGear.LOOK_NAME), nil, "벗으면 옷 조각이 사라짐")
		T.eq(model.UpperTorso.Color, color, "몸 색은 그대로")
		T.eq(bear.Transparency, 0, "벗으면 곰돌이 패치 다시 보임")
		T.ok(RewardGear.preview("SantaSuit") ~= nil, "쪽지 그림")
	end)
	T.it("망토 선물은 가방 대신, 노란 모자는 그대로, 여러 조각이 몸통에 붙는다", function()
		for _, id in { "HeroCape", "RoyalCape" } do
			local model = character()
			local look = RewardGear.addLook(model, id)
			T.ok(look ~= nil, id)
			T.eq(model:FindFirstChild(PicnicGear.BAG_NAME), nil, id .. ": 가방 벗음")
			T.ok(model:FindFirstChild("KinderHat") ~= nil, id .. ": 모자 그대로")
			T.ok(look:GetAttribute("Cape") == true, "펄럭임 표시")
			local n = look:GetAttribute("CapeSegments")
			T.eq(n, RewardGear.CAPE_SEGMENTS, "조각 수")
			for i = 1, n do
				local seg = look:FindFirstChild("CapeSeg" .. i)
				local weld = seg and seg:FindFirstChild("GearWeld")
				T.ok(weld and weld.Part0 == model.UpperTorso, "조각 " .. i .. " 몸통에 붙음")
				T.ok(seg.CFrame.Position.Z > 0.5, "조각 " .. i .. " 등 뒤(+Z)")
			end
			local hem = look:FindFirstChild("CapeHem")
			T.eq(hem:FindFirstChild("GearWeld"), nil, "끝 장식은 몸통이 아니라 마지막 조각에")
			T.ok(hem:FindFirstChild("HemWeld").Part0 == look:FindFirstChild("CapeSeg" .. n), "끝 장식 연결")
		end
	end)
	T.it("망토 각도를 키우면 끝이 더 뒤로 날린다", function()
		local hinge = CFrame.new(0, 0.7, 0.56)
		local calm = RewardGear.capeFrames(hinge, 0.7, { 8, 2, 2, 2, 2 })
		local windy = RewardGear.capeFrames(hinge, 0.7, { 45, 12, 12, 12, 12 })
		T.ok(windy[5].Position.Z > calm[5].Position.Z + 1, "끝이 뒤로")
		T.ok(windy[5].Position.Y > calm[5].Position.Y, "끝이 위로 들림")
		T.ok(calm[5].Position.Y < -2, "가만히 있으면 아래로 늘어짐")
	end)
	T.it("손 선물은 오른손에 붙어 팔과 함께 흔들리고, 어깨 쪽으로 가지 않는다", function()
		for _, id in { "Lollipop", "CottonCandy", "Pinwheel", "Balloon" } do
			-- 팔이 늘어진 자세(0), 앞으로 흔듦(45), 뒤로 흔듦(-45)
			for _, swing in { 0, 45, -45 } do
				local model = character()
				local hand = model.RightHand
				local shoulderPos = Vector3.new(1.4, 4.2, 0)
				hand.CFrame = CFrame.new(shoulderPos)
					* CFrame.Angles(math.rad(swing), 0, 0)
					* CFrame.new(-shoulderPos)
					* hand.CFrame
				local held = RewardGear.addHeld(model, id)
				T.ok(held ~= nil, id)
				T.eq(model:GetAttribute(RewardGear.HOLD_ATTRIBUTE), true, id .. " 표시")
				if id ~= "Balloon" then
					for _, p in held:GetChildren() do
						local weld = p:FindFirstChild("GearWeld")
						if weld then
							T.ok(weld.Part0 == hand, id .. " " .. p.Name .. " 손에 붙음")
						else
							T.ok(p:FindFirstChild("BladeWeld") ~= nil, id .. " " .. p.Name .. " 날개는 축에")
						end
					end
					local stick = held:FindFirstChild("Stick")
					local dir = stick.CFrame.RightVector -- 원기둥 길이 방향 (손 → 막대 끝)
					-- 막대 방향: 앞(-Z)이나 위. 뒤(어깨·등 쪽)로 눕지 않는다
					T.ok(dir.Z < 0.15, id .. " 흔듦 " .. swing .. ": 막대가 뒤로 안 감 " .. dir.Z)
					local highest, frontMost = -math.huge, math.huge
					for _, p in held:GetChildren() do
						highest = math.max(highest, p.CFrame.Position.Y)
						frontMost = math.min(frontMost, p.CFrame.Position.Z)
					end
					-- 머리보다 낮고, 어깨 높이까지 오면 몸 앞(어깨 위가 아님)에 있다
					T.ok(highest < 5.6, id .. " 흔듦 " .. swing .. ": 머리보다 아래 " .. highest)
					T.ok(
						highest < 4.2 or frontMost < -1,
						id .. " 흔듦 " .. swing .. ": 높이 들면 몸 앞 " .. frontMost
					)
				end
				RewardGear.clear(model)
				T.eq(model:GetAttribute(RewardGear.HOLD_ATTRIBUTE), nil, id .. " 벗기면 표시 지움")
			end
		end
	end)
	T.it("바람개비는 돌릴 축이 있다", function()
		local model = character()
		local held = RewardGear.addHeld(model, "Pinwheel")
		T.ok(held:GetAttribute("Spinner") == true, "돌림 표시")
		local hub = held:FindFirstChild("Hub")
		T.ok(hub and hub:FindFirstChild("GearWeld").Part0 == model.RightHand, "축은 손에")
		local blades = 0
		for _, p in held:GetChildren() do
			if p.Name == "Blade" then
				blades += 1
				T.ok(p:FindFirstChild("BladeWeld").Part0 == hub, "날개는 축에")
			end
		end
		T.eq(blades, 8, "날개 4장(겹친 두 장씩)")
	end)
	T.it("쪽지 그림용 선물 모양: 몸 없이 선물만, 손 선물은 똑바로", function()
		for _, list in { RewardConfig.LOOKS, RewardConfig.HELD, RewardConfig.CHRISTMAS_LOOKS } do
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

T.describe("아바타 모자 벗기기", function()
	local PicnicGear = T.load("src/shared/PicnicGear")
	local function accessory(model, name, attachmentName, size, y)
		local a = Instance.new("Accessory")
		a.Name = name
		local h = Instance.new("Part")
		h.Name = "Handle"
		h.Size = size
		h.CFrame = CFrame.new(0, y, 0)
		h.Parent = a
		local att = Instance.new("Attachment")
		att.Name = attachmentName
		att.Parent = h
		a.Parent = model
		return a
	end
	T.it(
		"머리 위 모자(종류 상관없이)와 모자를 가리는 높은 머리 장식은 빼고, 짧은 머리·얼굴 장식은 둔다",
		function()
			local model = Instance.new("Model")
			local head = Instance.new("Part")
			head.Name = "Head"
			head.Size = Vector3.new(1.2, 1.2, 1.2)
			head.CFrame = CFrame.new(0, 5, 0)
			head.Parent = model
			accessory(model, "UgcHat", "HatAttachment", Vector3.new(1.4, 0.8, 1.4), 6)
			accessory(model, "TallHairHat", "HairAttachment", Vector3.new(1.5, 2, 1.5), 6.2)
			accessory(model, "ShortHair", "HairAttachment", Vector3.new(1.3, 0.6, 1.3), 5.6)
			accessory(model, "Glasses", "FaceFrontAttachment", Vector3.new(1, 0.3, 0.2), 5)
			accessory(model, "Wings", "BackAttachment", Vector3.new(3, 2, 0.5), 3.5)
			PicnicGear.removeClashing(model)
			T.eq(model:FindFirstChild("UgcHat"), nil, "모자")
			T.eq(model:FindFirstChild("TallHairHat"), nil, "높은 머리 장식")
			T.eq(model:FindFirstChild("Wings"), nil, "등 장식")
			T.ok(model:FindFirstChild("ShortHair") ~= nil, "짧은 머리")
			T.ok(model:FindFirstChild("Glasses") ~= nil, "안경")
			T.eq(PicnicGear.hatLift(model), 0, "모자를 띄우지 않음")
		end
	)
end)
