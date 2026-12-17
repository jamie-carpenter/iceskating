-- Everything to press during the jumps, all springs and bubbles. A trail of dots hops across to where
-- the next button will be, the button pops in there, its bubble closes in, and pressing it pops the
-- bubble. The gold one is held: it trembles and its bubble swells until it's let go (or bursts).
-- Pressing at the wrong time only jiggles a button. No words needed: the shapes say what to do.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BubbleButton = require(ReplicatedStorage.Source.Features.Performance.UI.BubbleButton)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local PerformanceServiceClient = require(ReplicatedStorage.Source.Features.Performance.PerformanceServiceClient)
local RoutineChart = require(ReplicatedStorage.Source.Features.Performance.RoutineChart)
local Spring = require(ReplicatedStorage.Source.Core.UI.Spring)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local UIParticles = require(ReplicatedStorage.Source.Core.UI.UIParticles)

local CONFIG = GameConfig.performance

-- button widths: the gold one and the landing's next to a plain one; and one that isn't next yet
local HOLD_SCALE = 1.45
local LANDING_SCALE = 1.35
local WAITING_SCALE = 0.82
-- the bubble's width next to its button: as it appears, touching the button, and swollen full
local BUBBLE_FROM = 3
local BUBBLE_TOUCH = 1.12
local BUBBLE_FULL = 1.62
-- seconds the landing's bubble takes to close
local LANDING_LEAD = 0.85
-- how long a button takes to go once it's popped or missed
local POP_TIME = 0.45
local MISS_TIME = 0.6
-- the trail of dots to the next button: how many, how long it takes to hop across, how far it bows
-- out (a share of its length), and a dot's width next to a button's
local DOTS = 8
local TRAIL_TIME = 0.5
local TRAIL_BOW = 0.22
local DOT_SIZE = 0.15
-- how far a button squashes (much more and its round corners give it away)
local MOST_STRETCH = 0.08
-- the dots round the gold button that light up as it's held
local CHARGE_DOTS = 14

local WHITE = Color3.new(1, 1, 1)
local GOLD = Theme.colors.gold
local STYLES = { Theme.candy.pink, Theme.candy.ice, Theme.candyFrom(Color3.fromHex("B48CFF")) }
local STAR = Theme.icons.star

local performance = PerformanceServiceClient

type Dot = { frame: Frame, scale: Spring.Spring, gone: boolean, color: Color3 }

type Note = {
	object: RoutineChart.HitObject,
	index: number,
	style: Theme.CandyStyle,
	-- when it pops in, and how long its bubble takes to close
	appears: number,
	lead: number,
	base: number,
	-- its place in the area, and the one before it in the same jump
	previous: Note?,
	button: any?,
	scale: Spring.Spring,
	stretch: Spring.Spring,
	turn: Spring.Spring,
	touched: boolean,
	heldFrom: number?,
	charge: { Dot }?,
	trail: { Dot }?,
	-- once it's popped or missed: when, and which
	endedAt: number?,
	grade: RoutineChart.Grade?,
	finished: boolean,
}

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function dotFrame(parent: Instance, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Dot"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = WHITE
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 3
	stroke.Parent = frame
	frame.Parent = parent
	return frame
end

local NoteField = {}

-- Draws `chart`'s notes in `area` until the returned function is called.
function NoteField.mount(area: GuiObject, chart: RoutineChart.Chart): () -> ()
	-- everything sits on a stage that jumps about a little when buttons pop
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.fromScale(1, 1)
	stage.Parent = area
	local stageX, stageY = Spring.new(0, 5, 0.25), Spring.new(0, 5, 0.25)
	local particles = UIParticles.new(stage, 50)

	local notes: { Note } = {}
	for index, object in chart.objects do
		local last = notes[#notes]
		local isLanding = object.kind == "Landing"
		local lead = if isLanding then LANDING_LEAD else CONFIG.approachTime
		notes[index] = {
			object = object,
			index = index,
			style = if object.kind == "Takeoff"
				then Theme.candy.gold
				elseif isLanding then Theme.candy.ice
				else STYLES[(object.number - 1) % #STYLES + 1],
			appears = object.time - lead,
			lead = lead,
			base = CONFIG.circleSize
				* (if object.kind == "Takeoff" then HOLD_SCALE elseif isLanding then LANDING_SCALE else 1),
			previous = if last and last.object.trick == object.trick and not isLanding then last else nil,
			scale = Spring.new(0, 3.4, 0.36),
			stretch = Spring.new(0, 4.5, 0.2),
			turn = Spring.new(0, 3, 0.25),
			touched = false,
			finished = false,
		}
	end

	local clock = 0
	local lastNudge = 0

	local function place(object: RoutineChart.HitObject): (number, number)
		local size = area.AbsoluteSize
		return object.pos.X * size.X, object.pos.Y * size.Y
	end

	-- The dots hopping over from the last button, then popping one by one as the beat travels along.
	local function drawTrail(note: Note, t: number, dt: number)
		local from = note.previous
		if not from or note.finished and not note.trail then
			return
		end
		local starts = note.appears - TRAIL_TIME
		if t < starts then
			return
		end
		if not note.trail then
			local dots = {}
			for i = 1, DOTS do
				local color = from.style.bottom:Lerp(note.style.bottom, i / DOTS)
				dots[i] = { frame = dotFrame(stage, color, 2), scale = Spring.new(0, 4, 0.3), gone = false, color = color }
			end
			note.trail = dots
		end
		local ax, ay = place(from.object)
		local bx, by = place(note.object)
		-- bows out to one side, then the other
		local side = if note.object.number % 2 == 0 then 1 else -1
		local mx = (ax + bx) / 2 - (by - ay) * TRAIL_BOW * side
		local my = (ay + by) / 2 + (bx - ax) * TRAIL_BOW * side
		local unit = area.AbsoluteSize.Y * CONFIG.circleSize
		local leaves = from.object.endTime
		local left = 0
		for i, dot in note.trail :: { Dot } do
			local u = i / (DOTS + 1)
			local wasUp = dot.scale.target == 1
			if not dot.gone and t >= starts + u * TRAIL_TIME then
				dot.scale.target = 1
				if not wasUp then
					dot.scale:kick(9)
				end
			end
			local w = 1 - u
			local x = w * w * ax + 2 * w * u * mx + u * u * bx
			local y = w * w * ay + 2 * w * u * my + u * u * by
			if not dot.gone and (t >= leaves + u * (note.object.time - leaves) or note.endedAt) then
				dot.gone = true
				dot.scale.target = 0
				particles:emit(x, y, 2, {
					look = "bubble",
					colors = { dot.color },
					size = NumberRange.new(unit * 0.08, unit * 0.16),
					speed = NumberRange.new(20, 70),
					life = NumberRange.new(0.25, 0.45),
					gravity = -120,
				})
			end
			local scale = math.max(dot.scale:step(dt), 0)
			local hop = math.sin(clock * 6 - i * 0.8) * unit * 0.03
			local size = unit * DOT_SIZE * scale
			dot.frame.Size = UDim2.fromOffset(size, size)
			dot.frame.Position = UDim2.fromOffset(x, y + hop)
			dot.frame.Visible = size > 1
			if not dot.gone or scale > 0.02 then
				left += 1
			end
		end
		if left == 0 then
			for _, dot in note.trail :: { Dot } do
				dot.frame:Destroy()
			end
			note.trail = nil
		end
	end

	-- A popped bubble: drops, stars and dots flying, and everything jolts.
	local function burst(note: Note, x: number, y: number, size: number, perfect: boolean)
		local style = note.style
		local big = if note.object.kind == "Circle" then 1 else 1.5
		particles:emit(x, y, math.round((if perfect then 14 else 9) * big), {
			look = "bubble",
			colors = { style.top, style.bottom, WHITE },
			size = NumberRange.new(size * 0.1, size * 0.28),
			speed = NumberRange.new(size * 2, size * 5),
			life = NumberRange.new(0.45, 0.9),
			drag = 3,
			gravity = -size * 0.8,
			radius = size * 0.5,
			zIndex = 2,
		})
		particles:emit(x, y, math.round(10 * big), {
			look = "dot",
			colors = { WHITE, style.bottom, style.lip },
			size = NumberRange.new(size * 0.05, size * 0.1),
			speed = NumberRange.new(size * 3, size * 7),
			life = NumberRange.new(0.3, 0.6),
			drag = 4,
			radius = size * 0.4,
		})
		if perfect then
			particles:emit(x, y, math.round(7 * big), {
				look = STAR,
				colors = { WHITE },
				size = NumberRange.new(size * 0.22, size * 0.38),
				speed = NumberRange.new(size * 3, size * 5.5),
				life = NumberRange.new(0.6, 1),
				drag = 2,
				gravity = size * 5,
				zIndex = 3,
			})
		end
		local jolt = size * (if perfect then 2.2 else 1.2) * big
		stageY:kick(jolt)
		stageX:kick(jolt * (if note.object.number % 2 == 0 then 0.5 else -0.5))
	end

	local function ringOfDots(note: Note, x: number, y: number, size: number, charge: number, dt: number)
		local dots = note.charge
		if not dots then
			local made = {}
			for i = 1, CHARGE_DOTS do
				made[i] = { frame = dotFrame(stage, GOLD, 3), scale = Spring.new(0, 4, 0.25), gone = false, color = GOLD }
			end
			note.charge = made
			dots = made
		end
		local shown = note.endedAt == nil
		for i, dot in dots :: { Dot } do
			local lit = charge >= i / CHARGE_DOTS
			dot.scale.target = if not shown then 0 elseif lit then 1.5 else 0.8
			if lit and not dot.gone then
				dot.gone = true
				dot.frame.BackgroundColor3 = GOLD
				dot.scale:kick(14)
			end
			local angle = 2 * math.pi * (i - 1) / CHARGE_DOTS
			local radius = size * BUBBLE_FULL / 2
			local width = size * 0.07 * math.max(dot.scale:step(dt), 0)
			dot.frame.Size = UDim2.fromOffset(width, width)
			dot.frame.Position = UDim2.fromOffset(x + math.sin(angle) * radius, y - math.cos(angle) * radius)
		end
	end

	local function remove(note: Note)
		note.finished = true
		if note.button then
			note.button:destroy()
			note.button = nil
		end
		for _, dot in note.charge or {} do
			dot.frame:Destroy()
		end
		note.charge = nil
	end

	local function drawNote(note: Note, isNext: boolean, t: number, dt: number)
		local object = note.object
		local isHold = object.kind == "Takeoff"
		local x, y = place(object)
		local full = area.AbsoluteSize.Y * note.base

		if not note.button then
			if t < note.appears then
				return
			end
			-- pops in, spinning a little, with a puff of bubbles
			note.button = BubbleButton.new({
				parent = stage,
				style = note.style,
				text = if object.kind == "Circle"
					then tostring(object.number)
					elseif isHold then "HOLD"
					else nil,
				image = if isHold then STAR elseif object.kind == "Landing" then Theme.icons.skate else nil,
				-- sooner ones on top
				zIndex = 40 - (note.index % 20),
			})
			note.scale:kick(10)
			note.turn:kick(if object.number % 2 == 0 then 260 else -260)
			particles:emit(x, y, 8, {
				look = "bubble",
				colors = { note.style.top, WHITE },
				size = NumberRange.new(full * 0.08, full * 0.2),
				speed = NumberRange.new(full * 1.5, full * 3),
				life = NumberRange.new(0.3, 0.6),
				drag = 3,
				gravity = -full,
				radius = full * 0.4,
			})
		end
		local button = note.button

		local remaining = math.clamp((object.time - t) / note.lead, 0, 1)
		local bubble = BUBBLE_TOUCH + (BUBBLE_FROM - BUBBLE_TOUCH) * remaining
		local glow = 0.25 + 0.75 * (1 - remaining) ^ 2
		local quiver = math.sin(clock * 9 + note.index) * 0.03
		local faded = 0
		local squeeze = 0
		local shakeX, shakeY, shakeTurn = 0, 0, 0
		local spin = math.sin(clock * 5 + note.index) * 8
		local fall = 0

		-- how it ended, the moment it does
		local grade = performance.grades()[note.index]
		if grade and not note.endedAt then
			note.endedAt = clock
			note.grade = grade
			if grade == "Miss" then
				button:setStyle(Theme.candy.mauve)
				note.turn:kick(if note.index % 2 == 0 then 300 else -300)
			else
				burst(note, x, y, full, grade == "Perfect")
				note.scale:kick(if grade == "Perfect" then 16 else 11)
				note.stretch:kick(4)
			end
		end

		if note.endedAt then
			local age = clock - note.endedAt
			if note.grade == "Miss" then
				-- the air goes out of it: it droops and drops away
				local u = age / MISS_TIME
				note.scale.target = if u < 0.35 then 0.9 else 0
				fall = full * 1.1 * u * u
				faded = math.clamp(u * 3, 0, 1)
				glow = 0
				if u >= 1 then
					remove(note)
					return
				end
			else
				-- the bubble bursts outwards while the button swells, then vanishes
				local u = age / POP_TIME
				local start = if note.heldFrom then BUBBLE_FULL else BUBBLE_TOUCH
				bubble = start + 0.9 * (1 - (1 - math.min(u * 2, 1)) ^ 3)
				faded = math.clamp(u * 2.2, 0, 1)
				glow = 1 - u
				note.scale.target = if age < 0.1 then 1.2 else 0
				if u >= 1 then
					remove(note)
					return
				end
			end
		else
			note.scale.target = if isNext then 1 + 0.035 * math.sin(clock * 8) else WAITING_SCALE
			if remaining == 0 and not note.touched then
				-- the bubble has reached it: now!
				note.touched = true
				note.scale:kick(5)
				note.stretch:kick(2.5)
			end
			local held = isHold and performance.following()[note.index] == true
			if held then
				if not note.heldFrom then
					note.heldFrom = t
					button:showPicture()
					note.stretch:kick(5)
					note.scale:kick(-5)
				end
				local from = note.heldFrom :: number
				local charge = math.clamp((t - from) / math.max(object.endTime - from, 0.05), 0, 1)
				-- straining: shaking harder and harder while the bubble swells
				local strain = full * (0.012 + 0.04 * charge)
				shakeX = math.noise(clock * 34, 2.5) * 2 * strain
				shakeY = math.noise(clock * 34, 8.5) * 2 * strain
				shakeTurn = math.noise(clock * 28, 5.5) * (6 + 22 * charge)
				squeeze = 0.07 - 0.03 * charge
				bubble = BUBBLE_TOUCH + (BUBBLE_FULL - BUBBLE_TOUCH) * ease(charge)
				quiver = math.sin(clock * (18 + 22 * charge)) * (0.02 + 0.045 * charge)
				glow = 0.6 + 0.4 * charge
				spin = clock * (120 + 700 * charge) % 360
				if math.random() < dt * (12 + 40 * charge) then
					particles:emit(x, y, 1, {
						look = "bubble",
						colors = { note.style.top, note.style.bottom, WHITE },
						size = NumberRange.new(full * 0.06, full * 0.15),
						speed = NumberRange.new(full * 0.6, full * 1.6),
						life = NumberRange.new(0.4, 0.8),
						gravity = -full * 2,
						radius = full * 0.55,
					})
				end
				ringOfDots(note, x, y, full, charge, dt)
			elseif isHold and isNext then
				-- acts out being pressed and held, over and over, until it is
				local beat = clock * 0.9 % 1
				squeeze = 0.07 * ease(math.min(beat / 0.15, (1 - beat) / 0.3, 1))
			end
		end
		if note.endedAt and note.charge then
			ringOfDots(note, x, y, full, 1, dt)
		end

		local scale = math.max(note.scale:step(dt), 0)
		local stretch = math.clamp(note.stretch:step(dt), -MOST_STRETCH, MOST_STRETCH)
		local turn = note.turn:step(dt)
		button:draw({
			x = x + shakeX,
			-- (pressed in: smaller and lower)
			y = y + shakeY + fall + full * squeeze * 0.7,
			size = full * scale * (1 - 1.2 * squeeze),
			wide = 1 + stretch + squeeze * 0.6,
			tall = 1 - stretch - squeeze * 0.6,
			turn = math.clamp(turn, -40, 40) + shakeTurn,
			glow = glow,
			-- the bubble keeps its own size while the button bounces
			bubble = bubble / math.max(scale, 0.35),
			quiver = quiver,
			faded = faded,
			spin = spin,
		})
	end

	local connection = RunService.RenderStepped:Connect(function(dt)
		if not area.Visible then
			return
		end
		clock += dt
		local t = performance:elapsed()

		-- pressed at the wrong moment: the button it was meant for jiggles
		local nudge = performance.nudge()
		if nudge and nudge.at ~= lastNudge then
			lastNudge = nudge.at
			local note = notes[nudge.index]
			if note and not note.endedAt then
				note.stretch:kick(3.5)
				note.turn:kick(200)
			end
		end

		local nextFound = false
		for _, note in notes do
			if note.finished then
				drawTrail(note, t, dt)
				continue
			end
			if t < note.appears - TRAIL_TIME then
				-- (they're in order, apart from a landing's shorter lead)
				continue
			end
			local isNext = not nextFound and note.endedAt == nil
			nextFound = nextFound or isNext
			drawTrail(note, t, dt)
			drawNote(note, isNext, t, dt)
		end
		stage.Position = UDim2.fromOffset(stageX:step(dt), stageY:step(dt))
		particles:step(dt)
	end)

	return function()
		connection:Disconnect()
		stage:Destroy()
	end
end

return NoteField
