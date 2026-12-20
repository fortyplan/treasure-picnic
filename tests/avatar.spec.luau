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
		local look = AvatarLooks.pick(randomRng(), { shirt = shirt, body = "Woman" })
		T.eq(look.shirt, shirt, "셔츠")
		T.eq(look.body, "Woman", "몸")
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
