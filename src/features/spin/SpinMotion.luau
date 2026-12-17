-- Spins the local skater's body in the middle of a spin pad: turning at the spin's speed in the
-- spin's position (SpinPoses), rocking as it wobbles, and sitting down on the ice for a fall. It runs on the skater's own client, which owns their character, so everyone else sees
-- it through replication.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterUtils = require(ReplicatedStorage.Source.Core.Util.CharacterUtils)
local SkaterPoser = require(ReplicatedStorage.Source.Features.Skating.SkaterPoser)
local SkaterMotion = require(ReplicatedStorage.Source.Features.Performance.SkaterMotion)
local SpinPoses = require(ReplicatedStorage.Source.Features.Spin.SpinPoses)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)

local WOBBLE_ROLL = math.rad(16)
local WOBBLE_RATE = 18

export type Pose = {
	-- rotations per second
	rate: number,
	-- 0 (steady) to 1
	wobble: number,
	fallen: boolean,
}

local SpinMotion = {}

-- The world height of the top of `part`, whatever way it is turned (a spin pad is a cylinder lying
-- on its side, so its Size.Y isn't its height).
function SpinMotion.topOf(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	local height = math.abs(cf.RightVector.Y) * size.X
		+ math.abs(cf.UpVector.Y) * size.Y
		+ math.abs(cf.LookVector.Y) * size.Z
	return part.Position.Y + height / 2
end

-- Starts spinning `character` on `pad` in `spinPose`, moved by `pose()` each frame. Returns a
-- function that stops and hands the body back.
function SpinMotion.start(
	character: Model,
	pad: BasePart,
	spinPose: TrickCatalog.SpinPose,
	pose: () -> Pose
): () -> ()
	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return function() end
	end
	-- the root's height over the feet (custom rigs don't keep HipHeight right)
	local hipHeight = CharacterUtils.rootHeight(character) or humanoid.HipHeight + root.Size.Y / 2
	local top = Vector3.new(pad.Position.X, SpinMotion.topOf(pad), pad.Position.Z)
	local _, startYaw = root.CFrame:ToOrientation()
	local yaw = startYaw
	local clock = 0
	-- how long it has been turning
	local spinningFor = 0

	humanoid.PlatformStand = true

	local connection = RunService.PreSimulation:Connect(function(dt)
		local current = pose()
		clock += dt
		local roll = 0
		if current.fallen then
			SkaterPoser.set(character, "Fall")
		elseif current.rate > 0 then
			spinningFor += dt
			yaw += current.rate * 2 * math.pi * dt
			roll = WOBBLE_ROLL * current.wobble * math.sin(clock * WOBBLE_RATE)
			SkaterPoser.set(character, SpinPoses.get(spinPose, spinningFor))
		else
			-- waiting to start, or coming out of it
			SkaterPoser.set(character, if spinningFor > 0 then "SpinOut" else "Ready")
		end

		-- rock about the skate, so it stays on the ice
		local lift = SkaterMotion.ROLL_LIFT * math.abs(math.sin(roll))
		root.CFrame = CFrame.new(top + Vector3.new(0, lift, 0))
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(0, 0, roll)
			* CFrame.new(0, hipHeight, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	return function()
		connection:Disconnect()
		SkaterPoser.set(character, nil)
		if humanoid.Parent then
			humanoid.PlatformStand = false
		end
		if root.Parent then
			-- stand back up where they were spinning, facing the way they ended
			root.CFrame = CFrame.new(top + Vector3.new(0, hipHeight, 0)) * CFrame.Angles(0, yaw, 0)
		end
	end
end

return SpinMotion
