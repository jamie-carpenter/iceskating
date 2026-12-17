-- What skating throws up around the skater, on this client: ice sprayed by a takeoff, a landing's
-- burst (a ring racing out across the ice, chips of ice, a carved trail, gold stars when it's
-- perfect, a cloud of snow for a fall), and the sparkles a spin gathers as it winds up.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local PUFF = "rbxasset://textures/particles/smoke_main.dds"

-- deep enough to show up against white ice
local SNOW = Color3.fromHex("F2FAFF")
local ICE = Color3.fromHex("7CC8FF")
local FROST = Color3.fromHex("3FA4F0")
local GOLD = Color3.fromHex("FFB300")
local PINK = Color3.fromHex("FF4F9E")

-- seconds before an effect's parts are thrown away
local LIFETIME = 2.5
local RING_TIME = 0.6
-- pixels across the ring's picture
local RING_PIXELS = 400
local TRAIL_TIME = 0.7
-- sparkles a second around a spin at full speed
local SPIN_SPARKLES = 70

export type Landing = "Perfect" | "Clean" | "Bobble" | "Fall"

local SkateEffects = {}

-- Grows from nothing, then shrinks away.
local function swell(size: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(0.2, size),
		NumberSequenceKeypoint.new(1, 0),
	})
end

-- An invisible point on the ice for effects to come from.
local function anchorAt(position: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = "SkateEffect"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.6, 0.1, 0.6)
	part.Position = position
	part.Parent = workspace
	Debris:AddItem(part, LIFETIME)
	return part
end

local function emit(parent: Instance, count: number, props: { [string]: any })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	for name, value in props do
		(emitter :: any)[name] = value
	end
	emitter.Parent = parent
	emitter:Emit(count)
end

-- Chips of ice thrown up and falling back.
local function chips(parent: Instance, count: number, speed: number)
	emit(parent, count, {
		Texture = SPARKLE,
		Color = ColorSequence.new(ICE, FROST),
		LightEmission = 0.1,
		Size = swell(0.5),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(65, 65),
		Acceleration = Vector3.new(0, -32, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
	})
end

-- A low cloud of snow rolling outwards.
local function snow(parent: Instance, count: number, size: number)
	emit(parent, count, {
		Texture = PUFF,
		Color = ColorSequence.new(SNOW),
		LightEmission = 0.2,
		Size = NumberSequence.new(size * 0.3, size),
		Transparency = NumberSequence.new(0.45, 1),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(85, 85),
		Drag = 3,
		Rotation = NumberRange.new(0, 360),
	})
end

-- Stars flung high that hang and twinkle.
local function stars(parent: Instance, count: number)
	emit(parent, count, {
		Texture = SPARKLE,
		Color = ColorSequence.new(GOLD, PINK),
		LightEmission = 0.5,
		Size = swell(1.3),
		Lifetime = NumberRange.new(0.7, 1.3),
		Speed = NumberRange.new(9, 17),
		SpreadAngle = Vector2.new(50, 50),
		Drag = 3,
		Acceleration = Vector3.new(0, -6, 0),
		RotSpeed = NumberRange.new(-120, 120),
	})
end

-- A ring drawn flat on the ice, racing out to `width` studs across after `delayed` seconds.
local function ring(position: Vector3, width: number, color: Color3, delayed: number?)
	local part = Instance.new("Part")
	part.Name = "SkateRing"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(width, 0.05, width)
	part.Position = position + Vector3.new(0, 0.05, 0)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(RING_PIXELS, RING_PIXELS)
	gui.LightInfluence = 0
	gui.Parent = part
	local circle = Instance.new("Frame")
	circle.BackgroundTransparency = 1
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(0.05, 0.05)
	circle.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 26
	stroke.Parent = circle
	part.Parent = workspace

	local info = TweenInfo.new(RING_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0, false, delayed or 0)
	TweenService:Create(circle, info, { Size = UDim2.fromScale(0.88, 0.88) }):Play()
	TweenService:Create(stroke, info, { Thickness = 4, Transparency = 1 }):Play()
	Debris:AddItem(part, LIFETIME)
end

-- The line the landing blade carves as the skater glides out.
local function carve(foot: BasePart, color: Color3)
	local half = Vector3.new(0.09, 0, 0)
	local low = Vector3.new(0, -foot.Size.Y / 2 + 0.04, 0)
	local left, right = Instance.new("Attachment"), Instance.new("Attachment")
	left.Position, right.Position = low - half, low + half
	left.Parent, right.Parent = foot, foot
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = left, right
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 0.5
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Lifetime = 1.2
	trail.MinLength = 0.05
	trail.Parent = foot
	task.delay(TRAIL_TIME, function()
		trail.Enabled = false
	end)
	for _, piece in { left, right, trail } :: { Instance } do
		Debris:AddItem(piece, LIFETIME)
	end
end

-- The spot on the ice (whose top is at height `iceY`) under `character`'s landing foot.
local function underFoot(character: Model, iceY: number): (Vector3?, BasePart?)
	local foot = character:FindFirstChild("RightFoot") :: BasePart?
	if not foot then
		return nil, nil
	end
	return Vector3.new(foot.Position.X, iceY, foot.Position.Z), foot
end

function SkateEffects.takeoff(character: Model, iceY: number): ()
	local spot = underFoot(character, iceY)
	if spot then
		local base = anchorAt(spot)
		chips(base, 16, 11)
		snow(base, 5, 1.6)
	end
end

function SkateEffects.land(character: Model, iceY: number, landing: Landing): ()
	local spot, foot = underFoot(character, iceY)
	if not spot or not foot then
		return
	end
	local base = anchorAt(spot)
	if landing == "Fall" then
		snow(base, 26, 4.5)
		chips(base, 20, 10)
		return
	elseif landing == "Bobble" then
		snow(base, 8, 2)
		chips(base, 12, 9)
		return
	end

	local perfect = landing == "Perfect"
	ring(spot, if perfect then 18 else 11, if perfect then GOLD else FROST)
	chips(base, if perfect then 55 else 32, if perfect then 22 else 16)
	snow(base, 10, 2.4)
	carve(foot, if perfect then GOLD else ICE)
	if perfect then
		ring(spot, 12, PINK, 0.1)
		stars(base, 36)
		local light = Instance.new("PointLight")
		light.Color = GOLD
		light.Brightness = 0.8
		light.Range = 14
		light.Parent = base
		TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	end
end

-- The burst as a skater snaps out of a spin.
function SkateEffects.finishSpin(character: Model, iceY: number): ()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local spot = Vector3.new(root.Position.X, iceY, root.Position.Z)
	ring(spot, 12, PINK)
	local base = anchorAt(spot)
	chips(base, 24, 14)
	stars(base, 18)
end

-- Sparkles around `character` while it spins. Returns a function that sets how many (0 to 1), and
-- one that stops them.
function SkateEffects.spinSparkles(character: Model): ((number) -> (), () -> ())
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return function() end, function() end
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SpinSparkles"
	emitter.Texture = SPARKLE
	emitter.Color = ColorSequence.new(GOLD, PINK)
	emitter.LightEmission = 0.5
	emitter.Size = swell(0.8)
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(4, 8)
	-- flung out level from the body, all the way round
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.SpreadAngle = Vector2.new(180, 15)
	emitter.Drag = 3
	emitter.Rate = 0
	emitter.Parent = root
	return function(amount)
		emitter.Rate = SPIN_SPARKLES * math.clamp(amount, 0, 1)
	end, function()
		emitter.Enabled = false
		Debris:AddItem(emitter, 1)
	end
end

return SkateEffects
