--!strict
-- Remotes: RemoteEvent를 가져오는 공용 도우미
-- 서버: Remotes.init()으로 폴더와 이벤트를 만든다.
-- 클라이언트: Remotes.get(name)으로 생길 때까지 기다려 가져온다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemoteNames = require(script.Parent.RemoteNames)

local FOLDER_NAME = "Remotes"

local Remotes = {}

function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init()은 서버에서만 호출한다")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in RemoteNames do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
end

function Remotes.get(name: string): RemoteEvent
	assert(RemoteNames[name] ~= nil, "알 수 없는 Remote 이름: " .. name)
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
