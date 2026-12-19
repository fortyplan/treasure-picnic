--!strict
-- Localization: 키로 번역 문구를 가져오는 도우미 (기획서 34절)
--
-- 클라이언트: Localization.get("Pickup.Button") → 플레이어 언어의 문구
-- 언어는 Roblox가 정한 플레이어 언어(LocaleId, 예: "ko-kr", "en-us")의 앞부분으로 고른다.
-- 서버에서 부르면 기본 언어(영어)를 쓴다. 서버는 원칙적으로 문구 대신 키를 보낸다.
--
-- 월드 텍스트: TextLabel에 "TextKey" 속성을 달아 두면, 클라이언트의 LocalizationController가
-- 그 키의 번역으로 Text를 바꿔 준다. (서버가 만든 표지판 등)

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Strings = require(script.Parent.Strings)

local Localization = {}

Localization.DEFAULT_LANGUAGE = "en"
Localization.SUPPORTED = { "ko", "en" }
Localization.TEXT_KEY_ATTRIBUTE = "TextKey"

local override: string? = nil -- 테스트용으로 언어를 강제할 때

local function languageFromLocale(locale: string?): string
	if not locale or locale == "" then
		return Localization.DEFAULT_LANGUAGE
	end
	local lang = string.lower(string.sub(locale, 1, 2))
	if table.find(Localization.SUPPORTED, lang) then
		return lang
	end
	return Localization.DEFAULT_LANGUAGE
end

function Localization.getLanguage(): string
	if override then
		return override
	end
	if RunService:IsClient() then
		local player = Players.LocalPlayer
		local locale = (player and player.LocaleId) or LocalizationService.RobloxLocaleId
		return languageFromLocale(locale)
	end
	return Localization.DEFAULT_LANGUAGE
end

-- 테스트용: Studio에서 영어 화면을 확인할 때 Localization.setLanguage("en")
function Localization.setLanguage(lang: string?)
	override = if lang and table.find(Localization.SUPPORTED, lang) then lang else nil
end

function Localization.get(key: string, lang: string?): string
	local entry = Strings[key]
	if not entry then
		warn("[Localization] 번역 키 없음: " .. key)
		return key
	end
	local language = lang or Localization.getLanguage()
	return entry[language] or entry[Localization.DEFAULT_LANGUAGE] or key
end

-- {name} 자리표시자를 채운다. 예: format("Lobby.NextRound", { seconds = 12 })
function Localization.format(key: string, values: { [string]: any }, lang: string?): string
	local text = Localization.get(key, lang)
	return (
		string.gsub(text, "{(%w+)}", function(name)
			local value = values[name]
			return if value ~= nil then tostring(value) else "{" .. name .. "}"
		end)
	)
end

return Localization
