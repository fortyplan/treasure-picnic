-- UIKit: UI를 만드는 작은 도우미. 모든 화면이 같은 모양을 쓰도록.
-- 글자는 TextScaled로 칸에 맞춰 줄어든다 (영어가 길어도 넘치지 않게, 기획서 34.4절).

local UIKit = {}

UIKit.COLORS = {
	paper = Color3.fromRGB(255, 250, 235),
	ink = Color3.fromRGB(70, 50, 30),
	dark = Color3.fromRGB(40, 40, 50),
	gold = Color3.fromRGB(255, 200, 60),
	accent = Color3.fromRGB(120, 190, 110),
	sky = Color3.fromRGB(110, 210, 255),
	white = Color3.fromRGB(255, 255, 255),
	bot = Color3.fromRGB(160, 160, 175),
}

UIKit.FONT = Enum.Font.FredokaOne

-- 작은 화면(휴대폰) 모드: 터치만 있는 기기이거나 화면 높이가 낮을 때.
-- 이 모드에서는 HUD를 작게, 화면 위쪽 가장자리로 모아서 시야를 덜 가린다.
function UIKit.isCompact(): boolean
	local UserInputService = game:GetService("UserInputService")
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return true
	end
	local camera = workspace.CurrentCamera
	return camera ~= nil and camera.ViewportSize.Y > 0 and camera.ViewportSize.Y < 500
end
UIKit.FONT_BODY = Enum.Font.GothamBold

-- 터치만 있는 기기 (휴대폰·태블릿)
function UIKit.isTouch(): boolean
	local UserInputService = game:GetService("UserInputService")
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- 휴대폰·태블릿을 세로로 들고 있는지. PC 창은 좁고 길어도 세로로 치지 않는다
function UIKit.isPortrait(): boolean
	local camera = workspace.CurrentCamera
	return UIKit.isTouch() and camera ~= nil and camera.ViewportSize.Y > camera.ViewportSize.X
end

-- Roblox 점프 버튼은 화면의 짧은 변이 500을 넘으면(태블릿) 70 → 120으로 커지고 위치도 바뀐다
function UIKit.hasBigJumpButton(): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and math.min(camera.ViewportSize.X, camera.ViewportSize.Y) > 500
end

-- 화면 오른쪽 끝에서 점프 버튼 왼쪽까지 비워 둘 너비
function UIKit.jumpButtonWidth(): number
	return if UIKit.hasBigJumpButton() then 178 else 112
end

-- 세로에서 Roblox 기본 버튼 줄(58) 바로 아래. IgnoreGuiInset인 화면 기준
UIKit.BELOW_TOPBAR = 64

-- 화면 배치 함수를 지금 한 번, 그리고 화면을 돌리거나 크기가 바뀔 때마다 부른다.
-- 돌려받은 함수를 부르면 그만둔다 (잠깐 떴다 사라지는 화면용).
local layouts: { [(boolean) -> ()]: boolean } = {}
local watching = false
function UIKit.onLayout(apply: (portrait: boolean) -> ()): () -> ()
	if not watching then
		watching = true
		local function viewportSize(): Vector2
			local camera = workspace.CurrentCamera
			return if camera then camera.ViewportSize else Vector2.zero
		end
		local last = viewportSize()
		game:GetService("RunService").RenderStepped:Connect(function()
			local size = viewportSize()
			if size == last then
				return
			end
			last = size
			local now = UIKit.isPortrait()
			for fn in table.clone(layouts) do
				if layouts[fn] then
					task.spawn(fn, now) -- 한 화면에서 오류가 나도 나머지는 바뀌게
				end
			end
		end)
	end
	layouts[apply] = true
	apply(UIKit.isPortrait())
	return function()
		layouts[apply] = nil
	end
end

-- 연출 카메라용 시야각. Roblox 시야각은 위아래 기준이라 세로 화면에서는 좌우가 아주 좁아진다.
-- 좌우가 "가로:세로 = minAspect" 화면만큼은 보이도록 위아래 시야각을 키운다. 가로 화면은 그대로.
function UIKit.fitFov(fov: number, minAspect: number): number
	local camera = workspace.CurrentCamera
	if not UIKit.isPortrait() or not camera then
		return fov
	end
	local aspect = camera.ViewportSize.X / camera.ViewportSize.Y
	if aspect >= minAspect then
		return fov
	end
	return math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * minAspect / aspect))
end

function UIKit.screen(name: string, order: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order or 0
	return gui
end

function UIKit.corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = parent
	return c
end

function UIKit.stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or UIKit.COLORS.ink
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UIKit.frame(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = UIKit.COLORS.paper
	for k, v in props or {} do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

function UIKit.label(parent: Instance, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = UIKit.FONT
	l.TextColor3 = UIKit.COLORS.ink
	l.TextScaled = true
	l.Text = ""
	for k, v in props or {} do
		if k ~= "MaxTextSize" then
			(l :: any)[k] = v
		end
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = (props and props.MaxTextSize) or 36
	limit.MinTextSize = 8
	limit.Parent = l
	l.Parent = parent
	return l
end

function UIKit.button(parent: Instance, props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = UIKit.COLORS.paper
	b.Font = UIKit.FONT
	b.TextColor3 = UIKit.COLORS.ink
	b.TextScaled = true
	for k, v in props or {} do
		if k ~= "MaxTextSize" then
			(b :: any)[k] = v
		end
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = (props and props.MaxTextSize) or 28
	limit.Parent = b
	local corner = UIKit.corner(b, 10)
	corner.Name = "Corner"
	b.Parent = parent
	return b
end

function UIKit.padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
	return p
end

function UIKit.list(parent: Instance, padding: number?, horizontal: boolean?)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.Parent = parent
	return l
end

-- 시간 표시 "2:35"
function UIKit.formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(s // 60, s % 60)
end

return UIKit
