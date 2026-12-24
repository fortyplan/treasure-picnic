-- RewardGear: 쪽지 선물 모양 만들기 (기획서 4.8절)
--
--   * 특별 쪽지 선물(머리·등): 왕관, 마술사 모자, 해적 모자, 꽃 화관 / 영웅 망토, 임금님 망토
--     크리스마스 에디션 동안은 산타 모자, 루돌프 코와 뿔, 산타 옷도 (RewardConfig.CHRISTMAS_LOOKS)
--     모자는 노란 유치원 모자 대신 쓰고, 망토는 가방 대신 맨다. 원복은 그대로.
--   * 황금 쪽지 선물(손): 헬륨 풍선, 왕사탕, 솜사탕. 오른손에 든다.
--     풍선은 줄에 매달려 머리 옆 위에서 둥둥 떠다닌다 (몸통 위 지점을 부드럽게 따라감)
--   * PicnicGear처럼 파트로 직접 만든다. 무게·부딪힘·터치·레이캐스트 없음 (꾸미기만, 능력치 효과 없음)

local PicnicGear = require(script.Parent.PicnicGear)

local RewardGear = {}

RewardGear.LOOK_NAME = "RewardLook"
RewardGear.HELD_NAME = "RewardHeld"

local part = PicnicGear.part
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- 원기둥을 세운다
local FACING = CFrame.Angles(0, math.rad(90), 0) -- 원기둥 축을 앞뒤(Z)로 (동그란 면이 앞뒤를 봄)

local GOLD = Color3.fromRGB(255, 196, 40)
local BLACK = Color3.fromRGB(30, 30, 36)
local WHITE = Color3.fromRGB(250, 250, 250)

RewardGear.BALLOON_COLORS = {
	Color3.fromRGB(240, 60, 70), -- 빨강
	Color3.fromRGB(80, 170, 255), -- 하늘
	Color3.fromRGB(255, 120, 190), -- 분홍
	Color3.fromRGB(255, 210, 50), -- 노랑
	Color3.fromRGB(110, 210, 110), -- 초록
}

local function shine(p: BasePart, amount: number)
	p.Reflectance = amount
	return p
end

---------------------------------------------------------------------------
-- 머리 선물 (모자)
---------------------------------------------------------------------------

-- 머리 꼭대기 기준 CFrame과 머리 크기, 모자 폭 (유치원 모자와 같은 계산)
local function headFrame(model: Model, lift: number): (CFrame?, number, number, BasePart?)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil, 0, 0, nil
	end
	local w, h = PicnicGear.headSize(head)
	local width = math.clamp(PicnicGear.hairRadius(model) * 2 * 1.02, w * 1.06, w * PicnicGear.MAX_CROWN_RATIO)
	return head.CFrame * CFrame.new(0, h / 2 + lift, 0), h, width, head
end

local HATS = {}

-- 황금 왕관: 금빛 띠 + 뾰족한 다이아 모양 6개 + 앞쪽 빨간 보석
function HATS.Crown(folder: Model, top: CFrame, h: number, cw: number)
	local bandH = h * 0.36
	local base = top * CFrame.new(0, -h * 0.1, 0)
	shine(
		part(folder, "Band", Vector3.new(bandH, cw, cw), GOLD, base * CFrame.new(0, bandH / 2, 0) * UPRIGHT, "Cylinder"),
		0.25
	)
	local spike = cw * 0.36
	for i = 0, 5 do
		local angle = math.rad(i * 60)
		local r = cw * 0.42
		shine(
			part(
				folder,
				"Point",
				Vector3.new(spike * 0.5, spike, spike * 0.5),
				GOLD,
				base
					* CFrame.new(math.sin(angle) * r, bandH + spike * 0.2, -math.cos(angle) * r)
					* CFrame.Angles(0, -angle, 0)
					* CFrame.Angles(0, 0, math.rad(45))
			),
			0.25
		)
		part(
			folder,
			"PointGem",
			Vector3.new(spike * 0.28, spike * 0.28, spike * 0.28),
			WHITE,
			base * CFrame.new(math.sin(angle) * r, bandH + spike * 0.72, -math.cos(angle) * r),
			"Ball"
		)
	end
	local gem = part(
		folder,
		"Gem",
		Vector3.new(cw * 0.2, cw * 0.2, cw * 0.2),
		Color3.fromRGB(230, 30, 60),
		base * CFrame.new(0, bandH / 2, -cw / 2 - 0.02),
		"Ball"
	)
	gem.Material = Enum.Material.Neon
end

-- 마술사 모자: 넓은 챙 + 높은 검은 원통 + 빨간 띠
function HATS.TopHat(folder: Model, top: CFrame, h: number, cw: number)
	local base = top * CFrame.new(0, -h * 0.14, 0)
	local brim = h * 0.07
	part(
		folder,
		"Brim",
		Vector3.new(brim, cw * 1.55, cw * 1.55),
		BLACK,
		base * CFrame.new(0, brim / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	local bodyH = h * 1.0
	part(
		folder,
		"Body",
		Vector3.new(bodyH, cw * 0.98, cw * 0.98),
		BLACK,
		base * CFrame.new(0, brim + bodyH / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	part(
		folder,
		"Ribbon",
		Vector3.new(h * 0.2, cw * 1.01, cw * 1.01),
		Color3.fromRGB(210, 30, 50),
		base * CFrame.new(0, brim + h * 0.12, 0) * UPRIGHT,
		"Cylinder"
	)
	-- 마술 지팡이 별 장식 (리본 앞)
	shine(
		part(
			folder,
			"Star",
			Vector3.new(h * 0.16, h * 0.16, 0.05),
			GOLD,
			base * CFrame.new(cw * 0.22, brim + h * 0.12, -cw * 0.5 - 0.03) * CFrame.Angles(0, 0, math.rad(45))
		),
		0.3
	)
end

-- 해적 모자: 검은 둥근 모자 + 양옆으로 뻗은 날개 + 하얀 해골 + 금색 테두리
function HATS.PirateHat(folder: Model, top: CFrame, h: number, cw: number)
	local base = top * CFrame.new(0, -h * 0.1, 0)
	part(
		folder,
		"Cap",
		Vector3.new(cw * 1.04, h * 0.62, cw * 1.04),
		BLACK,
		base * CFrame.new(0, h * 0.12, 0),
		"Ellipsoid"
	)
	part(
		folder,
		"WingsTrim",
		Vector3.new(cw * 1.86, h * 0.5, cw * 0.62),
		GOLD,
		base * CFrame.new(0, h * 0.26, 0),
		"Ellipsoid"
	)
	part(
		folder,
		"Wings",
		Vector3.new(cw * 1.8, h * 0.52, cw * 0.66),
		BLACK,
		base * CFrame.new(0, h * 0.28, 0),
		"Ellipsoid"
	)
	-- 해골: 하얀 공 + 검은 눈 두 개
	local skull = base * CFrame.new(0, h * 0.32, -cw * 0.33)
	local s = h * 0.22
	part(folder, "Skull", Vector3.new(s, s, s * 0.6), WHITE, skull, "Ellipsoid")
	for _, side in { -1, 1 } do
		part(
			folder,
			"SkullEye",
			Vector3.new(s * 0.26, s * 0.26, s * 0.2),
			BLACK,
			skull * CFrame.new(side * s * 0.2, s * 0.05, -s * 0.26),
			"Ball"
		)
	end
end

-- 꽃 화관: 초록 덩굴 고리 + 머리를 빙 둘러싼 알록달록 꽃 8송이
local FLOWER_COLORS = {
	Color3.fromRGB(255, 120, 170),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 190, 60),
	Color3.fromRGB(190, 130, 255),
}
function HATS.FlowerCrown(folder: Model, top: CFrame, h: number, cw: number)
	local base = top * CFrame.new(0, -h * 0.12, 0)
	part(
		folder,
		"Vine",
		Vector3.new(h * 0.1, cw * 1.06, cw * 1.06),
		Color3.fromRGB(80, 160, 70),
		base * UPRIGHT,
		"Cylinder"
	)
	local r = cw * 0.54
	local d = h * 0.4
	for i = 0, 7 do
		local angle = math.rad(i * 45)
		local at = base * CFrame.new(math.sin(angle) * r, h * 0.04, -math.cos(angle) * r)
		part(folder, "Petals", Vector3.new(d, d * 0.7, d), FLOWER_COLORS[i % #FLOWER_COLORS + 1], at, "Ellipsoid")
		part(
			folder,
			"Center",
			Vector3.new(d * 0.4, d * 0.4, d * 0.4),
			Color3.fromRGB(255, 220, 60),
			at * CFrame.new(0, d * 0.22, 0),
			"Ball"
		)
	end
end

-- 크리스마스 선물 (RewardConfig.CHRISTMAS_LOOKS). 크리스마스가 지나 목록에서 빠지면 더는 안 나온다.
-- 걷어낼 때는 이 두 함수와 Strings의 Reward.SantaHat·Reward.Rudolph를 지운다.
local SANTA_RED = Color3.fromRGB(215, 30, 40)
local FUR = Color3.fromRGB(252, 252, 252)

-- 산타 모자: 하얀 털 띠 + 위로 갈수록 가늘어지며 뒤로 꺾여 늘어지는 빨간 고깔 + 끝에 하얀 방울
function HATS.SantaHat(folder: Model, top: CFrame, h: number, cw: number)
	local base = top * CFrame.new(0, -h * 0.16, 0)
	local bandH = h * 0.24
	local band = part(
		folder,
		"Fur",
		Vector3.new(bandH, cw * 1.08, cw * 1.08),
		FUR,
		base * CFrame.new(0, bandH / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	band.Material = Enum.Material.Sand -- 보송보송한 털 느낌
	-- 고깔: 길쭉한 공 모양 조각 12개를 겹쳐 이으며 조금씩 뒤로 젖힌다 (매끈하게 가늘어지며 굽는다)
	local cf = base * CFrame.new(0, bandH * 0.8, 0)
	local radius = cw * 0.5
	local seg = h * 0.115
	part(
		folder,
		"Cone0",
		Vector3.new(seg, radius * 2, radius * 2),
		SANTA_RED,
		cf * CFrame.new(0, seg / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	cf = cf * CFrame.new(0, seg * 0.5, 0)
	for i = 1, 12 do
		cf = cf * CFrame.Angles(math.rad(0.5 + i * 1.4), 0, 0) -- 뒤로 (+Z 쪽으로) 꺾인다
		local r = radius * (1 - (i - 1) * 0.07)
		part(
			folder,
			"Cone" .. i,
			Vector3.new(r * 2, seg * 3.2, r * 2),
			SANTA_RED,
			cf * CFrame.new(0, seg / 2, 0),
			"Ellipsoid"
		)
		cf = cf * CFrame.new(0, seg, 0)
	end
	local ball = h * 0.3
	local pom = part(folder, "Pompom", Vector3.new(ball, ball, ball), FUR, cf * CFrame.new(0, ball * 0.15, 0), "Ball")
	pom.Material = Enum.Material.Sand
end

-- 루돌프: 머리 위 빨간 머리띠에 달린 뿔 두 개 + 얼굴 가운데 반짝이는 빨간 코
local ANTLER = Color3.fromRGB(120, 74, 40)
local HEADBAND = Color3.fromRGB(200, 30, 40)
function HATS.Rudolph(folder: Model, top: CFrame, h: number, cw: number, head: BasePart)
	local base = top * CFrame.new(0, h * 0.03, 0)
	-- 머리띠: 귀에서 귀로 머리 위를 넘어가는 반원 (짧은 조각 9개)
	local r = cw * 0.53
	for i = 0, 8 do
		local a = math.rad(-90 + i * 22.5)
		part(
			folder,
			"Band",
			Vector3.new(h * 0.14, h * 0.12, r * 0.46),
			HEADBAND,
			base
				* CFrame.new(math.sin(a) * r, (math.cos(a) - 1) * r * 0.85, 0)
				* CFrame.Angles(0, 0, -a)
				* CFrame.Angles(0, math.rad(90), 0)
		)
	end
	-- 뿔: 바깥 위로 뻗은 줄기 + 가지 두 개 + 끝이 둥글게
	local thick = h * 0.12
	for _, side in { -1, 1 } do
		local root = base * CFrame.new(side * cw * 0.26, -h * 0.02, 0)
		local stemLen = h * 0.7
		local stem = root * CFrame.Angles(0, 0, math.rad(-side * 22))
		part(folder, "Antler", Vector3.new(thick, stemLen, thick), ANTLER, stem * CFrame.new(0, stemLen / 2, 0))
		part(
			folder,
			"AntlerTip",
			Vector3.new(thick * 1.2, thick * 1.2, thick * 1.2),
			ANTLER,
			stem * CFrame.new(0, stemLen, 0),
			"Ball"
		)
		for k, at in { 0.42, 0.75 } do
			local len = h * (if k == 1 then 0.34 else 0.26)
			local branch = stem * CFrame.new(0, stemLen * at, 0) * CFrame.Angles(0, 0, math.rad(side * 55))
			part(
				folder,
				"AntlerBranch",
				Vector3.new(thick * 0.85, len, thick * 0.85),
				ANTLER,
				branch * CFrame.new(0, len / 2, 0)
			)
			part(folder, "AntlerTip", Vector3.new(thick, thick, thick), ANTLER, branch * CFrame.new(0, len, 0), "Ball")
		end
	end
	-- 빨간 코: 얼굴 앞, 눈보다 조금 아래
	local w, hh = PicnicGear.headSize(head)
	local n = hh * 0.3
	local nose = part(
		folder,
		"Nose",
		Vector3.new(n, n, n),
		Color3.fromRGB(235, 20, 30),
		head.CFrame * CFrame.new(0, -hh * 0.06, -w / 2 - n * 0.18),
		"Ball"
	)
	nose.Material = Enum.Material.Neon -- 밤에도 빛난다
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 60, 60)
	glow.Range = 4
	glow.Brightness = 1.2
	glow.Parent = nose
end

-- 산타 옷 한 벌 (크리스마스 선물): 산타 모자 + 빨간 윗옷·바지, 하얀 털 테두리, 검은 허리띠와 금 버클,
-- 하얀 장갑, 검은 장화. 몸 색을 바꾸지 않고 몸 부위마다 조금 큰 옷 조각을 덧입혀 붙인다
-- (벗을 때 조각만 지우면 원복으로 돌아온다). 가방은 벗는다 (윗옷이 끈을 덮으므로).
local SUIT_PIECES = {
	-- 몸 부위, 색, 덧입는 두께
	{ "UpperTorso", SANTA_RED, 0.12 },
	{ "LowerTorso", SANTA_RED, 0.12 },
	{ "Torso", SANTA_RED, 0.12 }, -- R6
	{ "LeftUpperArm", SANTA_RED, 0.1 },
	{ "RightUpperArm", SANTA_RED, 0.1 },
	{ "LeftLowerArm", SANTA_RED, 0.1 },
	{ "RightLowerArm", SANTA_RED, 0.1 },
	{ "Left Arm", SANTA_RED, 0.1 },
	{ "Right Arm", SANTA_RED, 0.1 },
	{ "LeftHand", FUR, 0.08 },
	{ "RightHand", FUR, 0.08 },
	{ "LeftUpperLeg", SANTA_RED, 0.1 },
	{ "RightUpperLeg", SANTA_RED, 0.1 },
	{ "Left Leg", SANTA_RED, 0.1 },
	{ "Right Leg", SANTA_RED, 0.1 },
	{ "LeftLowerLeg", BLACK, 0.1 },
	{ "RightLowerLeg", BLACK, 0.1 },
	{ "LeftFoot", BLACK, 0.1 },
	{ "RightFoot", BLACK, 0.1 },
}

local SUIT_HIDDEN = "HiddenBySuit" -- 산타 옷 때문에 숨긴 원복 장식 (원래 투명도)

local function weldTo(p: BasePart, to: BasePart)
	local weld = Instance.new("Weld")
	weld.Name = "GearWeld"
	weld.Part0 = to
	weld.Part1 = p
	weld.C0 = to.CFrame:ToObjectSpace(p.CFrame)
	weld.C1 = CFrame.new()
	weld.Parent = p
end

local function addSantaSuit(folder: Model, model: Model): boolean
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return false
	end
	for _, piece in SUIT_PIECES do
		local limb = model:FindFirstChild(piece[1])
		if limb and limb:IsA("BasePart") then
			local t = piece[3]
			local cloth =
				part(folder, "Suit" .. piece[1], limb.Size + Vector3.new(t, t * 0.4, t), piece[2], limb.CFrame)
			weldTo(cloth, limb)
			-- 소매 끝 하얀 털
			if string.find(piece[1], "LowerArm") or piece[1] == "Left Arm" or piece[1] == "Right Arm" then
				local cuff = part(
					folder,
					"Cuff",
					Vector3.new(limb.Size.X + t * 1.8, 0.18, limb.Size.Z + t * 1.8),
					FUR,
					limb.CFrame * CFrame.new(0, -limb.Size.Y / 2 + 0.1, 0)
				)
				cuff.Material = Enum.Material.Sand
				weldTo(cuff, limb)
			end
		end
	end
	-- 윗옷: 앞섶 하얀 털 줄, 아래 단 하얀 털, 허리띠와 버클 (몸통에 붙인다)
	local s = torso.Size
	local front = -(s.Z + 0.12) / 2
	local hips = model:FindFirstChild("LowerTorso")
	local hemAt = if hips and hips:IsA("BasePart")
		then hips.CFrame * CFrame.new(0, -hips.Size.Y / 2 + 0.06, 0)
		else torso.CFrame * CFrame.new(0, -s.Y / 2 + 0.06, 0)
	local stripe = part(
		folder,
		"FurStripe",
		Vector3.new(s.X * 0.18, s.Y, 0.06),
		FUR,
		torso.CFrame * CFrame.new(0, 0, front - 0.02)
	)
	stripe.Material = Enum.Material.Sand
	local hem = part(folder, "FurHem", Vector3.new(s.X + 0.26, 0.24, s.Z + 0.26), FUR, hemAt)
	hem.Material = Enum.Material.Sand
	local beltAt = torso.CFrame * CFrame.new(0, -s.Y / 2 + 0.18, 0)
	part(folder, "Belt", Vector3.new(s.X + 0.18, 0.28, s.Z + 0.18), BLACK, beltAt)
	shine(
		part(folder, "Buckle", Vector3.new(0.42, 0.34, 0.06), GOLD, beltAt * CFrame.new(0, 0, -(s.Z + 0.18) / 2 - 0.03)),
		0.3
	)
	part(
		folder,
		"BuckleHole",
		Vector3.new(0.24, 0.18, 0.04),
		BLACK,
		beltAt * CFrame.new(0, 0, -(s.Z + 0.18) / 2 - 0.05)
	)
	local collar = part(
		folder,
		"FurCollar",
		Vector3.new(s.X * 0.62, 0.2, s.Z + 0.2),
		FUR,
		torso.CFrame * CFrame.new(0, s.Y / 2 + 0.02, 0)
	)
	collar.Material = Enum.Material.Sand
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and not p:FindFirstChildOfClass("Weld") then
			weldTo(p, if p == hem and hips and hips:IsA("BasePart") then hips else torso)
		end
	end
	return true
end

---------------------------------------------------------------------------
-- 등 선물 (망토): 어깨에서 무릎까지, 아래로 갈수록 넓어지고 살짝 뒤로 펄럭인 모양
---------------------------------------------------------------------------
local CAPES = {
	HeroCape = { color = Color3.fromRGB(220, 35, 45), trim = GOLD, clasp = GOLD },
	RoyalCape = { color = Color3.fromRGB(110, 50, 170), trim = WHITE, clasp = GOLD },
}

-- 망토는 위에서 아래로 여러 조각(CapeSeg1..N)을 이어 붙인다. 각 조각은 몸통에 Weld로 붙어 있고,
-- 각 화면의 RewardPoseController가 달리는 빠르기에 맞춰 조각마다 각도를 조금씩 더 젖히고 물결치게
-- Weld.C0을 바꿔서 펄럭인다. 서버는 가만히 선 모양(살짝 뒤로 벌어진 모양)으로 만든다.
RewardGear.CAPE_SEGMENTS = 5
RewardGear.CAPE_REST_ANGLE = 6 -- 가만히 있을 때 조각마다 더 젖히는 각도

-- 몸통 기준 망토 조각 자리 목록. angles[i]: i번째 조각이 위 조각보다 더 젖힌 각도(도)
function RewardGear.capeFrames(hinge: CFrame, segLength: number, angles: { number }): { CFrame }
	local frames = {}
	local cf = hinge
	for i = 1, #angles do
		cf = cf * CFrame.Angles(math.rad(-angles[i]), 0, 0) -- 아래쪽이 등 뒤(+Z)로
		table.insert(frames, cf * CFrame.new(0, -segLength / 2, 0))
		cf = cf * CFrame.new(0, -segLength, 0)
	end
	return frames
end

local function addCape(folder: Model, torso: BasePart, style)
	local s = torso.Size
	local n = RewardGear.CAPE_SEGMENTS
	local length = s.Y * 2.1
	local segLength = length / n
	-- 몸통 기준 경첩: 윗등 (+Z가 등 쪽)
	local hinge = CFrame.new(0, s.Y * 0.45, s.Z / 2 + 0.06)
	local angles = {}
	for i = 1, n do
		angles[i] = if i == 1 then RewardGear.CAPE_REST_ANGLE + 2 else RewardGear.CAPE_REST_ANGLE * 0.4
	end
	local frames = RewardGear.capeFrames(hinge, segLength, angles)
	for i, frame in frames do
		-- 아래로 갈수록 넓어진다. 조각끼리 조금 겹쳐서 틈이 안 보이게
		local width = s.X * (0.88 + 0.24 * (i - 1) / math.max(n - 1, 1))
		local color = if i == n then style.trim else style.color
		local seg =
			part(folder, "CapeSeg" .. i, Vector3.new(width, segLength * 1.12, 0.08), style.color, torso.CFrame * frame)
		if i == n then
			-- 맨 아래 조각 끝에 장식 띠
			local hem = part(
				folder,
				"CapeHem",
				Vector3.new(width * 1.02, segLength * 0.22, 0.1),
				color,
				torso.CFrame * frame * CFrame.new(0, -segLength * 0.45, 0)
			)
			local weld = Instance.new("Weld")
			weld.Name = "HemWeld"
			weld.Part0 = seg
			weld.Part1 = hem
			weld.C0 = CFrame.new(0, -segLength * 0.45, 0)
			weld.Parent = hem
		end
	end
	folder:SetAttribute("Cape", true)
	folder:SetAttribute("CapeHinge", hinge)
	folder:SetAttribute("CapeSegLength", segLength)
	folder:SetAttribute("CapeSegments", n)
	part(
		folder,
		"CapeCollar",
		Vector3.new(s.X * 0.95, s.Y * 0.16, s.Z + 0.25),
		style.trim,
		torso.CFrame * CFrame.new(0, s.Y * 0.47, 0.05),
		"Ellipsoid"
	)
	-- 가슴 앞 금색 단추 두 개
	for _, side in { -1, 1 } do
		shine(
			part(
				folder,
				"Clasp",
				Vector3.new(s.Y * 0.14, s.Y * 0.14, s.Y * 0.14),
				style.clasp,
				torso.CFrame * CFrame.new(side * s.X * 0.26, s.Y * 0.36, -s.Z / 2 - 0.05),
				"Ball"
			),
			0.3
		)
	end
end

---------------------------------------------------------------------------
-- 손 선물
---------------------------------------------------------------------------

-- 손 선물을 쥔 자리: 오른손 주먹에 꽂아 손과 함께 움직인다 (뛸 때 팔을 따라 흔들린다).
-- 막대는 팔 방향(손의 위쪽)에서 앞으로 GRIP_TILT도 기울인다.
--   * 팔이 늘어져 있으면 앞으로 비스듬히, 팔을 앞으로 흔들면 똑바로 서고, 뒤로 흔들면 앞으로 눕는다.
--     어깨 쪽으로는 가지 않는다.
--   (2026-12-21 기록: 팔과 나란히 세웠더니 어깨까지 올라감 → 몸통에 고정했더니 손에 쥔 것 같지 않음
--    → 팔을 든 자세로 고정했더니 바지 주머니쯤에 붙어 보임. 사용자는 손에 쥐고 흔들리기를 원함)
--   * R6 대체 모델: 팔 아래끝.
-- 돌려주는 값: 쥔 자리, 손 파트
RewardGear.HOLD_ATTRIBUTE = "HoldPose" -- 손 선물을 든 캐릭터 표시 (바람개비 돌리기 등)
RewardGear.GRIP_TILT = 50
local function gripFrame(model: Model): (CFrame?, BasePart?)
	local tilt = CFrame.Angles(math.rad(-RewardGear.GRIP_TILT), 0, 0)
	local hand = model:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		return hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.15, 0) * tilt, hand
	end
	local arm = model:FindFirstChild("Right Arm")
	if arm and arm:IsA("BasePart") then
		return arm.CFrame * CFrame.new(0, -arm.Size.Y * 0.42, 0) * tilt, arm
	end
	return nil, nil
end

local function stick(folder: Model, grip: CFrame, length: number): CFrame
	part(
		folder,
		"Stick",
		Vector3.new(length, 0.12, 0.12),
		Color3.fromRGB(245, 240, 225),
		grip * CFrame.new(0, length / 2 - 0.2, 0) * UPRIGHT,
		"Cylinder"
	)
	return grip * CFrame.new(0, length - 0.2, 0) -- 막대 끝
end

local HELD = {}

-- 왕사탕: 막대 + 빨강·하양·노랑이 번갈아 겹친 납작한 원 (소용돌이처럼 보이게)
function HELD.Lollipop(folder: Model, grip: CFrame)
	local tip = stick(folder, grip, 1.3)
	local center = tip * CFrame.new(0, 0.6, 0)
	local rings = {
		{ 1.3, Color3.fromRGB(235, 50, 70) },
		{ 1.02, WHITE },
		{ 0.78, Color3.fromRGB(255, 190, 40) },
		{ 0.54, Color3.fromRGB(235, 50, 70) },
		{ 0.3, WHITE },
	}
	for i, ring in rings do
		local p = part(
			folder,
			"Candy",
			Vector3.new(0.16 + i * 0.02, ring[1], ring[1]),
			ring[2],
			center * CFrame.new(ring[1] * 0.04 * i, 0, 0) * FACING,
			"Cylinder"
		)
		shine(p, 0.1)
	end
end

-- 바람개비: 막대 끝 축에 알록달록 날개 4장. 축(Hub)은 손에, 날개는 축에 붙는다.
-- 각 화면의 RewardPoseController가 축의 Weld.C0을 돌려서 바람개비가 돈다 (뛰면 빨리)
RewardGear.PINWHEEL_COLORS = {
	Color3.fromRGB(240, 70, 80),
	Color3.fromRGB(255, 200, 50),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(110, 210, 110),
}
function HELD.Pinwheel(folder: Model, grip: CFrame)
	local tip = stick(folder, grip, 1.5)
	-- 축은 막대 끝 앞쪽(-Z)에, 날개 면은 앞을 본다 (축의 Z가 회전축)
	local hubFrame = tip * CFrame.new(0, 0.1, -0.1)
	local hub = part(folder, "Hub", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(250, 250, 250), hubFrame, "Ball")
	local blade = 0.95
	for i = 1, 4 do
		-- 날개: 축에서 바깥으로 뻗은 삼각형 느낌 (작은 사각 두 장을 엇갈려 겹침)
		local around = hubFrame * CFrame.Angles(0, 0, math.rad(90 * (i - 1)))
		local color = RewardGear.PINWHEEL_COLORS[i]
		for k, info in { { blade, 0.6, 0 }, { blade * 0.7, 0.4, 0.02 } } do
			local p = part(
				folder,
				"Blade",
				Vector3.new(info[2], info[1], 0.04),
				if k == 1 then color else color:Lerp(WHITE, 0.3),
				around * CFrame.new(info[2] * 0.5, info[1] * 0.5, -0.03 - info[3]) * CFrame.Angles(0, 0, math.rad(-12))
			)
			local weld = Instance.new("Weld")
			weld.Name = "BladeWeld"
			weld.Part0 = hub
			weld.Part1 = p
			weld.C0 = hubFrame:ToObjectSpace(p.CFrame)
			weld.Parent = p
		end
	end
	folder:SetAttribute("Spinner", true)
end

-- 솜사탕: 막대 + 뭉게뭉게 분홍 구름
function HELD.CottonCandy(folder: Model, grip: CFrame)
	local tip = stick(folder, grip, 1.2)
	local pink = Color3.fromRGB(255, 160, 210)
	local puffs = {
		{ Vector3.new(0, 0.55, 0), 1.25 },
		{ Vector3.new(0.38, 0.85, 0.12), 0.95 },
		{ Vector3.new(-0.36, 0.9, -0.1), 0.95 },
		{ Vector3.new(0.05, 1.2, 0.05), 0.9 },
		{ Vector3.new(0.1, 0.5, -0.4), 0.8 },
		{ Vector3.new(-0.15, 0.45, 0.4), 0.8 },
	}
	for i, puff in puffs do
		local p = part(
			folder,
			"Fluff",
			Vector3.new(puff[2], puff[2], puff[2]),
			if i % 2 == 0 then pink else pink:Lerp(WHITE, 0.25),
			tip * CFrame.new(puff[1]),
			"Ball"
		)
		-- Fabric 재질은 게임에서 거의 검게 보였다 (2026-12-21). 매끈한 재질로
		p.Material = Enum.Material.SmoothPlastic
	end
end

-- 헬륨 풍선: 손에 쥔 줄 + 떠 있는 풍선.
-- 풍선은 몸에 붙이지 않고, 몸통(HumanoidRootPart) 오른쪽 위 지점을 AlignPosition으로 부드럽게 따라간다.
-- 줄(RopeConstraint)이 손과 풍선을 잇는다. 풍선은 거의 무게가 없어 몸을 끌지 않는다.
RewardGear.BALLOON_OFFSET = Vector3.new(1.6, 4.2, 0.6) -- 몸통 기준 풍선이 떠 있을 자리
RewardGear.BALLOON_ROPE = 5.4
function HELD.Balloon(folder: Model, grip: CFrame, model: Model, hand: BasePart, color: Color3)
	local root = model:FindFirstChild("HumanoidRootPart")
	-- 손에 쥔 작은 매듭 (손에 붙임, 줄의 시작점)
	local knot = part(folder, "Grip", Vector3.new(0.18, 0.18, 0.18), WHITE, grip, "Ball")
	PicnicGear.weldAll(folder, hand)
	local gripAttachment = Instance.new("Attachment")
	gripAttachment.Name = "RopeStart"
	gripAttachment.Parent = knot

	local start = if root and root:IsA("BasePart")
		then root.CFrame * CFrame.new(RewardGear.BALLOON_OFFSET)
		else grip * CFrame.new(0, RewardGear.BALLOON_ROPE - 1, 0)
	local balloon = part(folder, "Balloon", Vector3.new(1.5, 1.8, 1.5), color, CFrame.new(start.Position), "Ellipsoid")
	shine(balloon, 0.15)
	-- 아주 가벼운 재질: 따라가는 힘을 조금만 써도 되고 몸을 거의 끌지 않는다
	balloon.Massless = false
	balloon.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0, 0, 1, 1)
	local tie =
		part(folder, "Tie", Vector3.new(0.3, 0.25, 0.3), color, balloon.CFrame * CFrame.new(0, -0.95, 0), "Ball")
	local tieWeld = Instance.new("Weld")
	tieWeld.Part0 = balloon
	tieWeld.Part1 = tie
	tieWeld.C0 = CFrame.new(0, -0.95, 0)
	tieWeld.Parent = tie
	-- 반짝 하이라이트
	local glint = part(
		folder,
		"Glint",
		Vector3.new(0.3, 0.45, 0.15),
		WHITE,
		balloon.CFrame * CFrame.new(-0.4, 0.4, -0.62),
		"Ellipsoid"
	)
	local glintWeld = Instance.new("Weld")
	glintWeld.Part0 = balloon
	glintWeld.Part1 = glint
	glintWeld.C0 = CFrame.new(-0.4, 0.4, -0.62)
	glintWeld.Parent = glint

	local bottom = Instance.new("Attachment")
	bottom.Name = "RopeEnd"
	bottom.Position = Vector3.new(0, -1.05, 0)
	bottom.Parent = balloon

	-- 물리 제약은 시뮬레이터 등에서 없을 수 있어서 pcall
	pcall(function()
		local rope = Instance.new("RopeConstraint")
		rope.Name = "String"
		rope.Attachment0 = gripAttachment
		rope.Attachment1 = bottom
		rope.Length = RewardGear.BALLOON_ROPE
		rope.Visible = true
		rope.Thickness = 0.04
		rope.Color = BrickColor.new("Institutional white")
		rope.Parent = balloon
	end)
	if root and root:IsA("BasePart") then
		pcall(function()
			local target = Instance.new("Attachment")
			target.Name = "BalloonTarget"
			target.Position = RewardGear.BALLOON_OFFSET
			target.Parent = root
			local center = Instance.new("Attachment")
			center.Name = "BalloonCenter"
			center.Parent = balloon
			local follow = Instance.new("AlignPosition")
			follow.Name = "Float"
			follow.Attachment0 = center
			follow.Attachment1 = target
			follow.MaxForce = 60
			follow.Responsiveness = 12
			follow.ReactionForceEnabled = false
			follow.Parent = balloon
			local upright = Instance.new("AlignOrientation")
			upright.Name = "Upright"
			upright.Mode = Enum.OrientationAlignmentMode.OneAttachment
			upright.Attachment0 = center
			upright.CFrame = CFrame.new()
			upright.MaxTorque = 50
			upright.Responsiveness = 8
			upright.Parent = balloon
		end)
	end
end

---------------------------------------------------------------------------
-- 입히기·벗기기
---------------------------------------------------------------------------

function RewardGear.clear(model: Model)
	for _, name in { RewardGear.LOOK_NAME, RewardGear.HELD_NAME } do
		local old = model:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	model:SetAttribute(RewardGear.HOLD_ATTRIBUTE, nil)
	local details = model:FindFirstChild("UniformDetails")
	if details then
		for _, d in details:GetDescendants() do
			local was = d:GetAttribute(SUIT_HIDDEN)
			if d:IsA("BasePart") and was ~= nil then
				d.Transparency = was
				d:SetAttribute(SUIT_HIDDEN, nil)
			end
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local target = root and root:FindFirstChild("BalloonTarget")
	if target then
		target:Destroy()
	end
end

-- 머리·등 선물 (특별 쪽지). lift: 높이 솟은 머리카락 위로 올릴 높이
function RewardGear.addLook(model: Model, itemId: string, lift: number?): Model?
	local folder = Instance.new("Model")
	folder.Name = RewardGear.LOOK_NAME
	folder:SetAttribute("Item", itemId)
	if HATS[itemId] then
		local top, h, cw, head = headFrame(model, lift or 0)
		if not top or not head then
			return nil
		end
		local kinder = model:FindFirstChild("KinderHat")
		if kinder then
			kinder:Destroy() -- 노란 유치원 모자 대신 쓴다
		end
		HATS[itemId](folder, top, h, cw, head)
		PicnicGear.weldAll(folder, head)
	elseif itemId == "SantaSuit" then
		-- 모자 먼저 (노란 모자 대신), 그다음 옷 조각. 모자 조각은 머리에, 옷 조각은 각 부위에 붙는다
		local top, h, cw, head = headFrame(model, lift or 0)
		if not top or not head then
			return nil
		end
		local hat = Instance.new("Model")
		hat.Name = "SantaSuitHat"
		HATS.SantaHat(hat, top, h, cw)
		PicnicGear.weldAll(hat, head)
		if not addSantaSuit(folder, model) then
			hat:Destroy()
			return nil
		end
		local kinder = model:FindFirstChild("KinderHat")
		if kinder then
			kinder:Destroy()
		end
		local bag = model:FindFirstChild(PicnicGear.BAG_NAME)
		if bag and bag:IsA("Model") then
			bag:Destroy()
		end
		hat.Parent = folder
		-- 원복 카라·곰돌이 패치가 윗옷 밖으로 비치지 않게 잠시 숨긴다 (벗을 때 clear가 되돌린다)
		local details = model:FindFirstChild("UniformDetails")
		if details then
			for _, d in details:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then
					d:SetAttribute(SUIT_HIDDEN, d.Transparency)
					d.Transparency = 1
				end
			end
		end
	elseif CAPES[itemId] then
		local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
		if not (torso and torso:IsA("BasePart")) then
			return nil
		end
		local bag = model:FindFirstChild(PicnicGear.BAG_NAME)
		if bag and bag:IsA("Model") then
			bag:Destroy() -- 가방 대신 망토
		end
		addCape(folder, torso, CAPES[itemId])
		PicnicGear.weldAll(folder, torso)
	else
		return nil
	end
	folder.Parent = model
	return folder
end

-- 손 선물 (황금 쪽지). color: 풍선 색 (없으면 무작위)
function RewardGear.addHeld(model: Model, itemId: string, color: Color3?): Model?
	local grip, hand = gripFrame(model)
	if not grip or not hand then
		return nil
	end
	local folder = Instance.new("Model")
	folder.Name = RewardGear.HELD_NAME
	folder:SetAttribute("Item", itemId)
	if itemId == "Balloon" then
		local c = color or RewardGear.BALLOON_COLORS[math.random(1, #RewardGear.BALLOON_COLORS)]
		HELD.Balloon(folder, grip, model, hand, c)
	elseif HELD[itemId] then
		HELD[itemId](folder, grip)
		PicnicGear.weldAll(folder, hand)
	else
		return nil
	end
	folder.Parent = model
	model:SetAttribute(RewardGear.HOLD_ATTRIBUTE, true)
	return folder
end

-- 선물 묶음 { look = id?, held = id? }을 입힌다. 이미 입은 선물은 먼저 벗긴다
function RewardGear.apply(model: Model, items: { look: string?, held: string? }, lift: number?)
	RewardGear.clear(model)
	if items.look then
		RewardGear.addLook(model, items.look, lift)
	end
	if items.held then
		RewardGear.addHeld(model, items.held)
	end
end

-- 쪽지 그림용: 선물 모양만 따로 만든다 (몸 없이). 화면 속 작은 3D 창(ViewportFrame)에 넣는다.
-- 손 선물은 막대가 똑바로 서게, 망토는 뒤에서 보게(backView) 돌려 준다.
-- 돌려주는 값: 모델, 뒤에서 볼지
function RewardGear.preview(itemId: string): (Model?, boolean)
	local dummy = Instance.new("Model")
	local function body(name: string, size: Vector3, cframe: CFrame)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cframe
		p.Transparency = 1
		p.Parent = dummy
		return p
	end
	body("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.6, 0))
	body("UpperTorso", Vector3.new(2, 1.6, 1), CFrame.new(0, 0, 0))
	-- 팔꿈치를 굽혀 든 자세의 손 (손바닥 쪽이 위) → 손 선물 막대가 똑바로 선다
	body(
		"RightHand",
		Vector3.new(0.6, 0.4, 0.6),
		CFrame.new(0, -1.5, 0) * CFrame.Angles(math.rad(RewardGear.GRIP_TILT), 0, 0)
	)
	if itemId == "SantaSuit" then
		-- 옷 한 벌은 팔다리까지 있는 몸에 입혀 보여 준다 (몸은 투명)
		body("LowerTorso", Vector3.new(2, 0.4, 1), CFrame.new(0, -1, 0))
		for _, side in { -1, 1 } do
			local name = if side < 0 then "Left" else "Right"
			body(name .. "UpperArm", Vector3.new(0.9, 1.1, 0.9), CFrame.new(side * 1.45, 0.25, 0))
			body(name .. "LowerArm", Vector3.new(0.85, 0.8, 0.85), CFrame.new(side * 1.45, -0.7, 0))
			body(name .. "UpperLeg", Vector3.new(0.95, 1.1, 0.95), CFrame.new(side * 0.5, -1.75, 0))
			body(name .. "LowerLeg", Vector3.new(0.9, 0.9, 0.9), CFrame.new(side * 0.5, -2.75, 0))
			body(name .. "Foot", Vector3.new(0.95, 0.3, 1.1), CFrame.new(side * 0.5, -3.35, -0.05))
		end
		local hand = dummy:FindFirstChild("RightHand") :: BasePart
		hand.CFrame = CFrame.new(1.45, -1.3, 0)
		body("LeftHand", Vector3.new(0.6, 0.4, 0.6), CFrame.new(-1.45, -1.3, 0))
	end
	local folder = if HATS[itemId]
			or CAPES[itemId]
			or itemId == "SantaSuit"
		then RewardGear.addLook(dummy, itemId)
		else RewardGear.addHeld(dummy, itemId, RewardGear.BALLOON_COLORS[1])
	if not folder then
		dummy:Destroy()
		return nil, false
	end
	folder.Parent = nil
	dummy:Destroy()
	-- 몸에 붙이던 연결과 물리 제약은 필요 없다
	for _, d in folder:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Attachment") then
			d:Destroy()
		end
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return folder, CAPES[itemId] ~= nil
end

-- 파트들을 감싸는 상자 (가운데, 가장 긴 변). GetBoundingBox 없이 계산한다
function RewardGear.bounds(model: Instance): (Vector3, number)
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local r = d.Size.Magnitude / 2
			local c = d.CFrame.Position
			minV = Vector3.new(math.min(minV.X, c.X - r), math.min(minV.Y, c.Y - r), math.min(minV.Z, c.Z - r))
			maxV = Vector3.new(math.max(maxV.X, c.X + r), math.max(maxV.Y, c.Y + r), math.max(maxV.Z, c.Z + r))
		end
	end
	if minV.X == math.huge then
		return Vector3.zero, 1
	end
	local size = maxV - minV
	return (minV + maxV) / 2, math.max(size.X, size.Y, size.Z)
end

-- 시상식 등에서 쓸 이름 목록 (테스트용)
function RewardGear.knows(itemId: string): boolean
	return HATS[itemId] ~= nil or CAPES[itemId] ~= nil or HELD[itemId] ~= nil or itemId == "SantaSuit"
end

return RewardGear
