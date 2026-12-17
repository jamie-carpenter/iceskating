-- Which position (SkatePoses) the body holds through each kind of spin: winding in with the arms
-- and free leg wide, then the spin's own position, changing every so often in a combination.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)

-- seconds of winding in
local ENTRY_TIME = 0.45
-- a combination spin changes position this often (seconds)
local COMBINATION_STEP = 1.3
local COMBINATION: { TrickCatalog.SpinPose } = { "Camel", "Sit", "Upright" }

local SpinPoses = {}

-- The position `t` seconds into a spin of kind `pose`.
function SpinPoses.get(pose: TrickCatalog.SpinPose, t: number): string
	if t < ENTRY_TIME then
		return "SpinEntry"
	elseif pose == "Combination" then
		return COMBINATION[math.floor((t - ENTRY_TIME) / COMBINATION_STEP) % #COMBINATION + 1]
	end
	return pose
end

return SpinPoses
