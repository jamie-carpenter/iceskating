-- Moves the local performer's body through their program: stroking around an oval on the rink, each
-- jump skated at its segment and reacted to by its outcome (a clean landing, a wobble for a bobble,
-- sitting down on the ice for a fall), and each spin turned on the spot wherever the skater is, at
-- the speed of their spin minigame, with a deep carved edge between them. This carries the whole
-- body along and turns it; SkaterPoser holds its arms and legs. A player's motion runs on their own client, which owns their
-- character, so everyone else sees it through replication; a bot's runs on every client (the server
-- holds the bot still meanwhile), so it is as smooth for everyone. On a client it updates each
-- rendered frame, just before the camera, so the camera never sees the body a frame behind.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterUtils = require(ReplicatedStorage.Source.Core.Util.CharacterUtils)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local RoutineChart = require(ReplicatedStorage.Source.Features.Performance.RoutineChart)
local SkaterPoser = require(ReplicatedStorage.Source.Features.Skating.SkaterPoser)
local SpinPoses = require(ReplicatedStorage.Source.Features.Spin.SpinPoses)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)

local SPIN = GameConfig.spin

-- oval laps per 15 seconds of program
local LAP_RATE = 1.1 / 15
-- share of a jump's time from takeoff spent in the air; the rest is the landing / reaction
local ACTION_SHARE = RoutineChart.LANDING_SHARE
-- the shape of a jump's arc: higher rises and drops faster and hangs longer at the top (2 is a plain
-- arc)
local HANG = 2.8
-- how fast a jump's height settles to how good the takeoff was
local POWER_RATE = 14
-- jump height: a base, and more for each turn in the air
local JUMP_HEIGHT = 2.2
local HEIGHT_PER_TURN = 0.5
local BOBBLE_ROLL = math.rad(14)
-- share of the landing reaction a fallen skater stays down for
local DOWN_SHARE = 0.75
-- before a jump (seconds): when the skater turns to glide backwards into it, how long the turn
-- takes, and when they bend into the takeoff. A jump with a half turn in it takes off forwards
local TURN_BEFORE = 1
local TURN_TIME = 0.5
local PREP_BEFORE = 0.45
-- how far through the air the skater opens out of it, ready to land
local OPEN_AT = 0.86
local WOBBLE_ROLL = math.rad(16)
local WOBBLE_RATE = 18
-- seconds before a spin segment ends that a fallen skater gets back up
local GET_UP_TIME = 0.6
-- how fast the body turns back to face along the path after a spin
local UNWIND_RATE = 6
-- edge work: how far the skater leans into the curve, and how much faster they carve
local EDGE_LEAN = math.rad(28)
local EDGE_SPEED = 1.4
-- a bot's jumps are this strong
local BOT_POWER = 1.1
-- and it spins this many rotations a second
local BOT_SPIN_RATE = 2.6
-- a spin that hasn't turned by this far in (seconds) is over, not starting
local SPIN_START = 0.5
-- before the camera (which binds at Camera + 2), after input
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value - 1

-- How a spin segment is going, from the spin minigame.
export type SpinPose = {
	-- rotations per second
	rate: number,
	-- 0 (steady) to 1
	wobble: number,
	fallen: boolean,
}

local SkaterMotion = {}

-- the body rolls about the middle of its stance, which dips one foot; it's lifted by this (studs per
-- unit of sine) to keep that out of the ice
SkaterMotion.ROLL_LIFT = 0.42

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Height offset and yaw for a jump `u` (0 to 1) of the way through its time in the air: a half turn
-- for a waltz jump up to four and a half for a quadruple axel.
local function jumpPose(trick, u: number): (number, number)
	local action = math.clamp(u / ACTION_SHARE, 0, 1)
	local height = JUMP_HEIGHT + HEIGHT_PER_TURN * trick.turns
	return height * (1 - math.abs(2 * action - 1) ^ HANG), trick.turns * 2 * math.pi * ease(action)
end

-- The reaction after a jump, `v` (0 to 1) of the way through it: the pose and the body's roll.
local function reactionPose(outcome: RoutineChart.Outcome, v: number): (string, number)
	if outcome == "Fall" then
		return if v < DOWN_SHARE then "Fall" else "Bobble", 0
	elseif outcome == "Bobble" then
		return "Bobble", BOBBLE_ROLL * math.sin(v * math.pi * 4) * (1 - v)
	end
	return "Land", 0
end

-- Starts driving `character` through `chart`, timed from `startTime` (server time). `outcomeFor`
-- gives a jump's outcome once it is known; `spinPoseFor` how a spin segment is going (nil before
-- it starts); `powerFor` how high a jump goes next to a plain one. Returns a function that stops and hands the body back.
function SkaterMotion.start(
	character: Model,
	rink: BasePart,
	chart: RoutineChart.Chart,
	startTime: number,
	outcomeFor: (number) -> RoutineChart.Outcome?,
	spinPoseFor: (number) -> SpinPose?,
	powerFor: (number) -> number
): () -> ()
	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return function() end
	end
	local top, radiusX, radiusZ = RoutineChart.rinkPath(rink)
	-- the root's height over the feet, measured while they still stand at the start
	local hipHeight = CharacterUtils.rootHeight(character) or humanoid.HipHeight + root.Size.Y / 2
	local angularSpeed = LAP_RATE * 2 * math.pi
	local angle = RoutineChart.START_ANGLE
	local lastTime: number? = nil
	-- extra turn left over from spins and jumps, unwound while gliding
	local spinYaw = 0
	-- the turn of the jump being skated
	local jumpYaw = 0
	-- how strong that jump was
	local power = 1
	local clock = 0

	humanoid.PlatformStand = true

	local function step(frameDt: number)
		local t = math.min(workspace:GetServerTimeNow() - startTime, chart.length)
		local dt = if lastTime then math.max(t - lastTime, 0) else 0
		lastTime = t
		clock += frameDt

		local segment, index = RoutineChart.segmentAt(chart, t)
		local spinning = segment ~= nil and segment.kind == "Spin"
		-- whether a spin is turning the body this frame
		local turning = false

		-- glide along the oval, except while spinning on the spot or before the start
		if t > 0 and not spinning then
			angle += angularSpeed * dt * (if segment and segment.kind == "Edge" then EDGE_SPEED else 1)
		end
		local offset = Vector3.new(radiusX * math.cos(angle), 0, radiusZ * math.sin(angle))
		local tangent = Vector3.new(-radiusX * math.sin(angle), 0, radiusZ * math.cos(angle)).Unit
		local position = (top * CFrame.new(offset)).Position
		local facing = top:VectorToWorldSpace(tangent)

		local height, roll = 0, 0
		local pose = if t <= 0 then "Ready" elseif t >= chart.length then "Finish" else "Skate"
		local jumping = false
		if segment and segment.kind == "Edge" then
			-- carve a deep edge: lean in towards the middle of the rink (to the right), then come up
			local u = (t - segment.start) / (segment.finish - segment.start)
			local depth = math.sin(math.pi * math.clamp(u, 0, 1))
			roll = -EDGE_LEAN * depth
			pose = "Edge"
		end
		if segment and index and segment.kind == "Jump" and t >= segment.takeoff - TURN_BEFORE then
			local trick = segment.trick :: TrickCatalog.Trick
			jumping = true
			-- every landing is backwards, so a jump of whole turns has to take off backwards too
			local backwards = trick.turns % 1 == 0
			local entry = if backwards
				then math.pi * ease((t - (segment.takeoff - TURN_BEFORE)) / TURN_TIME)
				else 0
			local u = (t - segment.takeoff) / (segment.finish - segment.takeoff)
			local turned
			height, turned = jumpPose(trick, u)
			-- the grade can come in a moment after takeoff, so ease into it
			power += (powerFor(index) - power) * (1 - math.exp(-POWER_RATE * frameDt))
			height *= power
			jumpYaw = entry + turned
			if u >= ACTION_SHARE then
				pose, roll = reactionPose(outcomeFor(index) or "Clean", (u - ACTION_SHARE) / (1 - ACTION_SHARE))
			elseif u >= ACTION_SHARE * OPEN_AT then
				-- opening up to land
				pose = "Land"
			elseif u >= 0 then
				pose = if trick.turns < 1 then "AirOpen" else "Air"
			elseif t >= segment.takeoff - PREP_BEFORE then
				pose = "Prep"
			end
		end
		if not jumping then
			spinYaw += jumpYaw
			jumpYaw = 0
		end
		if spinning and index then
			local spin = segment :: RoutineChart.Segment
			local state = spinPoseFor(index)
			local into = t - spin.start
			if state and state.fallen then
				pose = if spin.finish - t > GET_UP_TIME then "Fall" else "Bobble"
			elseif state and (state.rate > 0 or into < SPIN_START) then
				turning = true
				spinYaw += state.rate * 2 * math.pi * dt
				roll = WOBBLE_ROLL * state.wobble * math.sin(clock * WOBBLE_RATE)
				pose = SpinPoses.get(if spin.trick then spin.trick.pose else "TwoFoot", into)
			else
				pose = if into < SPIN_START then "SpinEntry" else "SpinOut"
			end
		end
		if not turning then
			-- turn back to face along the path (the nearest whole turn, so it doesn't spin backwards)
			local whole = math.round(spinYaw / (2 * math.pi)) * 2 * math.pi
			spinYaw = whole + (spinYaw - whole) * math.exp(-UNWIND_RATE * frameDt)
		end

		SkaterPoser.set(character, pose)

		-- roll about the skate, so it stays on the ice
		height += SkaterMotion.ROLL_LIFT * math.abs(math.sin(roll))
		root.CFrame = CFrame.lookAt(position, position + facing)
			* CFrame.new(0, height, 0)
			* CFrame.Angles(0, jumpYaw + spinYaw, 0)
			* CFrame.Angles(0, 0, roll)
			* CFrame.new(0, hipHeight, 0)
		root.AssemblyLinearVelocity = if t > 0 and t < chart.length and not spinning
			then facing * angularSpeed * (radiusX + radiusZ) / 2
			else Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end

	local stopStepping: () -> ()
	if RunService:IsClient() then
		local bindName = `SkaterMotion_{HttpService:GenerateGUID(false)}`
		RunService:BindToRenderStep(bindName, RENDER_PRIORITY, step)
		stopStepping = function()
			RunService:UnbindFromRenderStep(bindName)
		end
	else
		local connection = RunService.PreSimulation:Connect(step)
		stopStepping = function()
			connection:Disconnect()
		end
	end

	return function()
		stopStepping()
		SkaterPoser.set(character, nil)
		if humanoid.Parent then
			humanoid.PlatformStand = false
		end
	end
end

-- Drives a bot through its program on this client: its jumps react as `outcomeFor` says once the
-- server has rolled them, and it spins at a steady rate.
function SkaterMotion.startBot(
	character: Model,
	rink: BasePart,
	chart: RoutineChart.Chart,
	startTime: number,
	outcomeFor: (number) -> RoutineChart.Outcome?
): () -> ()
	return SkaterMotion.start(character, rink, chart, startTime, outcomeFor, function(index)
		local segment = chart.segments[index]
		local t = workspace:GetServerTimeNow() - startTime
		return {
			rate = if t < segment.finish - SPIN.poseTime then BOT_SPIN_RATE else 0,
			wobble = 0,
			fallen = false,
		}
	end, function()
		return BOT_POWER
	end)
end

return SkaterMotion
