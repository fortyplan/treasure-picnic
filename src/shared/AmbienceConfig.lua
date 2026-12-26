--!strict
-- AmbienceConfig: 장소별 배경 소리 (기획서 4.11절)
-- 모두 Roblox 공식 무료 소리(Pro Sound Effects, APM)다. 원본 크기가 제각각이라 volume은 실제 파일 크기를 재서 비슷하게 들리도록 맞췄다.
-- 장소마다 소리를 여러 겹 겹친다. AmbienceController가 화면(클라이언트)에서만 재생한다.
--   loop 소리: 계속 반복 (파도, 놀이공원 웅성거림)
--   every가 있는 소리: every.Min~every.Max초마다 한 번씩 (갈매기). 높낮이를 조금씩 바꿔 똑같이 들리지 않게 한다
--   lowCut: 녹음에 섞인 멀리 있는 차 소리 같은 낮은 웅웅거림을 깎는다
--   time = "Day": 낮과 노을에만 / "Night": 밤에만 / 없으면 항상

export type Layer = {
	name: string,
	id: string,
	volume: number,
	speed: number?,
	every: NumberRange?,
	time: string?,
	lowCut: boolean?,
}

local AmbienceConfig = {}

AmbienceConfig.FADE_SECONDS = 1.5 -- 장소가 바뀔 때 서서히 바뀌는 시간

AmbienceConfig.PLACES = {
	-- 대기실(유치원 놀이터): 멀리서 아이들 노는 소리 + 새소리
	Lobby = {
		{ name = "Kids", id = "rbxassetid://9114295857", volume = 1.8, lowCut = true },
		{ name = "Birds", id = "rbxassetid://9112835068", volume = 2.5, lowCut = true, time = "Day" },
		{ name = "Crickets", id = "rbxassetid://9112764891", volume = 0.35, time = "Night" },
	},
	-- 소풍 공원: 나뭇잎 스치는 바람 + 낮에는 새, 밤에는 풀벌레
	PicnicPark = {
		{ name = "Leaves", id = "rbxassetid://9116258282", volume = 1.5 },
		{ name = "Birds", id = "rbxassetid://9112835068", volume = 4, lowCut = true, time = "Day" },
		{ name = "Crickets", id = "rbxassetid://9112764891", volume = 0.5, time = "Night" },
	},
	-- 햇살 해변: 파도 + 가끔 갈매기 (밤에는 파도만)
	SunnyBeach = {
		{ name = "Waves", id = "rbxassetid://9119677305", volume = 0.25 },
		{
			name = "Gull1",
			id = "rbxassetid://9118858279",
			volume = 0.9,
			every = NumberRange.new(14, 26),
			time = "Day",
		},
		{
			name = "Gull2",
			id = "rbxassetid://9118858259",
			volume = 0.7,
			every = NumberRange.new(19, 37),
			time = "Day",
		},
	},
	-- 꿈나라 놀이공원: 회전목마 오르간 왈츠 + 아이들 노는 소리
	DreamLand = {
		{ name = "CarouselWaltz", id = "rbxassetid://9046170527", volume = 0.08 },
		{ name = "Kids", id = "rbxassetid://9114295857", volume = 2.2, lowCut = true },
	},
	-- 과자 나라: 살금살금 반짝이는 동화풍 음악 (APM "Tiny Twinkle Toes")
	SweetsLand = {
		{ name = "TwinkleToes", id = "rbxassetid://9046598509", volume = 0.1 },
	},
	-- 밀림 유적지: 밀림 새소리, 밤에는 풀벌레. 폭포 소리는 폭포 자리에서만 들린다 (JungleBuilder)
	JungleRuins = {
		{ name = "JungleBirds", id = "rbxassetid://9112803829", volume = 0.8, time = "Day" },
		{ name = "Leaves", id = "rbxassetid://9116258282", volume = 1.2 },
		{ name = "Crickets", id = "rbxassetid://9112764891", volume = 0.6, time = "Night" },
	},
} :: { [string]: { Layer } }

-- 지금 들려야 할 장소. 시상식·결과 화면에서는 배경 소리를 끈다 (박수와 환호성이 잘 들리게)
function AmbienceConfig.placeFor(state: string, inRound: boolean, mapId: string?): string?
	if not inRound or state == "Waiting" or state == "Preparing" or state == "Intermission" then
		return "Lobby"
	end
	if state == "Results" then
		return nil
	end
	return mapId
end

function AmbienceConfig.plays(layer: Layer, timeOfDay: string?): boolean
	if layer.time == nil then
		return true
	end
	return (layer.time == "Night") == (timeOfDay == "Night")
end

return AmbienceConfig
