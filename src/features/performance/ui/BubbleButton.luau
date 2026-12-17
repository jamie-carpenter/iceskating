-- One thing to press: a glossy candy button with a soap bubble closing in round it. The bubble is the
-- timing: press when it reaches the button, and it pops. This only draws it; NoteField decides how
-- big, squashed, shaken or glowing it is each frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)

local WHITE = Color3.new(1, 1, 1)
-- the halo behind the button: each layer's size and how solid it gets
local HALO = { { 1.22, 0.45 }, { 1.45, 0.3 }, { 1.75, 0.18 }, { 2.1, 0.1 } }
local STITCHES = 18
-- the bubble's skin, as a share of its width
local SKIN = 0.055

export type Look = {
	-- the middle, and the button's width, in pixels
	x: number,
	y: number,
	size: number,
	-- stretch across and down (1 is round), and tilt in degrees
	wide: number,
	tall: number,
	turn: number,
	-- 0 to 1
	glow: number,
	-- the bubble's width next to the button's, how much it quivers, and how far it has faded (0 to 1)
	bubble: number,
	quiver: number,
	faded: number,
	-- turns the picture in the middle
	spin: number,
}

local BubbleButton = {}
BubbleButton.__index = BubbleButton

local function circle(name: string, parent: Instance, zIndex: number, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function strokeOf(parent: Instance, color: Color3): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Parent = parent
	return stroke
end

local function gradient(parent: Instance, ...: Color3): UIGradient
	local colors = { ... }
	local keys = {}
	for i, color in colors do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color)
	end
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(keys)
	shade.Parent = parent
	return shade
end

export type Props = {
	parent: Instance,
	style: Theme.CandyStyle,
	-- what's on the button: a word or number, and/or a picture (the picture shows while `picture`)
	text: string?,
	image: string?,
	zIndex: number,
}

function BubbleButton.new(props: Props)
	local style = props.style
	local holder = Instance.new("Frame")
	holder.Name = "BubbleButton"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.ZIndex = props.zIndex

	local halo = {}
	for i, layer in HALO do
		halo[i] = circle("Halo", holder, 1, style.bottom, 1)
		halo[i].Size = UDim2.fromScale(layer[1], layer[1])
	end

	-- the button
	local lip = circle("Lip", holder, 2, style.lip, 0)
	lip.Position = UDim2.fromScale(0.5, 0.58)
	local lipStroke = strokeOf(lip, Theme.colors.ink)
	lipStroke.Transparency = 0.6
	local face = circle("Face", holder, 3, WHITE, 0)
	local rim = strokeOf(face, WHITE)
	local faceShade = gradient(face, style.top, style.bottom)
	for i = 1, STITCHES do
		local angle = 2 * math.pi * i / STITCHES
		local stitch = circle("Stitch", holder, 4, WHITE, 0.15)
		stitch.Size = UDim2.fromScale(0.07, 0.018)
		stitch.Position = UDim2.fromScale(0.5 + 0.43 * math.sin(angle), 0.5 - 0.43 * math.cos(angle))
		stitch.Rotation = math.deg(angle)
	end
	local gloss = circle("Gloss", holder, 4, WHITE, 0.4)
	gloss.Size = UDim2.fromScale(0.56, 0.2)
	gloss.Position = UDim2.fromScale(0.5, 0.2)

	local label: TextLabel? = nil
	if props.text then
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.53)
		text.Size = UDim2.fromScale(0.78, if #props.text > 1 then 0.36 else 0.6)
		text.FontFace = Theme.fonts.display
		text.Text = props.text
		text.TextScaled = true
		text.TextColor3 = WHITE
		text.ZIndex = 5
		local outline = strokeOf(text, style.textStroke or style.lip)
		outline.Thickness = 4
		text.Parent = holder
		label = text
	end
	local picture: ImageLabel? = nil
	if props.image then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(0.66, 0.66)
		image.ScaleType = Enum.ScaleType.Fit
		image.Image = props.image
		image.ZIndex = 5
		image.Visible = props.text == nil
		image.Parent = holder
		picture = image
	end

	-- the bubble: a thick skin shaded from bright to deep, a faint film, and shines on it
	local bubble = circle("Bubble", holder, 6, style.top, 0.88)
	local skin = strokeOf(bubble, WHITE)
	gradient(skin, WHITE, style.top, style.bottom, style.lip, style.top)
	local aura = circle("Aura", bubble, 1, WHITE, 1)
	local auraStroke = strokeOf(aura, style.bottom)
	local inner = circle("Inner", bubble, 2, WHITE, 1)
	inner.Size = UDim2.fromScale(0.93, 0.93)
	local innerStroke = strokeOf(inner, WHITE)
	local shine = circle("Shine", bubble, 3, WHITE, 0.1)
	shine.Size = UDim2.fromScale(0.24, 0.09)
	shine.Position = UDim2.fromScale(0.2, 0.2)
	shine.Rotation = -45
	local spark = circle("Spark", bubble, 3, WHITE, 0.1)
	spark.Size = UDim2.fromScale(0.06, 0.06)
	spark.Position = UDim2.fromScale(0.085, 0.37)
	local under = circle("Under", bubble, 3, WHITE, 0.5)
	under.Size = UDim2.fromScale(0.16, 0.05)
	under.Position = UDim2.fromScale(0.81, 0.81)
	under.Rotation = -45

	holder.Parent = props.parent
	return setmetatable({
		holder = holder,
		halo = halo,
		lip = lip,
		lipStroke = lipStroke,
		faceShade = faceShade,
		rim = rim,
		label = label,
		picture = picture,
		bubble = bubble,
		skin = skin,
		aura = aura,
		auraStroke = auraStroke,
		innerStroke = innerStroke,
		shines = { { shine, 0.1 }, { spark, 0.1 }, { under, 0.5 } },
	}, BubbleButton)
end

-- Swaps the word for the picture.
function BubbleButton.showPicture(self)
	if self.picture then
		self.picture.Visible = true
		if self.label then
			self.label.Visible = false
		end
	end
end

-- Recolours the button.
function BubbleButton.setStyle(self, style: Theme.CandyStyle)
	self.lip.BackgroundColor3 = style.lip
	self.faceShade.Color = ColorSequence.new(style.top, style.bottom)
end

function BubbleButton.draw(self, look: Look)
	local size = math.max(look.size, 0)
	self.holder.Position = UDim2.fromOffset(look.x, look.y)
	self.holder.Size = UDim2.fromOffset(size * look.wide, size * look.tall)
	self.holder.Rotation = look.turn
	self.rim.Thickness = size * 0.045
	self.lipStroke.Thickness = size * 0.03
	for i, layer in HALO do
		self.halo[i].BackgroundTransparency = 1 - layer[2] * look.glow
	end
	if self.picture then
		self.picture.Rotation = look.spin
	end

	local bubble = self.bubble
	local shown = look.faded < 1 and size > 1
	bubble.Visible = shown
	if not shown then
		return
	end
	-- undo the button's own stretch, then wobble like jelly
	local across = size * look.bubble
	bubble.Size = UDim2.fromScale(
		look.bubble / look.wide * (1 + look.quiver),
		look.bubble / look.tall * (1 - look.quiver)
	)
	bubble.BackgroundTransparency = 0.86 + 0.14 * look.faded
	self.skin.Thickness = math.max(across * SKIN * (1 - 0.7 * look.faded), 1)
	self.skin.Transparency = look.faded
	self.innerStroke.Thickness = math.max(across * 0.012, 1)
	self.innerStroke.Transparency = 0.35 + 0.65 * look.faded
	self.auraStroke.Thickness = across * (0.09 + 0.06 * look.glow)
	self.auraStroke.Transparency = 1 - 0.38 * look.glow * (1 - look.faded)
	for _, shine in self.shines do
		shine[1].BackgroundTransparency = shine[2] + (1 - shine[2]) * look.faded
	end
end

function BubbleButton.destroy(self)
	self.holder:Destroy()
end

return BubbleButton
