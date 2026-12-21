--!strict
-- AudioConfig: 효과음 목록
-- 지금은 Roblox에 기본으로 들어 있는 소리(rbxasset://)를 임시로 쓴다.
-- 도구상자(Toolbox) > Audio에서 마음에 드는 소리를 찾아 "rbxassetid://숫자"로 바꾸면 된다.
-- speed로 같은 소리도 높낮이를 다르게 해서 종류를 구분한다.

export type SoundInfo = { id: string, volume: number?, speed: number? }

local PING = "rbxasset://sounds/electronicpingshort.wav"
local CLICK = "rbxasset://sounds/clickfast.wav"
local SWOOSH = "rbxasset://sounds/swoosh.wav"

local AudioConfig: { [string]: SoundInfo } = {
	Chime = { id = PING, volume = 0.25, speed = 1.6 }, -- 보물이 매우 가까울 때 작은 종소리
	CollectNormal = { id = PING, volume = 0.5, speed = 1.2 },
	CollectGolden = { id = PING, volume = 0.6, speed = 0.9 },
	CollectSpecial = { id = PING, volume = 0.8, speed = 0.7 },
	CollectEvent = { id = PING, volume = 0.6, speed = 1.45 },
	CollectDud = { id = PING, volume = 0.55, speed = 0.45 }, -- 꽝 쪽지: 낮고 김빠지는 "뿌웅" (재미있는 소리로 바꾸기 좋은 1순위)
	SearchRustle = { id = SWOOSH, volume = 0.35, speed = 1.7 }, -- 바위·덤불·상자를 뒤지는 소리
	SearchEmpty = { id = CLICK, volume = 0.5, speed = 0.55 }, -- 뒤졌는데 아무것도 없을 때 "툭"
	NpcHint = { id = CLICK, volume = 0.45, speed = 1.4 }, -- NPC가 힌트를 말해 줄 때
	FinalEvent = { id = SWOOSH, volume = 0.7, speed = 0.8 },
	Tick = { id = CLICK, volume = 0.5, speed = 1 },
	Go = { id = SWOOSH, volume = 0.7, speed = 1.2 },
	End = { id = SWOOSH, volume = 0.6, speed = 0.7 },
	Podium = { id = PING, volume = 0.8, speed = 0.8 }, -- 시상식 시작 (팡파르 소리로 바꾸기 좋음)
	-- 특별 쪽지 발견 장면 (6.6절). 슬로우모션 느낌이 나게 낮고 느리게
	MomentStart = { id = SWOOSH, volume = 0.6, speed = 0.55 },
	MomentGrab = { id = CLICK, volume = 0.5, speed = 0.7 },
	MomentReveal = { id = PING, volume = 0.8, speed = 0.55 },
	MomentGasp = { id = PING, volume = 0.7, speed = 1.35 }, -- "깜짝!" (놀라는 효과음으로 바꾸기 좋음)
}

return AudioConfig
