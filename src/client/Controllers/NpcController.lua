-- NpcController: 꾸밈 NPC와 힌트 NPC 화면 처리 (기획서 v1.6, 4.7절)
--
--   * NPC의 "말 걸기" 버튼(ProximityPrompt) 문구를 플레이어 언어로 바꾼다
--   * 이번 판 힌트 NPC 머리 위에 "?"를 띄운다. 내가 힌트를 받은 NPC는 "?"를 끈다 (나에게만)
--   * 서버가 보낸 말(번역 키)을 화면 아래 대화 상자로 보여 준다. 나에게만 보인다.
--     (Studio 기본 설정인 스트리밍에서는 NPC 머리 파트가 늦게 오거나 없을 수 있어서 화면 UI로 보여 준다)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Localization = require(Shared.Localization)
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.Parent.ClientState)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local AudioController = require(script.Parent.AudioController)

local NpcController = {}

local L = Localization.get
local F = Localization.format
local C = UIKit.COLORS

local gui: ScreenGui
local dialog: Frame
local dialogName: TextLabel
local dialogText: TextLabel
local dialogToken = 0
local npcs: { [string]: Model } = {}
local markers: { [string]: BillboardGui } = {}
local talkedTo: { [string]: boolean } = {} -- 이번 판에 내가 힌트를 받은(또는 다 들은) NPC

local function headOf(model: Model): BasePart?
	local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if head and head:IsA("BasePart") then
		return head
	end
	return nil
end

-- 스트리밍 때문에 NPC 모델보다 머리 파트가 늦게 올 수 있어서, 표시할 때마다 머리를 다시 찾는다
local function refreshMarker(id: string)
	local model = npcs[id]
	local marker = markers[id]
	if model and marker then
		marker.Adornee = headOf(model)
		marker.Enabled = model:GetAttribute("HasHint") == true and not talkedTo[id]
	end
end

local function localizePrompt(prompt: ProximityPrompt)
	local action = prompt:GetAttribute("ActionTextKey")
	local object = prompt:GetAttribute("ObjectTextKey")
	if typeof(action) == "string" then
		prompt.ActionText = L(action)
	end
	if typeof(object) == "string" then
		prompt.ObjectText = L(object)
	end
end

local function addNpc(model: Model)
	local id = model:GetAttribute("NpcId")
	if typeof(id) ~= "string" then
		return
	end
	if npcs[id] == model then
		refreshMarker(id)
		return
	end
	npcs[id] = model
	local marker = markers[id]
	if not marker then
		marker = Instance.new("BillboardGui")
		marker.Name = "Hint_" .. id
		marker.Size = if UIKit.isCompact() then UDim2.fromOffset(32, 32) else UDim2.fromOffset(44, 44)
		marker.StudsOffset = Vector3.new(0, 2.6, 0)
		marker.AlwaysOnTop = true
		marker.MaxDistance = 120
		marker.Enabled = false
		local bg = UIKit.frame(marker, {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.gold,
		})
		UIKit.corner(bg, 999)
		UIKit.stroke(bg, C.ink, 2)
		UIKit.label(bg, { Size = UDim2.fromScale(1, 1), Text = "?", MaxTextSize = 34 })
		marker.Parent = gui
		markers[id] = marker
	end
	model:GetAttributeChangedSignal("HasHint"):Connect(function()
		refreshMarker(id)
	end)
	refreshMarker(id)
end

local function npcModelOf(d: Instance): Model?
	local model = d:FindFirstAncestorWhichIsA("Model")
	while model do
		if model:GetAttribute("NpcId") ~= nil then
			return model
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

local function onDescendant(d: Instance)
	if d:IsA("ProximityPrompt") then
		localizePrompt(d)
	end
	if d:IsA("Model") and d:GetAttribute("NpcId") ~= nil then
		addNpc(d)
	elseif d:IsA("BasePart") and (d.Name == "Head" or d.Name == "HumanoidRootPart") then
		local model = npcModelOf(d)
		if model then
			addNpc(model)
		end
	end
end

-- 서버가 보낸 키로 문장을 만든다
function NpcController.lineText(info): string
	local place = ""
	if typeof(info.zoneKey) == "string" then
		place = L(info.zoneKey)
		if typeof(info.spotKey) == "string" then
			place = F("Hint.Place", { zone = place, spot = L(info.spotKey) })
		end
	end
	return F(info.lineKey, { place = place })
end

-- 화면 아래 대화 상자 (NPC가 화면 밖이어도, 머리 파트가 아직 안 왔어도 보인다)
local function showDialog(name: string, text: string)
	dialogToken += 1
	local token = dialogToken
	dialogName.Text = name
	dialogName.Visible = name ~= ""
	dialogText.Text = text
	dialog.Visible = true
	task.delay(GameConfig.NPC.BUBBLE_SECONDS, function()
		if dialogToken == token then
			dialog.Visible = false
		end
	end)
end

local function buildDialog()
	dialog = UIKit.frame(gui, {
		Name = "NpcDialog",
		-- 휴대폰: 조이스틱·점프·줍기 버튼을 가리지 않게 위쪽 HUD 바로 아래에 둔다
		AnchorPoint = if UIKit.isCompact() then Vector2.new(0.5, 0) else Vector2.new(0.5, 1),
		Position = if UIKit.isCompact() then UDim2.new(0.5, 0, 0, 8) else UDim2.new(0.5, 0, 1, -140),
		Size = UDim2.new(0.6, 0, 0, if UIKit.isCompact() then 70 else 84),
		BackgroundTransparency = 0.05,
		Visible = false,
	})
	UIKit.corner(dialog, 14)
	UIKit.stroke(dialog, C.ink, 2)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = if UIKit.isCompact() then Vector2.new(440, 70) else Vector2.new(560, 84)
	limit.Parent = dialog
	if UIKit.isCompact() then
		UIKit.onLayout(function(portrait)
			-- 세로: Roblox 버튼 줄 아래로 내려온 HUD·대기실 안내의 바로 밑
			dialog.Position = UDim2.new(0.5, 0, 0, if portrait then 54 else 8)
			dialog.Size = UDim2.new(if portrait then 0.94 else 0.6, 0, 0, 70)
		end)
	end
	dialogName = UIKit.label(dialog, {
		Name = "Speaker",
		Size = UDim2.new(1, -20, 0, 24),
		Position = UDim2.new(0, 10, 0, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.accent,
		MaxTextSize = 20,
	})
	dialogText = UIKit.label(dialog, {
		Name = "Line",
		Size = UDim2.new(1, -20, 1, -36),
		Position = UDim2.new(0, 10, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = UIKit.FONT_BODY,
		MaxTextSize = 22,
	})
end

local function onSpoke(info)
	if typeof(info) ~= "table" or typeof(info.npcId) ~= "string" or typeof(info.lineKey) ~= "string" then
		return
	end
	local name = if typeof(info.roleKey) == "string" then L(info.roleKey) else ""
	showDialog(name, NpcController.lineText(info))
	if info.zoneKey ~= nil or info.lineKey == "Npc.AlreadyAsked" then
		talkedTo[info.npcId] = true
		refreshMarker(info.npcId)
		AudioController.play("NpcHint")
	end
end

-- 테스트용: 지금 보이는 대화 상자 "이름: 말"
function NpcController.getDialogText(): string?
	if dialog and dialog.Visible then
		return F("Npc.Speech", { name = dialogName.Text, line = dialogText.Text })
	end
	return nil
end

function NpcController.isDialogShowing(): boolean
	return dialog ~= nil and dialog.Visible
end

function NpcController.isMarkerShown(id: string): boolean
	local marker = markers[id]
	return marker ~= nil and marker.Enabled
end

function NpcController.init()
	gui = UIKit.screen("NpcGui", 2)
	buildDialog()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, d in workspace:GetDescendants() do
		onDescendant(d)
	end
	workspace.DescendantAdded:Connect(onDescendant)
	Remotes.get("NpcSpoke").OnClientEvent:Connect(onSpoke)
	-- 새 판이 준비되면 "?"를 다시 켠다
	ClientState.onRound(function(payload)
		if UIKit.isCompact() and payload.state ~= "Playing" then
			dialog.Visible = false -- 휴대폰: "그만!" 같은 큰 글자와 겹치지 않게 닫는다
		end
		if payload.state == "Preparing" or payload.state == "Countdown" then
			table.clear(talkedTo)
			for id in npcs do
				refreshMarker(id)
			end
		end
	end)
end

return NpcController
