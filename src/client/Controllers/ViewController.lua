-- ViewController: 휴대폰을 세로로 들었을 때 시야 확보 (기획서 11.2절)
--   * Roblox 시야각은 위아래 기준이라, 세로 화면에서는 좌우가 가로 화면의 절반도 안 보인다
--   * 세로: 시야각을 넓히고 카메라를 조금 뒤로. 가로로 돌리면 원래대로
--   * 휴대폰·태블릿에서만 동작한다. 연출 카메라(시상식, 특별 쪽지 장면) 중에는 건드리지 않는다

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local ViewController = {}

local PORTRAIT = GameConfig.PORTRAIT
local ZOOM_TIMEOUT = 3 -- 벽에 막혀 카메라가 목표 거리에 못 가도 이만큼 뒤에는 놓아 준다

local player = Players.LocalPlayer
local pendingZoom: "out" | "back" | nil = nil
local pushing = 0 -- 카메라를 미는 중이면 지난 시간

-- 화면 크기에 맞는 평소 시야각
function ViewController.fovFor(viewport: Vector2): number
	if viewport.Y <= viewport.X or viewport.X <= 0 then
		return GameConfig.CAMERA_FOV
	end
	local side = math.tan(math.rad(PORTRAIT.SIDE_FOV / 2))
	local fov = math.deg(2 * math.atan(side * viewport.Y / viewport.X))
	return math.clamp(fov, GameConfig.CAMERA_FOV, PORTRAIT.MAX_FOV)
end

local function releaseZoom()
	player.CameraMinZoomDistance = GameConfig.CAMERA_MIN_ZOOM
	player.CameraMaxZoomDistance = GameConfig.CAMERA_MAX_ZOOM
	pendingZoom = nil
	pushing = 0
end

-- 카메라 거리를 바로 정하는 방법이 없어서, 최소·최대 거리를 잠깐 좁혔다가 돌려 놓는다.
local function stepZoom(camera: Camera, dt: number)
	local distance = camera.Focus:PointToObjectSpace(camera.CFrame.Position).Magnitude
	if pushing == 0 then
		if pendingZoom == "out" then
			player.CameraMinZoomDistance = PORTRAIT.ZOOM
		elseif distance > PORTRAIT.ZOOM + 1.5 then
			releaseZoom() -- 직접 더 멀리 둔 사람은 그대로 둔다
			return
		else
			player.CameraMaxZoomDistance = GameConfig.CAMERA_ZOOM
		end
	end
	pushing += dt
	local arrived = if pendingZoom == "out"
		then distance >= PORTRAIT.ZOOM - 0.5
		else distance <= GameConfig.CAMERA_ZOOM + 0.5
	if arrived or pushing > ZOOM_TIMEOUT then
		releaseZoom()
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local fov = ViewController.fovFor(camera.ViewportSize)
	if math.abs(camera.FieldOfView - fov) > 0.01 then
		camera.FieldOfView = fov
	end
	if pendingZoom and camera.CameraSubject then
		stepZoom(camera, dt)
	end
end

function ViewController.init()
	if not UIKit.isTouch() then
		return
	end
	local lastPortrait: boolean? = nil
	UIKit.onLayout(function(portrait)
		if portrait == lastPortrait then
			return -- 크기만 조금 바뀜
		end
		if pushing > 0 then
			releaseZoom()
		end
		if portrait then
			pendingZoom = "out"
		elseif lastPortrait ~= nil then
			pendingZoom = "back"
		end
		lastPortrait = portrait
	end)
	RunService.RenderStepped:Connect(step)
end

return ViewController
