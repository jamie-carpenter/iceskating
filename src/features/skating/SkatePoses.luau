-- Every body position a skater holds on the ice, as joint angles in degrees. SkaterPoser blends the
-- body from one to the next, so a position is all that needs describing here, never the way into it.
-- Angles are {x, y, z} from standing straight with the arms hanging down:
--   x: positive swings a limb forward (knees bend with negative), or leans the torso back
--   y: turns left; z: positive swings a limb to the skater's right
-- Skaters here spin and jump anticlockwise: they spin on the left foot and land on the right.
export type Angles = { number }
export type Pose = {
	joints: { [string]: Angles },
	-- legs whose ankle keeps the blade flat on the ice
	level: { string }?,
	-- the foot the body balances over, kept under its middle (the axis of a spin)
	over: string?,
	-- off the ice: the feet aren't held down to it
	airborne: boolean?,
	-- how fast the body moves into it (higher is snappier; default DEFAULT_RATE)
	rate: number?,
}

local SkatePoses = {}

-- set on a player's character to share their pose with everyone
SkatePoses.ATTRIBUTE = "SkatePose"
SkatePoses.DEFAULT_RATE = 8
-- strokes (left then right) per second while skating
local STROKE_RATE = 0.65

local POSES: { [string]: Pose } = {
	-- pushing off the right foot onto the left; Skate alternates this with its mirror image
	StrokeLeft = {
		joints = {
			Root = { -12, 0, 0 }, Waist = { -4, 6, 0 }, Neck = { 12, -4, 0 },
			LeftHip = { 34, 0, 0 }, LeftKnee = { -38, 0, 0 },
			RightHip = { -20, -20, 20 }, RightKnee = { -10, 0, 0 }, RightAnkle = { -30, 0, 0 },
			LeftShoulder = { 0, -25, -48 }, LeftElbow = { 14, 0, 0 },
			RightShoulder = { 0, -25, 48 }, RightElbow = { 14, 0, 0 },
		},
		level = { "Left" },
	},
	-- waiting for the music: toe pointed behind, one arm raised
	Ready = {
		joints = {
			Waist = { 4, 0, 4 }, Neck = { 6, -14, 0 },
			LeftHip = { 2, 0, 0 }, LeftKnee = { -2, 0, 0 },
			RightHip = { -14, -18, -2 }, RightKnee = { -22, 0, 0 }, RightAnkle = { -42, 0, 0 },
			LeftShoulder = { 0, -15, -62 }, LeftElbow = { 18, 0, 0 },
			RightShoulder = { 168, 0, 14 }, RightElbow = { 22, 0, 0 },
		},
		level = { "Left" },
		rate = 5,
	},
	-- the last beat: both arms flung up, chest lifted
	Finish = {
		joints = {
			Waist = { 12, 0, 0 }, Neck = { 12, 0, 0 },
			LeftHip = { 4, 0, 0 }, LeftKnee = { -4, 0, 0 },
			RightHip = { -20, -18, 2 }, RightKnee = { -18, 0, 0 }, RightAnkle = { -42, 0, 0 },
			LeftShoulder = { 0, 0, -142 }, LeftElbow = { 8, 0, 0 },
			RightShoulder = { 0, 0, 142 }, RightElbow = { 8, 0, 0 },
		},
		level = { "Left" },
		rate = 6,
	},
	-- carving to the right, deep over the right knee
	Edge = {
		joints = {
			Root = { -10, 0, 0 }, Waist = { -2, -10, 6 }, Neck = { 10, -14, 0 },
			RightHip = { 42, 0, 0 }, RightKnee = { -54, 0, 0 },
			LeftHip = { -22, 20, -26 }, LeftKnee = { -5, 0, 0 }, LeftAnkle = { -34, 0, 0 },
			LeftShoulder = { 0, 0, -92 }, LeftElbow = { 8, 0, 0 },
			RightShoulder = { 0, 15, 70 }, RightElbow = { 8, 0, 0 },
		},
		level = { "Right" },
	},
	-- jumps
	-- down into the left knee, right leg reaching back to pick
	Prep = {
		joints = {
			Root = { -20, 0, 0 }, Waist = { -4, 10, 0 }, Neck = { 18, -8, 0 },
			LeftHip = { 56, 0, 0 }, LeftKnee = { -62, 0, 0 },
			RightHip = { -22, -10, 2 }, RightKnee = { -10, 0, 0 }, RightAnkle = { -38, 0, 0 },
			LeftShoulder = { 0, -50, -58 }, LeftElbow = { 12, 0, 0 },
			RightShoulder = { 0, -45, 58 }, RightElbow = { 10, 0, 0 },
		},
		level = { "Left" },
		rate = 9,
	},
	-- rotating: arms pulled in tight, ankles crossed
	Air = {
		joints = {
			Neck = { 0, 18, 0 },
			LeftHip = { 2, 0, 5 }, LeftKnee = { -4, 0, 0 }, LeftAnkle = { -42, 0, 0 },
			RightHip = { 12, 0, -7 }, RightKnee = { -8, 0, 0 }, RightAnkle = { -42, 0, 0 },
			LeftShoulder = { 30, -62, 0 }, LeftElbow = { 112, 0, 0 },
			RightShoulder = { 40, 62, 0 }, RightElbow = { 112, 0, 0 },
		},
		airborne = true,
		rate = 16,
	},
	-- a waltz jump's half turn is too short to pull in: it floats in an open split
	AirOpen = {
		joints = {
			Waist = { 4, 0, 0 }, Neck = { 4, 0, 0 },
			LeftHip = { -32, 0, -6 }, LeftKnee = { -12, 0, 0 }, LeftAnkle = { -40, 0, 0 },
			RightHip = { 52, 0, 6 }, RightKnee = { -10, 0, 0 }, RightAnkle = { -40, 0, 0 },
			LeftShoulder = { 0, -40, -78 }, LeftElbow = { 10, 0, 0 },
			RightShoulder = { 0, 10, 78 }, RightElbow = { 10, 0, 0 },
		},
		airborne = true,
		rate = 12,
	},
	-- the landing: backwards on the right foot, left leg long behind, arms open
	Land = {
		joints = {
			Root = { -16, 0, 0 }, Waist = { 8, 0, 0 }, Neck = { 12, 0, 0 },
			RightHip = { 42, 0, 0 }, RightKnee = { -46, 0, 0 },
			LeftHip = { -36, 24, -8 }, LeftKnee = { -5, 0, 0 }, LeftAnkle = { -42, 0, 0 },
			LeftShoulder = { 0, -12, -82 }, LeftElbow = { 6, 0, 0 },
			RightShoulder = { 0, 12, 82 }, RightElbow = { 6, 0, 0 },
		},
		level = { "Right" },
		rate = 12,
	},
	-- a scrappy landing: doubled over, free foot down, arms flailing
	Bobble = {
		joints = {
			Root = { -34, 0, 0 }, Waist = { -14, 8, 0 }, Neck = { 26, 0, 0 },
			RightHip = { 78, 0, 6 }, RightKnee = { -74, 0, 0 },
			LeftHip = { 40, 0, -30 }, LeftKnee = { -52, 0, 0 },
			LeftShoulder = { 0, -20, -112 }, LeftElbow = { 25, 0, 0 },
			RightShoulder = { 0, 40, 66 }, RightElbow = { 30, 0, 0 },
		},
		level = { "Left", "Right" },
		rate = 12,
	},
	-- sat down on the ice, propped on both hands
	Fall = {
		joints = {
			Root = { 24, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { -18, 0, 0 },
			LeftHip = { 112, 0, -12 }, LeftKnee = { -88, 0, 0 }, LeftAnkle = { -40, 0, 0 },
			RightHip = { 72, 0, 16 }, RightKnee = { -8, 0, 0 }, RightAnkle = { -10, 0, 0 },
			LeftShoulder = { -46, 0, -24 }, LeftElbow = { 6, 0, 0 }, LeftWrist = { 45, 0, 0 },
			RightShoulder = { -46, 0, 24 }, RightElbow = { 6, 0, 0 }, RightWrist = { 45, 0, 0 },
		},
		rate = 10,
	},
	-- spins
	-- winding in: arms and free leg wide
	SpinEntry = {
		joints = {
			Root = { -6, 0, 0 }, Waist = { 4, 0, 0 },
			LeftHip = { 24, 0, 0 }, LeftKnee = { -30, 0, 0 },
			RightHip = { 42, -10, 40 }, RightKnee = { -6, 0, 0 }, RightAnkle = { -36, 0, 0 },
			LeftShoulder = { 0, -15, -84 }, LeftElbow = { 8, 0, 0 },
			RightShoulder = { 0, 15, 84 }, RightElbow = { 8, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
	},
	-- snapping out of it: arms flung high, free leg kicked back
	SpinOut = {
		joints = {
			Root = { -6, 0, 0 }, Waist = { 16, 0, 0 }, Neck = { 12, 0, 0 },
			LeftHip = { 20, 0, 0 }, LeftKnee = { -24, 0, 0 },
			RightHip = { -38, -22, 8 }, RightKnee = { -10, 0, 0 }, RightAnkle = { -42, 0, 0 },
			LeftShoulder = { 0, 0, -138 }, LeftElbow = { 6, 0, 0 },
			RightShoulder = { 0, 0, 138 }, RightElbow = { 6, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
		rate = 16,
	},
	TwoFoot = {
		joints = {
			LeftHip = { 8, 0, -3 }, LeftKnee = { -14, 0, 0 },
			RightHip = { 8, 0, 3 }, RightKnee = { -14, 0, 0 },
			LeftShoulder = { 50, -50, -8 }, LeftElbow = { 78, 0, 0 },
			RightShoulder = { 50, 50, 8 }, RightElbow = { 78, 0, 0 },
		},
		level = { "Left", "Right" },
	},
	-- a scratch spin: ankles crossed, arms pulled in
	Upright = {
		joints = {
			Waist = { 3, 0, 0 },
			LeftHip = { 2, 0, 0 }, LeftKnee = { -3, 0, 0 },
			RightHip = { 26, 0, -16 }, RightKnee = { -34, 0, 0 }, RightAnkle = { -30, 0, 0 },
			LeftShoulder = { 34, -62, 0 }, LeftElbow = { 116, 0, 0 },
			RightShoulder = { 44, 62, 0 }, RightElbow = { 116, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
	},
	Sit = {
		joints = {
			Root = { -34, 0, 0 }, Waist = { -16, 0, 0 }, Neck = { 30, 0, 0 },
			LeftHip = { 118, 0, 0 }, LeftKnee = { -118, 0, 0 },
			RightHip = { 112, -14, 6 }, RightKnee = { -6, 0, 0 }, RightAnkle = { -30, 0, 0 },
			LeftShoulder = { 92, 0, 10 }, LeftElbow = { 10, 0, 0 },
			RightShoulder = { 92, 0, -2 }, RightElbow = { 10, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
		rate = 6,
	},
	Camel = {
		joints = {
			Root = { -80, 0, 0 }, Waist = { 14, 0, 0 }, Neck = { 34, 0, 0 },
			LeftHip = { 80, 0, 0 }, LeftKnee = { -4, 0, 0 },
			RightHip = { -14, -20, 2 }, RightKnee = { -3, 0, 0 }, RightAnkle = { -42, 0, 0 },
			LeftShoulder = { 0, 25, -86 }, LeftElbow = { 4, 0, 0 },
			RightShoulder = { 0, -25, 86 }, RightElbow = { 4, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
		rate = 6,
	},
	Layback = {
		joints = {
			Root = { 8, 0, 0 }, Waist = { 40, 0, 0 }, Neck = { 26, 0, 0 },
			LeftHip = { -2, 0, 0 }, LeftKnee = { -10, 0, 0 },
			RightHip = { -46, -24, 12 }, RightKnee = { -58, 0, 0 }, RightAnkle = { -38, 0, 0 },
			LeftShoulder = { 150, -30, -22 }, LeftElbow = { 42, 0, 0 },
			RightShoulder = { 150, 30, 22 }, RightElbow = { 42, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
		rate = 6,
	},
	-- the free leg pulled up behind the head, held in both hands
	Biellmann = {
		joints = {
			Root = { -14, 0, 0 }, Waist = { 34, 0, 0 }, Neck = { 4, 0, 0 },
			LeftHip = { 14, 0, 0 }, LeftKnee = { -4, 0, 0 },
			RightHip = { -128, 0, -6 }, RightKnee = { -50, 0, 0 }, RightAnkle = { -36, 0, 0 },
			LeftShoulder = { 188, 0, 12 }, LeftElbow = { 18, 0, 0 },
			RightShoulder = { 188, 0, -12 }, RightElbow = { 18, 0, 0 },
		},
		level = { "Left" },
		over = "Left",
		rate = 5,
	},
}

-- moves made of other poses over time
local MOVING = { Skate = true }

local function swapSide(name: string): string
	if string.sub(name, 1, 4) == "Left" then
		return "Right" .. string.sub(name, 5)
	elseif string.sub(name, 1, 5) == "Right" then
		return "Left" .. string.sub(name, 6)
	end
	return name
end

local function mirror(pose: Pose): Pose
	local joints = {}
	for name, angles in pose.joints do
		joints[swapSide(name)] = { angles[1], -angles[2], -angles[3] }
	end
	local level = {}
	for _, side in pose.level or {} do
		table.insert(level, swapSide(side))
	end
	return { joints = joints, level = level, rate = pose.rate, airborne = pose.airborne }
end
POSES.StrokeRight = mirror(POSES.StrokeLeft)

function SkatePoses.isPose(name: unknown): boolean
	return type(name) == "string" and (POSES[name] ~= nil or MOVING[name] ~= nil)
end

-- The position to hold `clock` seconds into the pose called `name`.
function SkatePoses.get(name: string, clock: number): Pose
	if name == "Skate" then
		return if clock * STROKE_RATE % 1 < 0.5 then POSES.StrokeLeft else POSES.StrokeRight
	end
	return POSES[name] or POSES.StrokeLeft
end

return SkatePoses
