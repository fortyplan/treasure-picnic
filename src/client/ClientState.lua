-- ClientState: 클라이언트 컨트롤러들이 함께 보는 상태 (라운드 상태, 순위, 내 ID)
-- 서버 신호(RoundStateChanged, ScoreUpdated)를 한 곳에서 받아 저장하고 변경을 알린다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local ClientState = {}

ClientState.round = { state = "Waiting", endsAt = nil, isFinalEvent = false, humans = 0, participants = 0 }
ClientState.standings = {}
ClientState.myId = "user:" .. Players.LocalPlayer.UserId

local roundListeners = {}
local standingsListeners = {}

function ClientState.onRound(fn)
	table.insert(roundListeners, fn)
end

function ClientState.onStandings(fn)
	table.insert(standingsListeners, fn)
end

function ClientState.isInRound(): boolean
	return Players.LocalPlayer:GetAttribute("InRound") == true
end

function ClientState.secondsLeft(): number?
	local endsAt = ClientState.round.endsAt
	if not endsAt then
		return nil
	end
	return math.max(0, endsAt - workspace:GetServerTimeNow())
end

function ClientState.myStanding()
	for _, row in ClientState.standings do
		if row.participantId == ClientState.myId then
			return row
		end
	end
	return nil
end

local started = false
function ClientState.init()
	if started then
		return
	end
	started = true
	Remotes.get("RoundStateChanged").OnClientEvent:Connect(function(payload)
		ClientState.round = payload
		if payload.state == "Waiting" or payload.state == "Preparing" then
			ClientState.standings = {}
		end
		for _, fn in roundListeners do
			task.spawn(fn, payload)
		end
	end)
	Remotes.get("ScoreUpdated").OnClientEvent:Connect(function(standings)
		ClientState.standings = standings
		for _, fn in standingsListeners do
			task.spawn(fn, standings)
		end
	end)
end

return ClientState
