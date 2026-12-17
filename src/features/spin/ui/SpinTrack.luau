-- The spin minigame on screen: a strip of ice with a jelly-soft gold stretch, and a skate riding along
-- it that twirls as fast as the skater does. Bubbles and stars orbit the skater, the strip rocks and
-- bumps with every turn, and out of the gold, arrows stream back towards it. There are no words.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local SpinInput = require(ReplicatedStorage.Source.Features.Spin.SpinInput)
local SpinServiceClient = require(ReplicatedStorage.Source.Features.Spin.SpinServiceClient)
local Spring = require(ReplicatedStorage.Source.Core.UI.Spring)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local UIParticles = require(ReplicatedStorage.Source.Core.UI.UIParticles)
local Vide = require(ReplicatedStorage.Packages.Vide)

local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)

local cleanup = Vide.cleanup
local create = Vide.create

local TURNS = GameConfig.spin.maxRotationsPerSecond

-- the strip, in design pixels
local WIDTH = 1080
local HEIGHT = 84
local TOP = 110
local TICKS = 27
local MARKER = 118
-- things circling the skater: how many, the size of their path (shares of the screen's height), and
-- how much faster they go than the spin
local ORBITERS = 16
local ORBIT_WIDE = 0.36
local ORBIT_TALL = 0.1
local ORBIT_SPREAD = 0.3
local CHEVRONS = 4

local WHITE = Color3.new(1, 1, 1)
local ICE = Theme.candy.ice
local GOLD = Theme.candy.gold
local PINK = Theme.candy.pink

local spin = SpinServiceClient

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(class) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
	end
	for name, value in props do
		instance[name] = value
	end
	instance.Parent = parent
	return instance
end

local function round(parent: Instance, radius: UDim)
	make("UICorner", { CornerRadius = radius }, parent)
end

local function shade(parent: Instance, top: Color3, bottom: Color3): UIGradient
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }, parent)
end

-- The strip of ice. Returns what moves.
local function buildStrip(parent: Instance)
	-- tips and bounces about its middle
	local rocker = make("Frame", {
		Name = "Rocker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(WIDTH / 2, TOP + HEIGHT / 2),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundTransparency = 1,
	}, parent)
	local lip = make("Frame", {
		Name = "Lip",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 9),
		BackgroundColor3 = ICE.lip,
		ZIndex = 1,
	}, rocker)
	round(lip, UDim.new(1, 0))
	local ice = make("Frame", {
		Name = "Ice",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.08,
		ZIndex = 2,
	}, rocker)
	round(ice, UDim.new(1, 0))
	shade(ice, WHITE, Theme.colors.ice)
	make("UIStroke", { Color = WHITE, Thickness = 6 }, ice)

	local ticks = {}
	for i = 1, TICKS do
		local tick = make("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = ICE.bottom,
			BackgroundTransparency = 0.35,
			Position = UDim2.fromScale(i / (TICKS + 1), 0.5),
			ZIndex = 3,
		}, rocker)
		round(tick, UDim.new(1, 0))
		ticks[i] = tick
	end

	-- the gold stretch, with a halo
	local zone = make("Frame", { Name = "Zone", BackgroundTransparency = 1, ZIndex = 4 }, rocker)
	local halos = {}
	for i = 1, 3 do
		local halo = make("Frame", {
			Name = "Halo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.colors.gold,
			ZIndex = 1,
		}, zone)
		round(halo, UDim.new(0, 30 + i * 10))
		halos[i] = halo
	end
	local gold = make("Frame", { Name = "Gold", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, ZIndex = 2 }, zone)
	round(gold, UDim.new(0, 30))
	shade(gold, GOLD.top, GOLD.bottom)
	make("UIStroke", { Color = WHITE, Thickness = 5 }, gold)
	local gloss = make("Frame", {
		Name = "Gloss",
		Position = UDim2.fromScale(0.06, 0.1),
		Size = UDim2.fromScale(0.88, 0.22),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.4,
		ZIndex = 3,
	}, zone)
	round(gloss, UDim.new(1, 0))
	local star = make("ImageLabel", {
		Name = "Star",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundTransparency = 1,
		Image = Theme.icons.star,
		ZIndex = 4,
	}, zone)

	-- arrows back to the gold
	local chevrons = {}
	for i = 1, CHEVRONS do
		local chevron = make("Frame", {
			Name = "Chevron",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(40, 60),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, rocker)
		local arms = {}
		for arm, side in { -1, 1 } do
			local bar = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, side * 14),
				Size = UDim2.fromOffset(48, 19),
				Rotation = -side * 45,
				BackgroundColor3 = WHITE,
			}, chevron)
			round(bar, UDim.new(1, 0))
			arms[arm] = bar
		end
		chevrons[i] = { frame = chevron, arms = arms }
	end

	-- the skate
	local marker = make("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 8,
	}, rocker)
	local glows = {}
	for i = 1, 3 do
		local glow = make("Frame", {
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 + i * 0.22, 1 + i * 0.22),
			ZIndex = 1,
		}, marker)
		round(glow, UDim.new(1, 0))
		glows[i] = glow
	end
	local markerLip = make("Frame", {
		Name = "Lip",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0.08),
		ZIndex = 2,
	}, marker)
	round(markerLip, UDim.new(1, 0))
	local face = make("Frame", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, ZIndex = 3 }, marker)
	round(face, UDim.new(1, 0))
	local faceShade = shade(face, GOLD.top, GOLD.bottom)
	make("UIStroke", { Color = WHITE, Thickness = 6 }, face)
	local markerGloss = make("Frame", {
		Name = "Gloss",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.08),
		Size = UDim2.fromScale(0.55, 0.18),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.4,
		ZIndex = 4,
	}, marker)
	round(markerGloss, UDim.new(1, 0))
	local skate = make("ImageLabel", {
		Name = "Skate",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundTransparency = 1,
		Image = Theme.icons.skate,
		ZIndex = 5,
	}, marker)

	return {
		rocker = rocker,
		ticks = ticks,
		zone = zone,
		halos = halos,
		star = star,
		chevrons = chevrons,
		marker = marker,
		glows = glows,
		markerLip = markerLip,
		faceShade = faceShade,
		skate = skate,
	}
end

-- The bubbles and stars circling the skater, spread over their height.
local function buildOrbit(parent: Instance)
	local rng = Random.new()
	local orbiters = {}
	for i = 1, ORBITERS do
		local isStar = i % 3 == 0
		local frame
		if isStar then
			frame = make("ImageLabel", { BackgroundTransparency = 1, Image = Theme.icons.star }, parent)
		else
			local color = if i % 3 == 1 then PINK.top else ICE.top
			frame = make("Frame", { BackgroundColor3 = color, BackgroundTransparency = 0.55 }, parent)
			round(frame, UDim.new(1, 0))
			make("UIStroke", { Color = WHITE, Thickness = 2.5, Transparency = 0.1 }, frame)
			local shine = make("Frame", {
				BackgroundColor3 = WHITE,
				Position = UDim2.fromScale(0.2, 0.16),
				Size = UDim2.fromScale(0.26, 0.26),
			}, frame)
			round(shine, UDim.new(1, 0))
		end
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		orbiters[i] = {
			frame = frame,
			at = 2 * math.pi * i / ORBITERS,
			height = rng:NextNumber(-1, 1),
			size = rng:NextNumber(0.026, 0.05),
			reach = rng:NextNumber(0.8, 1.15),
		}
	end
	return orbiters
end

return function()
	local stripHolder = AutoScaledFrame({
		Name = "SpinTrack",
		Size = UDim2.fromOffset(WIDTH, TOP + HEIGHT + 20),
		Position = UDim2.new(0.5, 0, 1, -34),
		AnchorPoint = Vector2.new(0.5, 1),
		ZIndex = 3,
	})
	local orbitLayer = create("Frame")({
		Name = "Orbit",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	})
	local strip = buildStrip(stripHolder)
	local orbiters = buildOrbit(orbitLayer)
	local particles = UIParticles.new(strip.rocker, 7)

	-- slides up from below with a bounce
	local rise = Spring.new(260, 2.2, 0.42)
	rise.target = 0
	local tilt = Spring.new(0, 2, 0.22)
	local bump = Spring.new(0, 4, 0.2)
	local at = Spring.new(0.5, 6, 0.42)
	local low, high = Spring.new(0.5, 3.2, 0.35), Spring.new(0.5, 3.2, 0.35)
	local press = Spring.new(0, 5, 0.3)
	local grow = Spring.new(1, 4, 0.25)
	local hop = Spring.new(0, 4, 0.25)
	local ring = Spring.new(0, 3, 0.4)
	local clock, turned, wasIn = 0, 0, true

	local function step(dt: number)
		local showing = spin.phase() ~= "result"
		stripHolder.Visible = showing
		orbitLayer.Visible = showing
		local gauge = spin.gauge()
		if not gauge or not showing then
			return
		end
		clock += dt
		local going = spin.phase() == "spinning"
		local speed = if going then gauge.speed else 0.15
		local isIn = gauge.off == nil
		local good = if isIn and going then 1 else 0

		-- how far round the spin is; every whole turn lands with a bump
		local before = math.floor(turned)
		turned += speed * TURNS * dt
		if math.floor(turned) > before and going then
			bump:kick(if isIn then 2.6 else 1)
			hop:kick(if isIn then 260 else 90)
			tilt:kick(if before % 2 == 0 then 26 else -26)
			grow:kick(if isIn then 4 else 1.5)
			if isIn then
				particles:emit(at.value * WIDTH, HEIGHT / 2, 5, {
					look = "bubble",
					colors = { GOLD.top, GOLD.bottom, WHITE },
					size = NumberRange.new(16, 38),
					speed = NumberRange.new(140, 420),
					life = NumberRange.new(0.5, 0.9),
					angle = 0,
					spread = 75,
					drag = 2,
					gravity = -120,
				})
				particles:emit(at.value * WIDTH, HEIGHT / 2, 2, {
					look = Theme.icons.star,
					colors = { WHITE },
					size = NumberRange.new(34, 56),
					speed = NumberRange.new(320, 560),
					life = NumberRange.new(0.6, 1),
					angle = 0,
					spread = 50,
					gravity = 900,
				})
			end
		end
		if isIn ~= wasIn then
			wasIn = isIn
			grow:kick(if isIn then 8 else -5)
			bump:kick(if isIn then 4 else -2)
		end

		-- the strip rocks towards the skate, and shivers when the spin is wobbling
		tilt.target = (gauge.speed - 0.5) * 5
		local shiver = math.noise(clock * 26, 3.5) * gauge.wobble * 9
		local squash = bump:step(dt) * 0.05
		strip.rocker.Rotation = tilt:step(dt) + shiver * 0.35
		strip.rocker.Position = UDim2.fromOffset(WIDTH / 2, TOP + HEIGHT / 2 + rise:step(dt) + shiver)
		strip.rocker.Size = UDim2.fromOffset(WIDTH, HEIGHT * (1 + squash))

		-- a wave runs along the ice, faster the faster the spin
		for i, tick in strip.ticks do
			local wave = math.sin(2 * math.pi * (turned * 0.5 - i / 9))
			local major = i % 5 == 4
			tick.Size = UDim2.new(0, if major then 8 else 5, (if major then 0.5 else 0.3) + 0.2 * wave * speed, 0)
			tick.Position = UDim2.new(i / (TICKS + 1), 0, 0.5, wave * 7 * speed)
		end

		-- the gold stretch is soft: its ends wobble after where they should be
		low.target, high.target = gauge.zoneLow, gauge.zoneHigh
		local left, right = low:step(dt), high:step(dt)
		local pulse = math.sin(clock * 7) * 0.5 + 0.5
		local tall = HEIGHT + 10 + 10 * good * pulse
		local wide = math.max(right - left, 0.02) * WIDTH
		strip.zone.Position = UDim2.new(left, 0, 0.5, -tall / 2)
		strip.zone.Size = UDim2.fromOffset(wide, tall)
		for i, halo in strip.halos do
			local extra = i * (9 + 8 * good * pulse)
			halo.Size = UDim2.new(1, extra * 2, 1, extra * 2)
			halo.BackgroundTransparency = 1 - (0.1 + 0.26 * good) / i
		end
		local starSize = 52 + 10 * good * pulse
		strip.star.Size = UDim2.fromOffset(starSize, starSize)
		strip.star.Rotation = turned * 120 % 360

		-- the skate: springs to its place, twirls, and is squashed while held
		at.target = gauge.speed
		local x = math.clamp(at:step(dt), 0.02, 0.98)
		press.target = if SpinInput.isHeld() and going then 1 else 0
		local pressed = press:step(dt)
		local up = math.max(hop:step(dt), -12)
		grow.target = 1
		local size = MARKER * math.clamp(grow:step(dt), 0.7, 1.5)
		strip.marker.Position = UDim2.new(x, shiver * 1.5, 0.5, -up * 0.5 + pressed * 8)
		strip.marker.Size = UDim2.fromOffset(size * (1 + 0.1 * pressed), size * (1 - 0.12 * pressed))
		strip.marker.Rotation = math.clamp(at.velocity * 14, -24, 24)
		local style = if isIn then GOLD elseif gauge.off == "fast" then PINK else ICE
		strip.faceShade.Color = ColorSequence.new(style.top, style.bottom)
		strip.markerLip.BackgroundColor3 = style.lip
		for i, glow in strip.glows do
			glow.BackgroundColor3 = style.bottom
			glow.BackgroundTransparency = 1 - (0.12 + 0.2 * good + 0.1 * pulse) / i
		end
		-- seen side on, a twirling skate narrows, flips and widens again
		local facing = math.cos(2 * math.pi * turned)
		strip.skate.Size = UDim2.fromScale(0.72 * math.max(math.abs(facing), 0.12), 0.72)
		strip.skate.Rotation = if facing < 0 then 14 else -14

		-- out of the gold: arrows stream back to it
		local middle = (left + right) / 2
		local towards = if x < middle then 1 else -1
		local edge = if towards == 1 then left else right
		local gap = math.abs(edge - x) * WIDTH - MARKER * 0.5
		for i, chevron in strip.chevrons do
			local u = (clock * 1.6 + i / CHEVRONS) % 1
			local shown = going and not isIn and gap > 24
			chevron.frame.Visible = shown
			if shown then
				chevron.frame.Position = UDim2.new(x, towards * (MARKER * 0.5 + gap * u), 0.5, 0)
				local size2 = math.sin(math.pi * u)
				chevron.frame.Rotation = if towards == 1 then 0 else 180
				for _, bar in chevron.arms do
					bar.BackgroundColor3 = style.lip
					bar.BackgroundTransparency = 1 - size2
				end
			end
		end
		particles:step(dt)

		-- everything circling the skater: nearer ones bigger and lower, farther ones small and behind
		ring.target = if going then 0.35 + 0.65 * speed * (0.5 + 0.5 * good) else 0
		local reach = math.max(ring:step(dt), 0)
		local tallScreen = orbitLayer.AbsoluteSize.Y
		for _, o in orbiters do
			local angle = o.at + 2 * math.pi * turned * 0.55
			local near = math.sin(angle)
			local scale = reach * (0.75 + 0.35 * near)
			local px = tallScreen * o.size * scale * (if good == 1 then 1.15 else 0.9)
			o.frame.Size = UDim2.fromOffset(px, px)
			o.frame.Position = UDim2.new(
				0.5,
				math.cos(angle) * ORBIT_WIDE * tallScreen * o.reach * (0.55 + 0.45 * reach),
				0.5,
				tallScreen * (near * ORBIT_TALL + o.height * ORBIT_SPREAD - 0.02)
			)
			o.frame.ZIndex = if near > 0 then 2 else 1
			if o.frame:IsA("ImageLabel") then
				o.frame.ImageTransparency = 0.5 - 0.5 * near * 0.9
				o.frame.Rotation = turned * 200 % 360
			else
				o.frame.BackgroundTransparency = 0.72 - 0.25 * near
			end
		end
	end

	local connection = RunService.RenderStepped:Connect(step)
	cleanup(function()
		connection:Disconnect()
	end)
	return { orbitLayer, stripHolder }
end
