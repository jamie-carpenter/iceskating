-- Runs programs on rinks (see RoutineChart), of three kinds:
-- * Practice, at jump practice: clicking a practice rink opens its window, and starting there skates
--   the routine's jumps as jump training. Only the skater sees the show; the jumps they land train
--   their jumps skill. One skater per practice rink, any number of practice rinks at once.
-- * Round, on the competition rink (started by RoundServiceServer): a skater's turn in a round, jumps
--   and spins in a shuffled order with edge work between, to the round's song, with everyone
--   watching. A turn can also be a bot's, skated by the server, for testing judging.
-- * Competition, on the competition rink (started by CompetitionServiceServer from the judges' desk
--   when rounds are off): the same show, earning gold for completing it.
-- Only one show is on the competition rink at a time. Starting moves the skater onto the rink and
-- tells the audience the routine, a seed, the song and the shared start time, from which each client
-- builds the same RoutineChart. The skater's client judges the rhythm and the spins and drives their
-- body, which replicates to everyone; it reports each jump's accuracy and each spin's rotations
-- here, where they are turned into outcomes. Afterwards the skater goes back where they were.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterUtils = require(ReplicatedStorage.Source.Core.Util.CharacterUtils)
local ChoreoServiceServer = require(ServerScriptService.Features.Choreo.ChoreoServiceServer)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local RoutineChart = require(ReplicatedStorage.Source.Features.Performance.RoutineChart)
local SongCatalog = require(ReplicatedStorage.Source.Game.Assets.SongCatalog)
local SpinGauge = require(ReplicatedStorage.Source.Features.Spin.SpinGauge)

local CONFIG = GameConfig.performance
local SPIN = GameConfig.spin

-- if the skater's client never reports everything, the program ends this long after it should
local REPORT_GRACE = 2
-- after the last report, so the last segment's result shows before the score
local END_PAUSE = 1
-- set on a rink while a routine is on it, for the windows to show it's taken
local IN_USE_ATTRIBUTE = "InUse"
-- how a bot skates: its chance of each jump outcome, its spin speed and its rotations per spin
local BOT_OUTCOMES: { { outcome: RoutineChart.Outcome, chance: number } } = {
	{ outcome = "Clean", chance = 0.6 },
	{ outcome = "Bobble", chance = 0.25 },
	{ outcome = "Fall", chance = 0.15 },
}
local BOT_ROTATIONS = NumberRange.new(5, 9)
-- a bot's clean landing is perfect this often
local BOT_PERFECT = 0.5

export type Kind = RoutineChart.Kind

export type Results = {
	-- the skater, unless it was a bot
	performer: Player?,
	name: string,
	kind: Kind,
	-- practice: the jumps skill it trained
	jumps: number?,
	-- competition: the gold for completing it
	gold: number?,
}

export type Performance = {
	id: string,
	kind: Kind,
	-- the skater, unless it is a bot
	performer: Player?,
	character: Model,
	name: string,
	-- what it is filed under while it runs: the player, or the bot's model
	key: any,
	rink: BasePart,
	routine: { string },
	seed: number,
	-- the song it is skated to (SongCatalog)
	songId: string,
	-- workspace:GetServerTimeNow() when the program (after the countdown) begins
	startTime: number,
	chart: RoutineChart.Chart,
	-- by segment index: each jump's outcome and each spin's rotations, once reported
	outcomes: { [number]: RoutineChart.Outcome },
	rotations: { [number]: number },
	-- told when it ends (and whether it was skated to the end); a competition's returns its gold
	onFinished: ((Performance, boolean) -> number?)?,
	-- a bot's motion, stopped at the end
	stopBot: (() -> ())?,
	-- where the skater stood before, to send them back
	returnTo: CFrame,
	finished: boolean,
}

-- What a show needs to start: who skates it, where, and to what.
type Spec = {
	performer: Player?,
	character: Model,
	name: string,
	key: any,
	rink: BasePart,
	kind: Kind,
	routine: { string },
	songId: string?,
	onFinished: ((Performance, boolean) -> number?)?,
	-- where the skater goes once it is over (default: where they started)
	returnTo: CFrame?,
}

local PerformanceServiceServer = {}

-- whether skaters can start jump practice (a round closes it while everyone is watching the rink)
PerformanceServiceServer.practiceOpen = true

-- Segment-indexed tables as string-keyed ones, which survive the trip to clients when sparse.
local function byKey<T>(values: { [number]: T }): { [string]: T }
	local out = {}
	for index, value in values do
		out[tostring(index)] = value
	end
	return out
end

-- What clients need to follow a performance.
local function describe(performance: Performance)
	return {
		id = performance.id,
		kind = performance.kind,
		performer = performance.performer,
		character = performance.character,
		name = performance.name,
		rink = performance.rink,
		routine = performance.routine,
		seed = performance.seed,
		songId = performance.songId,
		startTime = performance.startTime,
		outcomes = byKey(performance.outcomes),
		rotations = byKey(performance.rotations),
	}
end

function PerformanceServiceServer.getCompetitionRink(): BasePart?
	for _, rink in CollectionService:GetTagged(CONFIG.rinkTag) do
		if rink:IsA("BasePart") then
			return rink
		end
	end
	return nil
end

local function isNear(player: Player, part: BasePart, range: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	-- distance to the rink's edge, not its middle (rinks are big)
	local offset = part.CFrame:PointToObjectSpace(root.Position)
	local half = part.Size / 2
	local outside = Vector3.new(
		math.max(math.abs(offset.X) - half.X, 0),
		math.max(math.abs(offset.Y) - half.Y, 0),
		math.max(math.abs(offset.Z) - half.Z, 0)
	)
	return outside.Magnitude <= range
end

function PerformanceServiceServer.init(self: PerformanceServiceServer): ()
	self.performances = {}
	self.networker = Networker.server.new("PerformanceService", self, {
		self.getState,
		self.startPractice,
		self.reportTrick,
		self.reportSpin,
	})

	local function setup(rink: Instance)
		if not rink:IsA("BasePart") then
			warn(`Practice rink {rink:GetFullName()} needs to be a part`)
			return
		end
		if rink:FindFirstChildWhichIsA("ClickDetector") then
			return
		end
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CONFIG.clickRange
		detector.MouseClick:Connect(function(player)
			self.networker:fire(player, "onPracticeRinkOpened", rink)
		end)
		detector.Parent = rink
	end
	for _, rink in CollectionService:GetTagged(CONFIG.practiceTag) do
		setup(rink)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.practiceTag):Connect(setup)

	Players.PlayerRemoving:Connect(function(player)
		local performance = self.performances[player]
		if performance then
			self:_finish(performance, false)
		end
	end)
end

-- Client: the show on the competition rink, for players who join mid-routine.
function PerformanceServiceServer.getState(self: PerformanceServiceServer, _player: Player)
	local show = self:getShow()
	return if show then describe(show) else nil
end

-- The show on the competition rink (a round turn or a competition), if one is on.
function PerformanceServiceServer.getShow(self: PerformanceServiceServer): Performance?
	for _, performance in self.performances do
		if performance.kind ~= "Practice" then
			return performance
		end
	end
	return nil
end

-- Ends `player`'s jump practice early (earning nothing), say because their round turn is up.
-- They're still on the practice rink until isPerforming() turns false.
function PerformanceServiceServer.stopPractice(self: PerformanceServiceServer, player: Player): ()
	local performance = self.performances[player]
	if performance and performance.kind == "Practice" then
		self:_finish(performance, false)
	end
end

function PerformanceServiceServer.isPerforming(self: PerformanceServiceServer, player: Player): boolean
	return self.performances[player] ~= nil
end

function PerformanceServiceServer._rinkInUse(self: PerformanceServiceServer, rink: BasePart): boolean
	for _, performance in self.performances do
		if performance.rink == rink then
			return true
		end
	end
	return false
end

-- Sends to everyone watching `performance`: just the skater for practice, everyone for a show.
function PerformanceServiceServer._send(self: PerformanceServiceServer, performance: Performance, method: string, ...: any)
	if performance.kind == "Practice" then
		if performance.performer then
			self.networker:fire(performance.performer, method, ...)
		end
	else
		self.networker:fireAll(method, ...)
	end
end

-- Client: skate my routine on this practice rink.
function PerformanceServiceServer.startPractice(self: PerformanceServiceServer, player: Player, rink: unknown): ()
	if not self.practiceOpen then
		return
	end
	if typeof(rink) ~= "Instance" or not rink:IsA("BasePart") or not rink:HasTag(CONFIG.practiceTag) then
		return
	end
	if not isNear(player, rink, CONFIG.useRange) or not player.Character then
		return
	end
	self:_start({
		performer = player,
		character = player.Character,
		name = player.DisplayName,
		key = player,
		rink = rink,
		kind = "Practice",
		routine = ChoreoServiceServer:getRoutine(player),
	})
end

-- Starts `player`'s competition on the competition rink, if it is free. `onCompleted` is called
-- once they skate it to the end, and returns the gold it earned. Returns whether it started.
function PerformanceServiceServer.startCompetition(
	self: PerformanceServiceServer,
	player: Player,
	onCompleted: (Player) -> number
): boolean
	local rink = PerformanceServiceServer.getCompetitionRink()
	if not rink or self:getShow() or not player.Character then
		return false
	end
	return self:_start({
		performer = player,
		character = player.Character,
		name = player.DisplayName,
		key = player,
		rink = rink,
		kind = "Competition",
		routine = ChoreoServiceServer:getRoutine(player),
		onFinished = function(_performance, completed)
			return if completed then onCompleted(player) else 0
		end,
	})
end

-- Starts `player`'s turn in a round, to `songId`. `onFinished` is told the performance when it
-- ends, and whether it was skated to the end. Returns the performance, or nil if it couldn't start.
function PerformanceServiceServer.startRound(
	self: PerformanceServiceServer,
	player: Player,
	songId: string,
	onFinished: (Performance, boolean) -> (),
	returnTo: CFrame?
): Performance?
	local rink = PerformanceServiceServer.getCompetitionRink()
	if not rink or self:getShow() or not player.Character then
		return nil
	end
	local started = self:_start({
		performer = player,
		character = player.Character,
		name = player.DisplayName,
		key = player,
		rink = rink,
		kind = "Round",
		routine = ChoreoServiceServer:getRoutine(player),
		songId = songId,
		onFinished = function(performance, completed)
			onFinished(performance, completed)
			return nil
		end,
		returnTo = returnTo,
	})
	return if started then self.performances[player] else nil
end

-- Starts a bot's turn in a round: the server skates `bot` (a character model) through `routine` to
-- `songId`, landing jumps and spinning like a decent skater. Returns the performance.
function PerformanceServiceServer.startBotRound(
	self: PerformanceServiceServer,
	bot: Model,
	name: string,
	routine: { string },
	songId: string,
	onFinished: (Performance, boolean) -> ()
): Performance?
	local rink = PerformanceServiceServer.getCompetitionRink()
	if not rink or self:getShow() then
		return nil
	end
	local started = self:_start({
		performer = nil,
		character = bot,
		name = name,
		key = bot,
		rink = rink,
		kind = "Round",
		routine = routine,
		songId = songId,
		onFinished = function(performance, completed)
			onFinished(performance, completed)
			return nil
		end,
	})
	return if started then self.performances[bot] else nil
end

function PerformanceServiceServer._start(self: PerformanceServiceServer, spec: Spec): boolean
	if self.performances[spec.key] or self:_rinkInUse(spec.rink) then
		return false
	end
	local character = spec.character
	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	local seed = math.random(1, 2 ^ 30)
	local song = (if spec.songId then SongCatalog.get(spec.songId) else nil) or SongCatalog.pick(Random.new(seed))
	local startTime = workspace:GetServerTimeNow() + CONFIG.countdown
	local performance: Performance = {
		id = HttpService:GenerateGUID(false),
		kind = spec.kind,
		performer = spec.performer,
		character = character,
		name = spec.name,
		key = spec.key,
		rink = spec.rink,
		routine = spec.routine,
		seed = seed,
		songId = song.id,
		startTime = startTime,
		chart = RoutineChart.build(spec.kind, spec.routine, seed, song.bpm),
		outcomes = {},
		rotations = {},
		onFinished = spec.onFinished,
		stopBot = nil,
		returnTo = spec.returnTo or character:GetPivot(),
		finished = false,
	}
	self.performances[spec.key] = performance
	spec.rink:SetAttribute(IN_USE_ATTRIBUTE, true)

	-- stand them at the start of the skating path, facing along it
	local start = RoutineChart.pathPoint(spec.rink, RoutineChart.START_ANGLE)
	local ahead = RoutineChart.pathPoint(spec.rink, RoutineChart.START_ANGLE + 0.05)
	local spot = CFrame.lookAt(start, Vector3.new(ahead.X, start.Y, ahead.Z))
	character:PivotTo(CharacterUtils.standingPivot(character, spot) or spot)

	self:_send(performance, "onPerformanceStarted", describe(performance))
	if not spec.performer then
		self:_skateBot(performance)
	end

	-- in case the skater's client never reports everything
	task.delay(startTime + performance.chart.length + REPORT_GRACE - workspace:GetServerTimeNow(), function()
		self:_finish(performance)
	end)
	return true
end

-- Skates a bot's performance on the server: its body through the program (which replicates to
-- everyone), and each jump's outcome and spin's rotations when a skater's client would report them.
function PerformanceServiceServer._skateBot(self: PerformanceServiceServer, performance: Performance): ()
	local rng = Random.new(performance.seed)
	local chart = performance.chart
	-- every client skates the bot's body itself (SkaterMotion.startBot), smoothly; here it's held
	-- still at the start so physics doesn't fight them
	local root = performance.character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local wasAnchored = root.Anchored
		root.Anchored = true
		performance.stopBot = function()
			root.Anchored = wasAnchored
		end
	end

	for index, segment in chart.segments do
		if segment.kind == "Jump" then
			local roll, outcome = rng:NextNumber(), "Clean" :: RoutineChart.Outcome
			for _, entry in BOT_OUTCOMES do
				if roll < entry.chance then
					outcome = entry.outcome
					break
				end
				roll -= entry.chance
			end
			task.delay(performance.startTime + segment.takeoff + 0.2 - workspace:GetServerTimeNow(), function()
				if performance.finished then
					return
				end
				performance.outcomes[index] = outcome
				local perfect = outcome == "Clean" and rng:NextNumber() < BOT_PERFECT
				self:_send(performance, "onTrickResult", performance.id, index, outcome, perfect)
				self:_finishIfDone(performance)
			end)
		elseif segment.kind == "Spin" then
			local rotations = rng:NextInteger(BOT_ROTATIONS.Min, BOT_ROTATIONS.Max)
			task.delay(performance.startTime + segment.finish - SPIN.poseTime - workspace:GetServerTimeNow(), function()
				if performance.finished then
					return
				end
				performance.rotations[index] = rotations
				self:_send(performance, "onSpinResult", performance.id, index, rotations)
				self:_finishIfDone(performance)
			end)
		end
	end
end

-- The segment `index` of `player`'s running performance, if it is of `kind` and not reported yet.
function PerformanceServiceServer._openSegment(
	self: PerformanceServiceServer,
	player: Player,
	index: unknown,
	kind: RoutineChart.SegmentKind
): (Performance?, RoutineChart.Segment?)
	local performance = self.performances[player]
	if not performance or performance.finished or type(index) ~= "number" then
		return nil, nil
	end
	local segment = performance.chart.segments[index]
	if not segment or segment.kind ~= kind then
		return nil, nil
	end
	if performance.outcomes[index] or performance.rotations[index] then
		return nil, nil
	end
	return performance, segment
end

-- Client (the skater): how accurately they skated jump segment `index`, 0 to 1, and whether they
-- landed it right on time (which is only for show).
function PerformanceServiceServer.reportTrick(
	self: PerformanceServiceServer,
	player: Player,
	index: unknown,
	accuracy: unknown,
	perfect: unknown
): ()
	local performance = self:_openSegment(player, index, "Jump")
	if not performance or type(accuracy) ~= "number" or accuracy ~= accuracy then
		return
	end
	local outcome = RoutineChart.outcome(math.clamp(accuracy, 0, 1))
	performance.outcomes[index :: number] = outcome
	self:_send(performance, "onTrickResult", performance.id, index, outcome, outcome == "Clean" and perfect == true)
	self:_finishIfDone(performance)
end

-- Client (the skater): spin segment `index` is over with this many rotations.
function PerformanceServiceServer.reportSpin(
	self: PerformanceServiceServer,
	player: Player,
	index: unknown,
	rotations: unknown
): ()
	local performance, segment = self:_openSegment(player, index, "Spin")
	if not performance or not segment or type(rotations) ~= "number" or rotations ~= rotations then
		return
	end
	local elapsed = workspace:GetServerTimeNow() - (performance.startTime + segment.start)
	if elapsed < 0 then
		return
	end
	-- no more than full speed the whole time it ran
	local possible = SpinGauge.mostRotations(math.min(elapsed, segment.finish - segment.start))
	local counted = math.floor(math.clamp(rotations, 0, possible))
	performance.rotations[index :: number] = counted
	self:_send(performance, "onSpinResult", performance.id, index, counted)
	self:_finishIfDone(performance)
end

-- Ends the program shortly after every segment is reported.
function PerformanceServiceServer._finishIfDone(self: PerformanceServiceServer, performance: Performance): ()
	for index, segment in performance.chart.segments do
		if segment.kind == "Edge" then
			continue
		end
		if not performance.outcomes[index] and not performance.rotations[index] then
			return
		end
	end
	-- the program still has to finish skating its last segment
	local ends = performance.startTime + performance.chart.length
	task.delay(math.max(ends - workspace:GetServerTimeNow(), 0) + END_PAUSE, function()
		self:_finish(performance)
	end)
end

-- Ends the program. `completed` is false when the skater left partway through, which earns nothing.
function PerformanceServiceServer._finish(
	self: PerformanceServiceServer,
	performance: Performance,
	completed: boolean?
): ()
	if performance.finished then
		return
	end
	performance.finished = true
	local player = performance.performer
	local earns = completed ~= false

	local results: Results
	if performance.kind == "Practice" then
		-- practice is jump training: the jumps landed go toward competition readiness
		local gain = if earns then RoutineChart.jumpSkill(performance.chart, performance.outcomes) else 0
		results = { performer = player, name = performance.name, kind = "Practice", jumps = gain }
		local data = if player then Data.server[player] else nil
		if data and gain > 0 then
			data.jumps(function(jumps)
				return jumps + gain
			end)
		end
	else
		local gold = if performance.onFinished then performance.onFinished(performance, earns) else nil
		results = { performer = player, name = performance.name, kind = performance.kind, gold = gold }
	end
	self:_send(performance, "onPerformanceEnded", performance.id, results)

	-- a practice that was called off has no result to show, so the skater is let go at once
	local calledOff = performance.kind == "Practice" and not earns
	task.delay(if calledOff then 0 else CONFIG.resultsTime, function()
		local character = performance.character
		if character.Parent then
			character:PivotTo(performance.returnTo)
		end
		-- a bot is let go only once it's back where it belongs (clients stopped skating it at the end)
		if performance.stopBot then
			performance.stopBot()
		end
		-- the rink stays taken until the skater is off it
		if self.performances[performance.key] == performance then
			self.performances[performance.key] = nil
		end
		if not self:_rinkInUse(performance.rink) then
			performance.rink:SetAttribute(IN_USE_ATTRIBUTE, nil)
		end
		self:_send(performance, "onRinkFree", performance.id)
	end)
end

type PerformanceServiceServer = typeof(PerformanceServiceServer) & {
	networker: Networker.Server,
	performances: { [any]: Performance },
}

return PerformanceServiceServer :: PerformanceServiceServer
