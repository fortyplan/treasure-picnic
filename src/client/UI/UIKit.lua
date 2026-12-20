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
