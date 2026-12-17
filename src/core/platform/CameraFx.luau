-- Springy camera effects laid over whatever is moving the camera: zoom punches, shakes, a slow
-- squeeze while something is being held, and a sway and push-in while spinning. Nothing here places
-- the camera; each frame it only bends what the frame's real camera set up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Spring = require(ReplicatedStorage.Source.Core.UI.Spring)

local BIND_NAME = "CameraFx"
-- after every camera (BroadcastCamera is at Camera + 2)
local PRIORITY = Enum.RenderPriority.Camera.Value + 3
-- how far each effect zooms in at its fullest (1 is nearly three times closer), and the limits
local HOLD_ZOOM = 0.22
local SPIN_ZOOM = 0.16
local ZOOM_LIMIT = 0.45
-- how far the camera rocks in a full-speed spin (degrees), and how often (times a second)
local SPIN_ROLL = 3.5
local SPIN_ROCKS = 0.7
-- shake: how far at its worst, as a share of the view, how fast, and how quickly it dies down
local SHAKE_SIZE = 0.03
local SHAKE_SPEED = 22
local SHAKE_FADE = 2.4
-- too little to see
local STILL = 0.0005

local CameraFx = {}

local zoom = Spring.new(0, 2.6, 0.32)
local roll = Spring.new(0, 1.8, 0.28)
local shaking = 0
local held = 0
local spinning = 0
local clock = 0
local bound = false
-- the field of view we last set, and the one underneath it
local lastFov: number? = nil
local underFov = 70

-- The camera's field of view without these effects.
function CameraFx.baseFov(): number
	local fov = workspace.CurrentCamera.FieldOfView
	return if lastFov and math.abs(fov - lastFov) < 0.001 then underFov else fov
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local base = CameraFx.baseFov()
	clock += dt
	shaking = math.max(0, shaking - SHAKE_FADE * shaking * dt - 0.05 * dt)
	zoom.target = HOLD_ZOOM * held + SPIN_ZOOM * spinning
	roll.target = SPIN_ROLL * spinning * math.sin(clock * 2 * math.pi * SPIN_ROCKS)
	zoom:step(dt)
	roll:step(dt)

	local shake = shaking + 0.35 * held * held
	local busy = math.abs(zoom.value) + math.abs(zoom.velocity) + math.abs(roll.value) / 60 + shake
	if busy < STILL and held == 0 and spinning == 0 then
		if lastFov then
			camera.FieldOfView = base
			lastFov = nil
		end
		return
	end

	underFov = base
	local fov = math.clamp(base * math.exp(-math.clamp(zoom.value, -ZOOM_LIMIT, ZOOM_LIMIT)), 5, 110)
	camera.FieldOfView = fov
	lastFov = camera.FieldOfView

	local turn = CFrame.Angles(0, 0, math.rad(roll.value))
	if camera.CameraType == Enum.CameraType.Scriptable then
		-- (the player's own camera steers by where it was looking, so it's only rolled, never turned)
		local size = math.rad(fov) * SHAKE_SIZE * shake
		turn *= CFrame.Angles(
			math.noise(clock * SHAKE_SPEED, 1.5) * size,
			math.noise(clock * SHAKE_SPEED, 7.5) * size,
			math.noise(clock * SHAKE_SPEED, 13.5) * size
		)
	end
	camera.CFrame *= turn
end

local function wake()
	if not bound then
		bound = true
		RunService:BindToRenderStep(BIND_NAME, PRIORITY, step)
	end
end

-- Snaps the zoom in (or out, if negative) and lets it bounce back. 1 is a gentle bump.
function CameraFx.punch(strength: number): ()
	wake()
	zoom:kick(strength)
end

-- Tips the camera over (degrees a second) and lets it rock back.
function CameraFx.tilt(strength: number): ()
	wake()
	roll:kick(strength)
end

-- 0 to 1: shakes the camera, dying down by itself.
function CameraFx.shake(strength: number): ()
	wake()
	shaking = math.min(1, shaking + strength)
end

-- 0 to 1: how far through being held something is; the view closes in and trembles.
function CameraFx.setHeld(amount: number): ()
	if amount ~= held then
		wake()
		held = math.clamp(amount, 0, 1)
	end
end

-- 0 to 1: how fast a spin is going; the view closes in and rocks.
function CameraFx.setSpin(amount: number): ()
	if amount ~= spinning then
		wake()
		spinning = math.clamp(amount, 0, 1)
	end
end

return CameraFx
