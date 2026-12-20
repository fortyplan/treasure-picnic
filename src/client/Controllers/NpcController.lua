-- NpcController: 꾸밈 NPC와 힌트 NPC 화면 처리 (기획서 v1.6, 4.7절)
--
--   * NPC의 "말 걸기" 버튼(ProximityPrompt) 문구를 플레이어 언어로 바꾼다
--   * 이번 판 힌트 NPC 머리 위에 "?"를 띄운다. 내가 힌트를 받은 NPC는 "?"를 끈다 (나에게만)
--   * 서버가 보낸 말(번역 키)을 NPC 머리 위 말풍선으로 보여 준다. 말풍선은 나에게만 보인다.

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
local npcs: { [string]: Model } = {}
local markers: { [string]: BillboardGui } = {}
local bubbles: { [string]: { gui: BillboardGui, token: number } } = {}
local talkedTo: { [string]: boolean } = {} -- 이번 판에 내가 힌트를 받은(또는 다 들은) NPC

local function headOf(model: Model): BasePart?
	local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if head and head:IsA("BasePart") then
		return head
	end
	return nil
end

local function refreshMarker(id: string)
	local model = npcs[id]
	local marker = markers[id]
	if model and marker then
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
	if typeof(id) ~= "string" or npcs[id] then
		return
	end
	local head = headOf(model)
	if not head then
		return
	end
	npcs[id] = model
	local marker = Instance.new("BillboardGui")
	marker.Name = "Hint_" .. id
	marker.Adornee = head
	marker.Size = UDim2.fromOffset(44, 44)
	marker.StudsOffset = Vector3.new(0, 2.6, 0)
	marker.AlwaysOnTop = true
	marker.MaxDistance = 120
	marker.Enabled = false
	local bg = UIKit.frame(marker, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.gold,
	})
	UIKit.corner(bg, 22)
	UIKit.stroke(bg, C.ink, 2)
	UIKit.label(bg, { Size = UDim2.fromScale(1, 1), Text = "?", MaxTextSize = 34 })
	marker.Parent = gui
	markers[id] = marker
	model:GetAttributeChangedSignal("HasHint"):Connect(function()
		refreshMarker(id)
	end)
	refreshMarker(id)
end

local function onDescendant(d: Instance)
	if d:IsA("ProximityPrompt") then
		localizePrompt(d)
	elseif d:IsA("Model") and d:GetAttribute("NpcId") ~= nil then
		addNpc(d)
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

local function showBubble(id: string, text: string)
	local model = npcs[id]
	local head = model and headOf(model)
	if not head then
		return
	end
	local entry = bubbles[id]
	if not entry then
		local bubble = Instance.new("BillboardGui")
		bubble.Name = "Bubble_" .. id
		bubble.Size = UDim2.fromOffset(280, 86)
		bubble.StudsOffset = Vector3.new(0, 4.6, 0)
		bubble.AlwaysOnTop = true
		bubble.MaxDistance = 80
		local bg = UIKit.frame(bubble, { Name = "Box", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.paper })
		UIKit.corner(bg, 14)
		UIKit.stroke(bg, C.ink, 2)
		UIKit.padding(bg, 8)
		UIKit.label(bg, { Name = "Text", Size = UDim2.fromScale(1, 1), Font = UIKit.FONT_BODY, MaxTextSize = 22 })
		bubble.Parent = gui
		entry = { gui = bubble, token = 0 }
		bubbles[id] = entry
	end
	entry.gui.Adornee = head
	entry.token += 1
	local token = entry.token
	local label = (entry.gui :: any).Box.Text :: TextLabel
	label.Text = text
	entry.gui.Enabled = true
	task.delay(GameConfig.NPC.BUBBLE_SECONDS, function()
		if entry.token == token then
			entry.gui.Enabled = false
		end
	end)
end

local function onSpoke(info)
	if typeof(info) ~= "table" or typeof(info.npcId) ~= "string" or typeof(info.lineKey) ~= "string" then
		return
	end
	local line = NpcController.lineText(info)
	local name = if typeof(info.roleKey) == "string" then L(info.roleKey) else ""
	showBubble(info.npcId, F("Npc.Speech", { name = name, line = line }))
	if info.zoneKey ~= nil or info.lineKey == "Npc.AlreadyAsked" then
		talkedTo[info.npcId] = true
		refreshMarker(info.npcId)
		AudioController.play("NpcHint")
	end
end

function NpcController.getBubbleText(id: string): string?
	local entry = bubbles[id]
	if entry and entry.gui.Enabled then
		return ((entry.gui :: any).Box.Text :: TextLabel).Text
	end
	return nil
end

function NpcController.isMarkerShown(id: string): boolean
	local marker = markers[id]
	return marker ~= nil and marker.Enabled
end

function NpcController.init()
	gui = UIKit.screen("NpcGui", 2)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, d in workspace:GetDescendants() do
		onDescendant(d)
	end
	workspace.DescendantAdded:Connect(onDescendant)
	Remotes.get("NpcSpoke").OnClientEvent:Connect(onSpoke)
	-- 새 판이 준비되면 "?"를 다시 켠다
	ClientState.onRound(function(payload)
		if payload.state == "Preparing" or payload.state == "Countdown" then
			table.clear(talkedTo)
			for id in npcs do
				refreshMarker(id)
			end
		end
	end)
end

return NpcController
