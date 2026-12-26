-- 장소별 배경 소리 (기획서 4.11절)

T.describe("배경 소리", function()
	local AmbienceConfig = T.load("src/shared/AmbienceConfig")
	local AudioConfig = T.load("src/shared/AudioConfig")

	T.it("대기실과 모든 맵에 낮·밤 배경 소리가 있다", function()
		for _, place in { "Lobby", "PicnicPark", "SunnyBeach", "DreamLand", "SweetsLand", "JungleRuins" } do
			local layers = AmbienceConfig.PLACES[place]
			T.ok(layers ~= nil, place)
			for _, timeOfDay in { "Day", "Sunset", "Night" } do
				local count = 0
				for _, layer in layers do
					if AmbienceConfig.plays(layer, timeOfDay) then
						count += 1
					end
				end
				T.ok(count > 0, place .. " " .. timeOfDay)
			end
		end
	end)
	T.it("소리 ID 모양이 맞다", function()
		for place, layers in AmbienceConfig.PLACES do
			for _, layer in layers do
				T.ok(string.match(layer.id, "^rbxassetid://%d+$") ~= nil, place .. " " .. layer.name)
			end
		end
		for name, info in AudioConfig do
			T.ok(string.match(info.id, "^rbxasset") ~= nil, name)
		end
	end)
	T.it("상황에 맞는 장소를 고른다", function()
		T.eq(AmbienceConfig.placeFor("Playing", true, "SunnyBeach"), "SunnyBeach", "판 진행 중")
		T.eq(AmbienceConfig.placeFor("Playing", false, "SunnyBeach"), "Lobby", "대기실에서 기다리는 사람")
		T.eq(AmbienceConfig.placeFor("Preparing", true, "SunnyBeach"), "Lobby", "출발 준비")
		T.eq(AmbienceConfig.placeFor("Results", true, "SunnyBeach"), nil, "시상식")
		T.eq(AmbienceConfig.placeFor("Intermission", true, "SunnyBeach"), "Lobby", "대기실 복귀")
	end)
end)
