-- The one scripted camera for the rink broadcast: whoever needs a shot (following a skater, the
-- podium, a wide view of the rink) hands it a shot, and the camera glides from wherever it is into
-- the new shot instead of cutting. Between shots it can hold a standby shot (setStandby) so a run
-- of routines and the results flow on as one broadcast; with no shot and no standby it glides back
-- to where the player's own camera was and gives it back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraFx = require(ReplicatedStorage.Source.Core.Platform.CameraFx)

local BIND_NAME = "BroadcastCamera"
-- above the face camera's priority so it wins if a window was open
local PRIORITY = Enum.RenderPriority.Camera.Value + 2
-- seconds to glide from one shot into the next
local BLEND_TIME = 1.2
-- the player's camera, given back: this far from the point it orbits, which is this far above the
-- character's root (the default camera's own zoom and focus, so it takes over without a jump)
local HOME_DISTANCE = 12.5
local HOME_FOCUS_RISE = 1.5

-- A shot: given the frame time, where the camera should be and its field of view.
export type Shot = (dt: number) -> (CFrame, number)

local player = Players.LocalPlayer

local BroadcastCamera = {}

-- the shots asked for, latest last; the latest one is on air
local shots: { { shot: Shot } } = {}
local standby: Shot? = nil
-- what's on air, and the glide into it
local onAir: Shot? = nil
local blendFrom: { cframe: CFrame, fov: number }? = nil
local blendStart = 0
-- how the player's camera was, to give it back: its type, field of view and which way it looked
local saved: { cameraType: Enum.CameraType, fov: number, look: Vector3 }? = nil

local function getRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Where the player's own camera goes back to: behind their character, looking the way it looked.
-- (Not where it was: the character may have been moved since, ahead of the camera.)
local function homeCFrame(look: Vector3): (CFrame?, Vector3?)
	local root = getRoot()
	if not root then
		return nil, nil
	end
	local focus = root.Position + Vector3.new(0, HOME_FOCUS_RISE, 0)
	return CFrame.lookAt(focus - look * HOME_DISTANCE, focus), focus
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the glide back to the player's camera, while one is under way
local returning: Shot? = nil

local function release()
	RunService:UnbindFromRenderStep(BIND_NAME)
	returning = nil
	local camera = workspace.CurrentCamera
	if saved then
		camera.FieldOfView = saved.fov
		local home, focus = homeCFrame(saved.look)
		if home and focus then
			camera.CFrame = home
			camera.Focus = CFrame.new(focus)
		end
		camera.CameraType = saved.cameraType
	end
	saved = nil
	onAir = nil
	blendFrom = nil
end

local function step(dt: number)
	local current = if #shots > 0 then shots[#shots].shot elseif standby then standby else returning
	if not current then
		return
	end
	local camera = workspace.CurrentCamera
	if current == returning and current == onAir and not blendFrom then
		-- back where the player's camera was: hand it over
		release()
		return
	end
	if current ~= onAir then
		-- a new shot: glide into it from wherever the camera is
		onAir = current
		blendFrom = { cframe = camera.CFrame, fov = CameraFx.baseFov() }
		blendStart = os.clock()
	end
	local cframe, fov = current(dt)
	local from = blendFrom
	if from then
		local alpha = ease((os.clock() - blendStart) / BLEND_TIME)
		if alpha >= 1 then
			blendFrom = nil
		else
			cframe = from.cframe:Lerp(cframe, alpha)
			fov = from.fov + (fov - from.fov) * alpha
		end
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = cframe
	camera.FieldOfView = fov
end

local function update()
	local active = #shots > 0 or standby ~= nil
	if active and not saved then
		local camera = workspace.CurrentCamera
		-- level, so the player isn't handed back a camera pointing at the sky or their feet
		local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local look = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
		saved = {
			cameraType = camera.CameraType,
			fov = CameraFx.baseFov(),
			look = (look - Vector3.new(0, 0.25, 0)).Unit,
		}
		RunService:BindToRenderStep(BIND_NAME, PRIORITY, step)
	elseif active and returning then
		-- something went on air again before the glide back finished
		returning = nil
	elseif not active and saved and not returning then
		-- glide back to the player's own camera, then hand it over
		local back = saved
		returning = function(): (CFrame, number)
			local home = homeCFrame(back.look)
			return home or workspace.CurrentCamera.CFrame, back.fov
		end
	end
end

-- Puts `shot` on air (gliding into it) until the returned function is called.
function BroadcastCamera.start(shot: Shot): () -> ()
	local entry = { shot = shot }
	table.insert(shots, entry)
	update()
	return function()
		local index = table.find(shots, entry)
		if index then
			table.remove(shots, index)
			update()
		end
	end
end

-- The shot to hold between shots (nil to give the camera back once nothing is on air).
function BroadcastCamera.setStandby(shot: Shot?): ()
	standby = shot
	update()
end

return BroadcastCamera
