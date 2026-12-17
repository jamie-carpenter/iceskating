-- 2D particles on the screen: little soap bubbles, dots and pictures that burst out, drift, fall and
-- shrink away. Make one layer per piece of UI, emit into it, and step it every frame. Positions and
-- sizes are in the layer's own pixels. Spent particles are reused.
local MOST = 140

export type Burst = {
	-- "bubble", "dot", or a picture's asset id
	look: string,
	colors: { Color3 },
	size: NumberRange,
	speed: NumberRange,
	life: NumberRange,
	-- which way they go: degrees clockwise from straight up, give or take `spread` (default: all ways)
	angle: number?,
	spread: number?,
	-- pixels a second, a second, downwards (negative floats up), and how fast they slow down
	gravity: number?,
	drag: number?,
	-- how far from the middle they start
	radius: number?,
	zIndex: number?,
}

type Particle = {
	frame: GuiObject,
	look: string,
	x: number,
	y: number,
	vx: number,
	vy: number,
	age: number,
	life: number,
	size: number,
	gravity: number,
	drag: number,
	turn: number,
	phase: number,
}

export type Layer = {
	frame: Frame,
	emit: (self: Layer, x: number, y: number, count: number, burst: Burst) -> (),
	step: (self: Layer, dt: number) -> (),
	live: { Particle },
	spare: { [string]: { GuiObject } },
}

local Layer = {}
Layer.__index = Layer

local rng = Random.new()

local function build(look: string): GuiObject
	if look ~= "bubble" and look ~= "dot" then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = look
		return image
	end
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	if look == "bubble" then
		frame.BackgroundTransparency = 0.7
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Parent = frame
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BorderSizePixel = 0
		shine.Size = UDim2.fromScale(0.28, 0.28)
		shine.Position = UDim2.fromScale(0.18, 0.16)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = shine
		shine.Parent = frame
	end
	return frame
end

local UIParticles = {}

-- A new layer filling `parent`.
function UIParticles.new(parent: Instance, zIndex: number?): Layer
	local frame = Instance.new("Frame")
	frame.Name = "Particles"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = zIndex or 1
	frame.Parent = parent
	return setmetatable({ frame = frame, live = {}, spare = {} }, Layer) :: any
end

function Layer.emit(self: Layer, x: number, y: number, count: number, burst: Burst): ()
	for _ = 1, count do
		if #self.live >= MOST then
			return
		end
		local spares = self.spare[burst.look]
		local frame = if spares and #spares > 0 then table.remove(spares) :: GuiObject else build(burst.look)
		local color = burst.colors[rng:NextInteger(1, #burst.colors)]
		if frame:IsA("ImageLabel") then
			frame.ImageColor3 = color
		else
			frame.BackgroundColor3 = color
			local stroke = frame:FindFirstChildWhichIsA("UIStroke")
			if stroke then
				stroke.Color = color:Lerp(Color3.new(1, 1, 1), 0.35)
			end
		end
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.ZIndex = burst.zIndex or 1
		frame.Visible = true
		frame.Parent = self.frame

		local spread = burst.spread or 180
		local angle = math.rad((burst.angle or 0) + rng:NextNumber(-spread, spread))
		local dx, dy = math.sin(angle), -math.cos(angle)
		local speed = rng:NextNumber(burst.speed.Min, burst.speed.Max)
		local from = burst.radius or 0
		table.insert(self.live, {
			frame = frame,
			look = burst.look,
			x = x + dx * from,
			y = y + dy * from,
			vx = dx * speed,
			vy = dy * speed,
			age = 0,
			life = rng:NextNumber(burst.life.Min, burst.life.Max),
			size = rng:NextNumber(burst.size.Min, burst.size.Max),
			gravity = burst.gravity or 0,
			drag = burst.drag or 0,
			turn = if frame:IsA("ImageLabel") then rng:NextNumber(-360, 360) else 0,
			phase = rng:NextNumber(0, 6),
		})
	end
end

function Layer.step(self: Layer, dt: number): ()
	for i = #self.live, 1, -1 do
		local p = self.live[i]
		p.age += dt
		local u = p.age / p.life
		if u >= 1 then
			p.frame.Visible = false
			self.spare[p.look] = self.spare[p.look] or {}
			table.insert(self.spare[p.look], p.frame)
			self.live[i] = self.live[#self.live]
			table.remove(self.live)
			continue
		end
		local slow = math.exp(-p.drag * dt)
		p.vx *= slow
		p.vy = p.vy * slow + p.gravity * dt
		p.x += p.vx * dt
		p.y += p.vy * dt
		-- pops up past full size, then shrinks away; bubbles sway as they go
		local grow = if u < 0.15 then 1.25 * (u / 0.15) else 1.25 * (1 - ((u - 0.15) / 0.85) ^ 2)
		local sway = if p.look == "bubble" then math.sin(p.age * 7 + p.phase) * p.size * 0.12 else 0
		local size = p.size * grow
		p.frame.Size = UDim2.fromOffset(size, size)
		p.frame.Position = UDim2.fromOffset(p.x + sway, p.y)
		p.frame.Rotation = p.turn * p.age
	end
end

return UIParticles
