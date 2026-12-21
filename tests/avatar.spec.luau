-- 봇·NPC 외모와 동작 (진짜 플레이어처럼 보이기)
local AvatarLooks = T.load("src/server/Modules/AvatarLooks")
local NpcAnimator = T.load("src/server/Modules/NpcAnimator")

local function seq(values)
	local i = 0
	return {
		next = function()
			i += 1
			return values[(i - 1) % #values + 1]
		end,
	}
end

local function randomRng()
	return {
		next = function()
			return math.random()
		end,
	}
end

T.describe("외모 고르기", function()
	T.it("몸·머리카락·색·키를 모두 고른다", function()
		for _ = 1, 50 do
			local look = AvatarLooks.pick(randomRng())
			T.ok(AvatarLooks.BODIES[look.body] ~= nil, "몸")
			T.ok(table.find(AvatarLooks.HAIR, look.hair) ~= nil, "머리카락")
			T.ok(look.skin and look.shirt and look.pants, "색")
			T.ok(look.height >= AvatarLooks.HEIGHT_RANGE[1] and look.height <= AvatarLooks.HEIGHT_RANGE[2], "키")
			T.ok(look.width >= AvatarLooks.WIDTH_RANGE[1] and look.width <= AvatarLooks.WIDTH_RANGE[2], "몸집")
		end
	end)
	T.it("rng 끝값(0.999)에서도 목록 밖으로 안 나간다", function()
		local look = AvatarLooks.pick(seq({ 0.9999 }))
		T.ok(look.body and look.hair and look.skin and look.shirt and look.pants, "모두 있음")
	end)
	T.it("봇 10명이면 서로 다른 모습이 여럿 나온다", function()
		local seen = {}
		local n = 0
		for _ = 1, 10 do
			local look = AvatarLooks.pick(randomRng())
			local key = ("%s|%d|%s"):format(look.body, look.hair, tostring(look.shirt))
			if not seen[key] then
				seen[key] = true
				n += 1
			end
		end
		T.ok(n >= 5, "다양한 모습 " .. n)
	end)
	T.it("정해 준 값(옷 색·몸)은 그대로 쓴다", function()
		local shirt = Color3.fromRGB(1, 2, 3)
		local look = AvatarLooks.pick(randomRng(), { shirt = shirt, body = "Man", girl = true })
		T.eq(look.shirt, shirt, "셔츠")
		T.eq(look.body, "Man", "몸")
		T.eq(look.girl, true, "여자아이")
	end)
	T.it("아이템 ID는 모두 양의 정수", function()
		for name, body in AvatarLooks.BODIES do
			for part, id in body do
				T.ok(type(id) == "number" and id > 0 and id % 1 == 0, name .. "." .. part)
			end
		end
		for _, id in AvatarLooks.HAIR do
			T.ok(type(id) == "number" and id > 0 and id % 1 == 0, "머리카락 " .. tostring(id))
		end
	end)
end)

T.describe("외모 만들기 재시도", function()
	T.it("점점 단순해지고 마지막은 색만", function()
		local look = AvatarLooks.pick(randomRng())
		local list = AvatarLooks.attempts(look)
		T.eq(#list, 4, "시도 수")
		T.ok(list[1].body and list[1].hair, "첫 시도는 전부")
		T.eq(list[#list].body, nil, "마지막엔 몸 없음")
		T.eq(list[#list].hair, nil, "마지막엔 머리카락 없음")
		T.eq(list[#list].shirt, look.shirt, "색은 유지")
		T.ok(look.body and look.hair, "원본은 그대로")
	end)
	T.it("HumanoidDescription 값: 몸 부위·머리카락·색", function()
		local look = AvatarLooks.pick(randomRng(), { body = "Man" })
		local f = AvatarLooks.descriptionFields(look)
		T.eq(f.Torso, AvatarLooks.BODIES.Man.Torso, "몸통")
		T.eq(f.Face, AvatarLooks.BODIES.Man.Face, "얼굴")
		T.eq(f.HairAccessory, tostring(look.hair), "머리카락")
		T.eq(f.TorsoColor, look.shirt, "셔츠 색")
		T.eq(f.LeftLegColor, look.pants, "바지 색")
		T.eq(f.HeadColor, look.skin, "피부 색")
		local plain = AvatarLooks.descriptionFields(AvatarLooks.attempts(look)[4])
		T.eq(plain.Torso, nil, "색만일 때 몸 없음")
		T.eq(plain.HairAccessory, nil, "색만일 때 머리카락 없음")
	end)
end)

T.describe("동작 고르기", function()
	T.it("멈추면 대기, 천천히는 걷기, 빠르면 뛰기", function()
		T.eq((NpcAnimator.chooseMove("ground", 0)), "idle", "정지")
		T.eq((NpcAnimator.chooseMove("ground", 0.5)), "idle", "거의 정지")
		T.eq((NpcAnimator.chooseMove("ground", 6)), "walk", "걷기")
		T.eq((NpcAnimator.chooseMove("ground", 14.4)), "run", "봇 속도(16×0.9)는 뛰기")
		T.eq((NpcAnimator.chooseMove("ground", 16)), "run", "사람 속도")
	end)
	T.it("공중·사다리·물", function()
		T.eq((NpcAnimator.chooseMove("jump", 10)), "jump", "점프")
		T.eq((NpcAnimator.chooseMove("fall", 10)), "fall", "떨어짐")
		T.eq((NpcAnimator.chooseMove("climb", 5)), "climb", "오르기")
		T.eq((NpcAnimator.chooseMove("swim", 5)), "swim", "수영")
		T.eq((NpcAnimator.chooseMove("swim", 0)), "swimidle", "물에 떠 있기")
	end)
	T.it("재생 속도는 이동 속도를 따라가되 너무 튀지 않는다", function()
		local _, slow = NpcAnimator.chooseMove("ground", 4)
		local _, fast = NpcAnimator.chooseMove("ground", 8)
		T.ok(fast > slow, "빠를수록 빨리")
		local _, run = NpcAnimator.chooseMove("ground", 100)
		T.ok(run <= 1.6, "상한")
	end)
	T.it("Humanoid 상태를 동작 상태로", function()
		local s = Enum.HumanoidStateType
		T.eq(NpcAnimator.stateOf(s.Jumping), "jump", "점프")
		T.eq(NpcAnimator.stateOf(s.Freefall), "fall", "떨어짐")
		T.eq(NpcAnimator.stateOf(s.Climbing), "climb", "오르기")
		T.eq(NpcAnimator.stateOf(s.Swimming), "swim", "수영")
		T.eq(NpcAnimator.stateOf(s.Running), "ground", "달리기")
		T.eq(NpcAnimator.stateOf(s.Landed), "ground", "착지")
	end)
	T.it("모든 동작 묶음에 필요한 동작이 다 있다", function()
		for setName, set in NpcAnimator.SETS do
			for _, name in { "idle", "walk", "run", "jump", "fall", "climb", "swim", "swimidle" } do
				T.ok(type(set[name]) == "number" and set[name] > 0, setName .. "." .. name)
			end
		end
	end)
end)

T.describe("HumanoidDescription 속성 이름", function()
	T.it("descriptionFields의 이름이 실제 Roblox 속성", function()
		local look = AvatarLooks.pick(randomRng())
		local description = Instance.new("HumanoidDescription")
		for field, value in AvatarLooks.descriptionFields(look) do
			local ok, err = pcall(function()
				(description :: any)[field] = value
			end)
			T.ok(ok, field .. ": " .. tostring(err))
		end
	end)
end)

T.describe("유치원 모자와 머리카락", function()
	local PicnicGear = T.load("src/shared/PicnicGear")

	local function part(parent, name, size, cframe)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cframe
		p.Parent = parent
		return p
	end
	local function accessory(model, name, size, y)
		local a = Instance.new("Accessory")
		a.Name = name
		part(a, "Handle", size, CFrame.new(0, y, 0))
		a.Parent = model
		return a
	end
	local function botModel()
		local model = Instance.new("Model")
		part(model, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 5, 0))
		part(model, "UpperTorso", Vector3.new(2, 1.6, 1), CFrame.new(0, 3.6, 0))
		return model
	end

	T.it("기울어진 파트의 꼭대기 높이", function()
		local p = Instance.new("Part")
		p.Size = Vector3.new(4, 1, 1)
		p.CFrame = CFrame.new(0, 10, 0)
		T.ok(math.abs(PicnicGear.partTopY(p) - 10.5) < 1e-4, "똑바로")
		p.CFrame = CFrame.new(0, 10, 0) * CFrame.Angles(0, 0, math.rad(90))
		T.ok(math.abs(PicnicGear.partTopY(p) - 12) < 1e-4, "세우면 길이 방향이 위로")
	end)
	T.it("봇: 모자를 덮는 높은 머리카락은 빼고 낮은 머리카락은 둔다", function()
		local model = botModel()
		accessory(model, "TallHair", Vector3.new(1.5, 2, 1.5), 6.2) -- 꼭대기 7.2 (머리 위 1.6)
		accessory(model, "ShortHair", Vector3.new(1.3, 0.6, 1.3), 5.6) -- 꼭대기 5.9 (머리 위 0.3)
		PicnicGear.equip(model, 1)
		T.eq(model:FindFirstChild("TallHair"), nil, "높은 머리카락")
		T.ok(model:FindFirstChild("ShortHair") ~= nil, "낮은 머리카락")
		T.ok(model:FindFirstChild("KinderHat") ~= nil, "모자")
		T.ok(model:FindFirstChild("PicnicBag") ~= nil, "가방")
	end)
	T.it("모자를 올려 얹을 높이 계산", function()
		local model = botModel()
		accessory(model, "TallHair", Vector3.new(1.5, 2, 1.5), 6.2)
		local list, overflow = PicnicGear.coveringAccessories(model)
		T.eq(#list, 1, "덮는 장신구 수")
		-- 머리 꼭대기 5.6, 기준 5.6 + 1.2*0.4 = 6.08, 머리카락 꼭대기 7.2
		T.ok(math.abs(overflow - 1.12) < 1e-4, "넘친 높이 " .. overflow)
		local hat = PicnicGear.addHat(model, overflow)
		local crown = hat and hat:FindFirstChild("Crown")
		T.ok(crown and crown.CFrame.Position.Y > 6.5, "모자가 위로 올라감")
	end)
end)

T.describe("유치원 원복", function()
	local PicnicGear = T.load("src/shared/PicnicGear")
	local U = PicnicGear.UNIFORM

	local function r15(skinColor)
		local model = Instance.new("Model")
		local y = 5
		for _, name in
			{
				"Head",
				"UpperTorso",
				"LowerTorso",
				"LeftUpperArm",
				"LeftLowerArm",
				"LeftHand",
				"RightUpperArm",
				"RightLowerArm",
				"RightHand",
				"LeftUpperLeg",
				"LeftLowerLeg",
				"LeftFoot",
				"RightUpperLeg",
				"RightLowerLeg",
				"RightFoot",
			}
		do
			local p = Instance.new("Part")
			p.Name = name
			p.Size = if name == "LowerTorso" then Vector3.new(2, 0.4, 1) else Vector3.new(1, 1, 1)
			p.CFrame = CFrame.new(0, y, 0)
			p.Color = if name == "Head" then skinColor else Color3.new(1, 0, 0)
			p.Parent = model
			y -= 0.3
		end
		local shirt = Instance.new("Shirt")
		shirt.Parent = model
		local pants = Instance.new("Pants")
		pants.Parent = model
		local bodyColors = Instance.new("BodyColors")
		bodyColors.Parent = model
		return model
	end

	T.it("부위별 색 역할: 반팔·반바지·운동화", function()
		T.eq(PicnicGear.uniformRole("UpperTorso"), "shirt", "몸통")
		T.eq(PicnicGear.uniformRole("LeftUpperArm"), "shirt", "소매")
		T.eq(PicnicGear.uniformRole("LeftLowerArm"), "skin", "아래팔")
		T.eq(PicnicGear.uniformRole("LowerTorso"), "shorts", "엉덩이")
		T.eq(PicnicGear.uniformRole("RightUpperLeg"), "shorts", "허벅지 (반바지)")
		T.eq(PicnicGear.uniformRole("RightUpperLeg", true), "skin", "허벅지 (치마)")
		T.eq(PicnicGear.uniformRole("LeftLowerLeg"), "skin", "종아리")
		T.eq(PicnicGear.uniformRole("RightFoot"), "shoe", "운동화")
		T.eq(PicnicGear.uniformRole("Head"), nil, "머리는 그대로")
	end)
	T.it("원래 옷을 벗기고 원복 색, 피부는 머리 색", function()
		local skin = Color3.fromRGB(141, 85, 54)
		local model = r15(skin)
		PicnicGear.applyUniform(model)
		T.eq(model:FindFirstChildOfClass("Shirt"), nil, "셔츠 벗김")
		T.eq(model:FindFirstChildOfClass("Pants"), nil, "바지 벗김")
		T.eq(model:FindFirstChildOfClass("BodyColors"), nil, "몸 색 설정 뺌")
		T.eq(model.UpperTorso.Color, U.shirt, "흰 카라티")
		T.eq(model.LeftUpperLeg.Color, U.shorts, "남색 반바지")
		T.eq(model.LeftFoot.Color, U.shoe, "흰 운동화")
		T.eq(model.LeftHand.Color, skin, "손은 피부색")
		T.eq(model.Head.Color, skin, "머리 그대로")
		local details = model:FindFirstChild("UniformDetails")
		T.ok(
			details and details:FindFirstChild("CollarBand") and details:FindFirstChild("BearFace"),
			"카라·곰 패치"
		)
		T.eq(model:FindFirstChild("UniformSkirt"), nil, "반바지면 치마 없음")
	end)
	T.it("치마", function()
		local model = r15(Color3.fromRGB(255, 220, 185))
		PicnicGear.applyUniform(model, { skirt = true })
		T.ok(model:FindFirstChild("UniformSkirt") ~= nil, "치마")
		T.eq(model.LeftUpperLeg.Color, model.Head.Color, "치마 아래 허벅지는 피부")
	end)
	T.it("겹쳐 입는 옷 장신구도 옷으로 본다", function()
		local jacket = Instance.new("Accessory")
		jacket.AccessoryType = Enum.AccessoryType.Jacket
		T.ok(PicnicGear.isClothing(jacket), "재킷")
		local hair = Instance.new("Accessory")
		hair.AccessoryType = Enum.AccessoryType.Hair
		T.ok(not PicnicGear.isClothing(hair), "머리카락은 옷 아님")
	end)
end)

T.describe("머리카락이 모자를 뚫지 않게", function()
	local PicnicGear = T.load("src/shared/PicnicGear")
	local function headModel()
		local model = Instance.new("Model")
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(1.2, 1.2, 1.2)
		head.CFrame = CFrame.new(0, 5, 0)
		head.Parent = model
		return model
	end
	local function hair(model, size, offset)
		local a = Instance.new("Accessory")
		a.AccessoryType = Enum.AccessoryType.Hair
		local h = Instance.new("Part")
		h.Name = "Handle"
		h.Size = size
		h.CFrame = CFrame.new(Vector3.new(0, 5, 0) + offset)
		h.Parent = a
		a.Parent = model
	end
	local function crownWidth(hat)
		return hat:FindFirstChild("Crown").Size.Y
	end

	T.it("머리카락이 없으면 모자는 기본 크기", function()
		local model = headModel()
		T.eq(PicnicGear.hairRadius(model), 0, "반지름")
		T.ok(math.abs(crownWidth(PicnicGear.addHat(model)) - 1.2 * 1.06) < 1e-4, "기본 폭")
	end)
	T.it("부스스한 머리카락이면 모자가 그만큼 넓어진다", function()
		local model = headModel()
		hair(model, Vector3.new(1.45, 1, 1.4), Vector3.new(0, 0.3, 0.05))
		T.ok(math.abs(PicnicGear.hairRadius(model) - 0.75) < 1e-4, "반지름 " .. PicnicGear.hairRadius(model))
		local width = crownWidth(PicnicGear.addHat(model))
		T.ok(width > 1.2 * 1.06 + 0.1, "기본보다 넓음 " .. width)
	end)
	T.it(
		"아주 큰 머리카락이어도 모자는 머리 폭의 1.25배까지만 (공사장 모자처럼 커지지 않게)",
		function()
			local model = headModel()
			hair(model, Vector3.new(4, 3, 4), Vector3.zero)
			local width = crownWidth(PicnicGear.addHat(model))
			T.ok(math.abs(width - 1.2 * PicnicGear.MAX_CROWN_RATIO) < 1e-4, "상한 " .. width)
		end
	)
	T.it("긴 머리·묶은 머리는 여자아이(치마)", function()
		local AvatarLooks = T.load("src/server/Modules/AvatarLooks")
		T.eq(AvatarLooks.pick(randomRng(), { hair = 376527350 }).girl, true, "포니테일")
		T.eq(AvatarLooks.pick(randomRng(), { hair = 63690008 }).girl, false, "짧은 머리")
		for _, body in AvatarLooks.BODY_ORDER do
			T.ok(AvatarLooks.BODIES[body] ~= nil, "몸 " .. body)
		end
	end)
end)

T.describe("모자·가방 붙이는 방식", function()
	local PicnicGear = T.load("src/shared/PicnicGear")
	T.it("모자는 머리 기준 위치(C0)로 붙어서 머리 위에 있다", function()
		local model = Instance.new("Model")
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(1.2, 1.2, 1.2)
		head.CFrame = CFrame.new(3, 5, -2)
		head.Parent = model
		local hat = PicnicGear.addHat(model)
		for _, part in hat:GetChildren() do
			local weld = part:FindFirstChildOfClass("Weld")
			T.ok(weld ~= nil and weld.Part0 == head and weld.Part1 == part, part.Name .. " Weld")
			T.ok(part:FindFirstChildOfClass("WeldConstraint") == nil, part.Name .. " WeldConstraint 안 씀")
			local diff = (head.CFrame * weld.C0).Position - part.CFrame.Position
			T.ok(diff.Magnitude < 1e-4, part.Name .. " 위치")
		end
		local crownWeld = hat.Crown:FindFirstChildOfClass("Weld")
		T.ok(crownWeld.C0.Position.Y > 0.3, "모자 몸통이 머리 중심보다 위 " .. crownWeld.C0.Position.Y)
	end)
end)

T.describe("크로스백", function()
	local PicnicGear = T.load("src/shared/PicnicGear")
	local function body()
		local model = Instance.new("Model")
		local torso = Instance.new("Part")
		torso.Name = "UpperTorso"
		torso.Size = Vector3.new(2, 1.6, 1)
		torso.CFrame = CFrame.new(0, 3.6, 0)
		torso.Parent = model
		local hand = Instance.new("Part")
		hand.Name = "RightHand"
		hand.Size = Vector3.new(0.6, 0.4, 0.6)
		hand.CFrame = CFrame.new(1.4, 2, 0)
		hand.Parent = model
		return model, torso, hand
	end
	T.it("오른쪽 어깨에서 왼쪽 허리로 내려오는 끈, 가방은 왼쪽 앞 허리", function()
		local model, torso, hand = body()
		local bag = PicnicGear.addBag(model, Color3.new(1, 0.8, 0.2))
		T.ok(bag ~= nil and bag.Name == PicnicGear.BAG_NAME, "가방 모델")
		local pouch = bag:FindFirstChild("Bag")
		local p = torso.CFrame:PointToObjectSpace(pouch.CFrame.Position)
		T.ok(p.X < 0, "왼쪽 (입은 사람 기준) " .. p.X)
		T.ok(p.Z < 0, "앞쪽 " .. p.Z)
		T.ok(p.Y < -0.8, "허리 높이 " .. p.Y)
		T.ok((pouch.CFrame.Position - hand.CFrame.Position).Magnitude > 2, "오른손 선물과 떨어져 있음")
		local front = bag:FindFirstChild("StrapFront")
		-- 끈의 길이 방향(오른쪽 위 → 왼쪽 아래)
		local dir = front.CFrame.RightVector
		T.ok(dir.X * dir.Y > 0, "끈이 비스듬함 (" .. dir.X .. ", " .. dir.Y .. ")")
		T.ok(bag:FindFirstChild("StrapBack") and bag:FindFirstChild("StrapShoulder"), "등 끈·어깨 끈")
		for _, part in bag:GetChildren() do
			T.ok(part.CanCollide == false and part.Massless == true, part.Name .. " 꾸미기만")
			local weld = part:FindFirstChildOfClass("Weld")
			T.ok(weld and weld.Part0 == torso, part.Name .. " 몸통에 붙음")
		end
	end)
end)

T.describe("기본 가방 색", function()
	T.it("기본 가방은 모두 노란색 (다른 색은 유료·선물용)", function()
		local PicnicGear = T.load("src/shared/PicnicGear")
		T.eq(#PicnicGear.BAG_COLORS, 1, "색 수")
		local c = PicnicGear.BAG_COLORS[1]
		T.ok(c.R > 0.9 and c.G > 0.7 and c.B < 0.3, "노란색")
	end)
end)
