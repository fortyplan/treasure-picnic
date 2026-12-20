--!strict
-- LightingPresets: 시간대 3가지 (낮, 노을, 밤) 조명값 (기획서 4.3절)
--
-- 원칙: 어떤 시간대에서도 안개·어둠 때문에 보이는 거리가 보물 표시 반경(60스터드)보다
-- 짧아지면 안 된다. 그래서 Atmosphere 밀도는 낮게, 밤에도 OutdoorAmbient를 밝게 둔다.
-- 숫자는 초기값이며 Studio에서 보면서 조정한다 (테스트 필요).

export type Preset = {
	displayName: string,
	lighting: {
		ClockTime: number,
		Brightness: number,
		Ambient: Color3,
		OutdoorAmbient: Color3,
		EnvironmentDiffuseScale: number,
		EnvironmentSpecularScale: number,
		ExposureCompensation: number,
	},
	atmosphere: {
		Density: number,
		Offset: number,
		Color: Color3,
		Decay: Color3,
		Glare: number,
		Haze: number,
	},
	colorCorrection: {
		Brightness: number,
		Contrast: number,
		Saturation: number,
		TintColor: Color3,
	},
	nightLights: boolean, -- 가로등·조명 켜기
}

local LightingPresets: { [string]: Preset } = {
	Day = {
		displayName = "낮",
		lighting = {
			ClockTime = 14,
			Brightness = 3,
			Ambient = Color3.fromRGB(100, 100, 100),
			OutdoorAmbient = Color3.fromRGB(140, 140, 140),
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 1,
			ExposureCompensation = 0,
		},
		atmosphere = {
			Density = 0.25,
			Offset = 0,
			Color = Color3.fromRGB(199, 210, 225),
			Decay = Color3.fromRGB(106, 112, 125),
			Glare = 0,
			Haze = 0,
		},
		colorCorrection = {
			Brightness = 0,
			Contrast = 0.05,
			Saturation = 0.1,
			TintColor = Color3.fromRGB(255, 255, 255),
		},
		nightLights = false,
	},
	Sunset = {
		displayName = "노을",
		lighting = {
			ClockTime = 17, -- 17.7은 해가 거의 져서 밤처럼 보였다
			Brightness = 2.2,
			Ambient = Color3.fromRGB(110, 90, 85),
			OutdoorAmbient = Color3.fromRGB(160, 125, 110),
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 1,
			ExposureCompensation = 0.1,
		},
		atmosphere = {
			Density = 0.3,
			Offset = 0,
			Color = Color3.fromRGB(255, 190, 150),
			Decay = Color3.fromRGB(180, 100, 90),
			Glare = 0.4,
			Haze = 1,
		},
		colorCorrection = {
			Brightness = 0,
			Contrast = 0.05,
			Saturation = 0.15,
			TintColor = Color3.fromRGB(255, 236, 220),
		},
		nightLights = false,
	},
	Night = {
		displayName = "밤",
		lighting = {
			ClockTime = 22,
			Brightness = 1,
			Ambient = Color3.fromRGB(75, 80, 105),
			OutdoorAmbient = Color3.fromRGB(125, 135, 175), -- 달빛: 어둡지만 60스터드 이상 보이게
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.5,
			ExposureCompensation = 0.3,
		},
		atmosphere = {
			Density = 0.28,
			Offset = 0,
			Color = Color3.fromRGB(80, 90, 130),
			Decay = Color3.fromRGB(40, 45, 80),
			Glare = 0,
			Haze = 0,
		},
		colorCorrection = {
			Brightness = 0.05,
			Contrast = 0.05,
			Saturation = 0,
			TintColor = Color3.fromRGB(220, 228, 255),
		},
		nightLights = true,
	},
}

return LightingPresets
