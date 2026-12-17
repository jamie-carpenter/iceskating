-- TV-broadcast camera that follows the performer, for everyone (performer included) while a routine
-- runs: a raised camera on a dolly along the rink's long side tracks the skater sideways, with a
-- long lens that zooms so they stay the same size in frame wherever they are on the ice (wider in
-- the air, to keep a jump in shot). Aim leads the skater a little in the way they're going, and the
-- camera carries a touch of operator sway. The shots go on air through BroadcastCamera, which glides
-- between them; there's also a wide shot of the whole rink for between routines.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BroadcastCamera = require(ReplicatedStorage.Source.Features.Performance.BroadcastCamera)

-- the dolly: this far out from the long side's boards and this high above the ice
local RAIL_OFFSET = 9
local RAIL_HEIGHT = 8
-- how far the dolly follows the skater along the rink (1 keeps level with them; less lets the lens
-- pan to them), and how far past the rink's ends it can roll
local DOLLY_FOLLOW = 0.8
local DOLLY_OVERHANG = 4
-- the height of the shot at the skater (studs of the scene filling the frame top to bottom), plus
-- this much per stud they're off the ice
local FRAME_HEIGHT = 10
local FRAME_PER_LIFT = 1.4
local MIN_FOV = 14
local MAX_FOV = 42
-- aim this far up from the skater's root, and this many seconds ahead of where they're going
local AIM_RISE = 0.5
local LEAD_TIME = 0.35
-- how quickly (per second) the dolly, the aim, the zoom and the measured velocity catch up: the
-- dolly is slow and heavy, the pan quick, the zoom in between
local DOLLY_RATE = 1.5
local AIM_RATE = 6
local ZOOM_RATE = 2.5
local VELOCITY_RATE = 4
-- operator sway: radians of wobble, and how fast it drifts
local SWAY = 0.004
local SWAY_SPEED = 0.35
-- the wide shot: from this far back past the dolly side and this high, aimed at the middle of the
-- ice, slowly drifting along the rink
local WIDE_BACK = 18
local WIDE_HEIGHT = 14
local WIDE_FOV = 48
local WIDE_DRIFT = 5
local WIDE_DRIFT_SPEED = 0.08

-- Moves `current` toward `goal` at `rate` per second, the same at any frame rate.
local function approach<T>(current: T, goal: T, rate: number, dt: number): T
	local alpha = 1 - math.exp(-rate * dt)
	return (current :: any) + ((goal :: any) - (current :: any)) * alpha
end

local WatchCamera = {}

-- Rink space: x along the long side, z across it (the dolly side at -z), y up from the ice. Returns
-- it and the rink's half length and half width.
local function rinkSpace(rink: BasePart): (CFrame, number, number)
	local ice = rink.CFrame * CFrame.new(0, rink.Size.Y / 2, 0)
	local halfLong, halfWide = rink.Size.X / 2, rink.Size.Z / 2
	if rink.Size.Z > rink.Size.X then
		ice *= CFrame.Angles(0, math.pi / 2, 0)
		halfLong, halfWide = halfWide, halfLong
	end
	return ice, halfLong, halfWide
end

-- The shot following `subject` (the performer's character) on `rink`.
function WatchCamera.shot(rink: BasePart, subject: () -> Model?): BroadcastCamera.Shot
	local ice, halfLong, halfWide = rinkSpace(rink)
	local railZ = -(halfWide + RAIL_OFFSET)

	local function skaterAt(): Vector3
		-- the root, not the pivot: a skater's pivot can sit at their feet
		local model = subject()
		local body = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
		local position = if body and body:IsA("BasePart") then body.Position elseif model then model:GetPivot().Position else nil
		return if position then ice:PointToObjectSpace(position) else Vector3.zero
	end

	-- start framed on the skater (BroadcastCamera glides the camera in)
	local last = skaterAt()
	local ground = last.Y
	local velocity = Vector3.zero
	local dollyX = math.clamp(last.X * DOLLY_FOLLOW, -halfLong - DOLLY_OVERHANG, halfLong + DOLLY_OVERHANG)
	local aim = last + Vector3.new(0, AIM_RISE, 0)
	local fov = MAX_FOV
	local seed = math.random() * 100
	local clock = 0

	local snap = true
	return function(dt: number): (CFrame, number)
		clock += dt
		local at = skaterAt()
		if dt > 0 then
			velocity = approach(velocity, (at - last) / dt, VELOCITY_RATE, dt)
		end
		last = at
		-- the lowest the root has been is standing on the ice; above it they're in the air
		ground = math.min(ground, at.Y)
		local lift = math.max(at.Y - ground, 0)

		local lead = Vector3.new(velocity.X, 0, velocity.Z) * LEAD_TIME
		local aimGoal = at + lead + Vector3.new(0, AIM_RISE, 0)
		local dollyGoal = math.clamp(at.X * DOLLY_FOLLOW, -halfLong - DOLLY_OVERHANG, halfLong + DOLLY_OVERHANG)
		if snap then
			aim, dollyX = aimGoal, dollyGoal
		else
			aim = approach(aim, aimGoal, AIM_RATE, dt)
			dollyX = approach(dollyX, dollyGoal, DOLLY_RATE, dt)
		end

		local eye = Vector3.new(dollyX, RAIL_HEIGHT, railZ)
		local distance = (aim - eye).Magnitude
		local height = FRAME_HEIGHT + lift * FRAME_PER_LIFT
		local fovGoal = math.clamp(math.deg(2 * math.atan(height / 2 / distance)), MIN_FOV, MAX_FOV)
		fov = if snap then fovGoal else approach(fov, fovGoal, ZOOM_RATE, dt)
		snap = false

		local sway = CFrame.Angles(
			math.noise(clock * SWAY_SPEED, seed) * SWAY,
			math.noise(clock * SWAY_SPEED, seed + 10) * SWAY,
			0
		)
		return ice * CFrame.lookAt(eye, aim) * sway, fov
	end
end

-- A wide shot of the whole of `rink`, slowly drifting, for between routines.
function WatchCamera.wideShot(rink: BasePart): BroadcastCamera.Shot
	local ice, _, halfWide = rinkSpace(rink)
	local clock = 0
	return function(dt: number): (CFrame, number)
		clock += dt
		local drift = math.sin(clock * WIDE_DRIFT_SPEED * 2 * math.pi) * WIDE_DRIFT
		local eye = Vector3.new(drift, WIDE_HEIGHT, -(halfWide + WIDE_BACK))
		return ice * CFrame.lookAt(eye, Vector3.new(drift * 0.5, 0, 0)), WIDE_FOV
	end
end

-- Watches `subject` on `rink` until the returned function is called.
function WatchCamera.start(rink: BasePart, subject: () -> Model?): () -> ()
	return BroadcastCamera.start(WatchCamera.shot(rink, subject))
end

return WatchCamera
