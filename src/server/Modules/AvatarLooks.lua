-- AvatarLooks: 봇과 NPC가 "진짜 Roblox 플레이어"처럼 보이게 하는 외모 목록 (순수 데이터 + 고르기)
--
--   * 모두 Roblox가 만든 무료 아이템 ID (Man 몸, 기본 얼굴, 클래식 머리카락)
--   * 아이템 하나가 Studio에서 안 불러와지면 CharacterRig가 그 부분만 빼고 다시 만든다 (attempts)
--   * 바꾸고 싶으면: 카탈로그 주소(roblox.com/catalog/<숫자>/...)의 숫자를 아래 목록에 넣으면 된다
--   * 이 모듈은 Roblox 서비스를 쓰지 않는다 (Lune 단위 테스트 대상)

local AvatarLooks = {}

-- 몸 (머리·몸통·팔·다리 메시 + 얼굴). Man은 게임에서 잘 나오는 것을 확인함
AvatarLooks.BODIES = {
	Man = {
		Head = 86498048,
		Torso = 86500008,
		LeftArm = 86500036,
		RightArm = 86500054,
		LeftLeg = 86500064,
		RightLeg = 86500078,
		Face = 86487700,
	},
}
-- Woman 몸은 아이템 번호를 확인할 수 없었고, 게임에서 머리가 빠진 봇이 나와서 뺐다 (2026-12-20)
AvatarLooks.BODY_ORDER = { "Man" }

-- 클래식 머리카락 (Roblox 무료)
AvatarLooks.HAIR = {
	63690008, -- Pal Hair
	62234425, -- Brown Hair
	376548738, -- Brown Charmer Hair
	376524487, -- Blonde Spiked Hair
	376526888, -- Straight Blonde Hair
	376527350, -- Black Ponytail
	451220849, -- Lavender Updo
	451221329, -- True Blue Hair
	1103003368, -- Orange Beanie with Black Hair
	2956239660, -- Belle of Belfast Long Red Hair
}

-- 긴 머리·묶은 머리 → 여자아이로 보고 원복 치마를 입힌다
AvatarLooks.GIRL_HAIR = {
	[376526888] = true, -- Straight Blonde Hair
	[376527350] = true, -- Black Ponytail
	[451220849] = true, -- Lavender Updo
	[2956239660] = true, -- Belle of Belfast Long Red Hair
}

-- 옷 색 (셔츠 = 몸통·팔 윗부분 색, 바지 = 다리 색)
AvatarLooks.SHIRT_COLORS = {
	Color3.fromRGB(240, 120, 120),
	Color3.fromRGB(120, 180, 240),
	Color3.fromRGB(250, 200, 90),
	Color3.fromRGB(140, 210, 140),
	Color3.fromRGB(200, 150, 230),
	Color3.fromRGB(250, 160, 200),
	Color3.fromRGB(245, 245, 245),
	Color3.fromRGB(60, 60, 70),
}
AvatarLooks.PANTS_COLORS = {
	Color3.fromRGB(70, 80, 110),
	Color3.fromRGB(40, 40, 45),
	Color3.fromRGB(150, 120, 90),
	Color3.fromRGB(90, 110, 160),
	Color3.fromRGB(110, 110, 110),
}
AvatarLooks.SKIN_COLORS = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 96),
	Color3.fromRGB(141, 85, 54),
}

-- 키·몸집 차이 (사람마다 조금씩 다르게)
AvatarLooks.HEIGHT_RANGE = { 0.92, 1.05 }
AvatarLooks.WIDTH_RANGE = { 0.92, 1.03 }

export type Look = {
	body: string?, -- BODIES의 키 (nil이면 기본 블록 몸)
	hair: number?, -- 머리카락 아이템 ID
	girl: boolean, -- 여자아이 (치마)
	skin: Color3,
	shirt: Color3,
	pants: Color3,
	height: number,
	width: number,
}

type Rng = { next: () -> number } -- 0 이상 1 미만

local function pick<T>(list: { T }, rng: Rng): T
	return list[math.floor(rng.next() * #list) + 1]
end

local function between(range: { number }, rng: Rng): number
	return range[1] + (range[2] - range[1]) * rng.next()
end

-- 무작위 외모 하나. override로 일부(피부·셔츠·바지·몸·머리·girl)를 정해 줄 수 있다
function AvatarLooks.pick(rng: Rng, override: { [string]: any }?): Look
	local o = override or {}
	local hair = o.hair or pick(AvatarLooks.HAIR, rng)
	local look: Look = {
		body = o.body or pick(AvatarLooks.BODY_ORDER, rng),
		hair = hair,
		girl = if o.girl ~= nil then o.girl else AvatarLooks.GIRL_HAIR[hair] == true,
		skin = o.skin or pick(AvatarLooks.SKIN_COLORS, rng),
		shirt = o.shirt or pick(AvatarLooks.SHIRT_COLORS, rng),
		pants = o.pants or pick(AvatarLooks.PANTS_COLORS, rng),
		height = o.height or between(AvatarLooks.HEIGHT_RANGE, rng),
		width = o.width or between(AvatarLooks.WIDTH_RANGE, rng),
	}
	return look
end

-- 아이템이 안 불러와질 때를 대비해, 점점 단순해지는 순서로 시도할 외모 목록
--   1) 전부  2) 머리카락 빼고  3) 몸 메시 빼고(머리카락은 유지)  4) 색만
function AvatarLooks.attempts(look: Look): { Look }
	local list = { look }
	local function variant(changes)
		local v = table.clone(look)
		for k, value in changes do
			v[k] = if value == false then nil else value
		end
		table.insert(list, v)
	end
	if look.hair then
		variant({ hair = false })
	end
	if look.body then
		variant({ body = false })
	end
	if look.hair or look.body then
		variant({ hair = false, body = false })
	end
	return list
end

-- HumanoidDescription에 넣을 값 (속성 이름 → 값). 순수 테이블이라 테스트할 수 있다
function AvatarLooks.descriptionFields(look: Look): { [string]: any }
	local fields: { [string]: any } = {
		HeadColor = look.skin,
		LeftArmColor = look.skin,
		RightArmColor = look.skin,
		TorsoColor = look.shirt,
		LeftLegColor = look.pants,
		RightLegColor = look.pants,
		HeightScale = look.height,
		WidthScale = look.width,
		DepthScale = look.width,
		HeadScale = 1,
	}
	local body = look.body and AvatarLooks.BODIES[look.body]
	if body then
		for part, id in body do
			fields[part] = id
		end
	end
	if look.hair then
		fields.HairAccessory = tostring(look.hair)
	end
	return fields
end

return AvatarLooks
