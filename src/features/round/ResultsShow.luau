-- The results reveal on this client, alongside the server stepping skaters onto the podium: a
-- broadcast shot of the podium slowly pushing in, a drumroll into each of 3rd, 2nd and 1st place
-- (RevealTimeline), applause on each, and the fanfare and confetti for the winner. start() returns a
-- function that stops it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BroadcastCamera = require(ReplicatedStorage.Source.Features.Performance.BroadcastCamera)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local RevealTimeline = require(ReplicatedStorage.Source.Features.Round.RevealTimeline)
local RhythmAudio = require(ReplicatedStorage.Source.Features.Performance.RhythmAudio)

-- the shot: from this far out past the watchers' side of the rink and this high, aimed this high
-- above the ice at the podium (low enough that the podium sits above the caption along the bottom
-- of the screen), zooming from the first field of view to the second by the winner's reveal
local CAMERA_BACK = 6
local CAMERA_HEIGHT = 7
local AIM_HEIGHT = 3.5
local FOV_FROM = 34
local FOV_TO = 27
-- confetti over the winner: how high above their step it bursts and how many pieces
local CONFETTI_HEIGHT = 9
local CONFETTI_COUNT = 220
local CONFETTI_COLORS = { "FF7EB6", "FFC83D", "7CC8FF", "B58CFF", "6EE7B7", "FFFFFF" }

local ResultsShow = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- A burst of confetti above the winner's step, cleaned up once it has all fallen.
local function confetti()
	local podium = workspace:FindFirstChild("RoundPodium")
	local step = podium and podium:FindFirstChild("Step1")
	if not step or not step:IsA("BasePart") then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "Confetti"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(6, 0.2, 6)
	anchor.CFrame = step.CFrame + Vector3.new(0, CONFETTI_HEIGHT, 0)

	local keypoints = {}
	for i, hex in CONFETTI_COLORS do
		keypoints[i] = ColorSequenceKeypoint.new((i - 1) / (#CONFETTI_COLORS - 1), Color3.fromHex(hex))
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(55, 55)
	emitter.Speed = NumberRange.new(14, 26)
	emitter.Acceleration = Vector3.new(0, -22, 0)
	emitter.Drag = 1.6
	emitter.Lifetime = NumberRange.new(3, 4.5)
	emitter.Size = NumberSequence.new(0.3)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.Color = ColorSequence.new(keypoints)
	emitter.LightEmission = 0.2
	emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = anchor
	anchor.Parent = workspace
	emitter:Emit(CONFETTI_COUNT)
	task.delay(6, function()
		anchor:Destroy()
	end)
end

-- Runs the show for a Results phase that started at server time `startedAt`, with `places` skaters
-- placed.
function ResultsShow.start(startedAt: number, places: number): () -> ()
	local stopped = false
	local function at(time: number, run: () -> ())
		local delay = startedAt + time - now()
		-- joined partway through: only what's still to come
		if delay < 0 then
			return
		end
		task.delay(delay, function()
			if not stopped then
				run()
			end
		end)
	end

	for place = math.min(places, 3), 1, -1 do
		local winner = place == 1
		at(RevealTimeline.rollAt(place), function()
			RhythmAudio.play(if winner then "roll" else "rollShort")
		end)
		at(RevealTimeline.reveal[place], function()
			if winner then
				RhythmAudio.stop("roll")
				RhythmAudio.play("fanfare")
				confetti()
			end
			RhythmAudio.play("applause")
		end)
	end

	-- the podium shot (BroadcastCamera glides in from the rink)
	local stopShot = function() end
	local rink = CollectionService:GetTagged(GameConfig.performance.rinkTag)[1]
	if rink and rink:IsA("BasePart") then
		local ice = rink.CFrame * CFrame.new(0, rink.Size.Y / 2, 0)
		local eye = (ice * CFrame.new(0, CAMERA_HEIGHT, -(rink.Size.Z / 2 + CAMERA_BACK))).Position
		local aim = (ice * CFrame.new(0, AIM_HEIGHT, 0)).Position
		local shot = CFrame.lookAt(eye, aim)
		stopShot = BroadcastCamera.start(function()
			local progress = math.clamp((now() - startedAt) / RevealTimeline.reveal[1], 0, 1)
			-- eased, so the push-in starts and settles gently
			local eased = progress * progress * (3 - 2 * progress)
			return shot, FOV_FROM + (FOV_TO - FOV_FROM) * eased
		end)
	end

	return function()
		if stopped then
			return
		end
		stopped = true
		RhythmAudio.stop("roll")
		stopShot()
	end
end

return ResultsShow
