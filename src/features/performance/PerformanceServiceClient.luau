-- Client half of performances. Opens a practice rink's window when it is clicked (closing it when
-- the skater walks away). While a routine runs, whoever is watching it (the skater for practice,
-- everyone for a competition) follows it on the rink camera with a banner for the trick being
-- skated and how it went. The skater also gets the rhythm game: this judges their hits against the
-- chart's hit circles and sliders (with hit sounds and a combo), reports each jump's accuracy once
-- its notes are judged, and drives their body through the routine. Everyone watching hears the
-- routine's song and the takeoff and landing of each jump.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraFx = require(ReplicatedStorage.Source.Core.Platform.CameraFx)
local ChoreoServiceClient = require(ReplicatedStorage.Source.Features.Choreo.ChoreoServiceClient)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local RhythmAudio = require(ReplicatedStorage.Source.Features.Performance.RhythmAudio)
local RhythmInput = require(ReplicatedStorage.Source.Features.Performance.RhythmInput)
local RoutineChart = require(ReplicatedStorage.Source.Features.Performance.RoutineChart)
local SkateEffects = require(ReplicatedStorage.Source.Features.Performance.SkateEffects)
local SkaterMotion = require(ReplicatedStorage.Source.Features.Performance.SkaterMotion)
local SongCatalog = require(ReplicatedStorage.Source.Game.Assets.SongCatalog)
local SpinServiceClient = require(ReplicatedStorage.Source.Features.Spin.SpinServiceClient)
local StrengthServiceClient = require(ReplicatedStorage.Source.Features.Strength.StrengthServiceClient)
local TouchControls = require(ReplicatedStorage.Source.Core.Platform.TouchControls)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeServiceClient = require(ReplicatedStorage.Source.Features.Wardrobe.WardrobeServiceClient)
local WatchCamera = require(ReplicatedStorage.Source.Features.Performance.WatchCamera)

local CONFIG = GameConfig.performance
local SPIN = GameConfig.spin

-- a takeoff or landing more than this long ago (seconds) is not played (a late joiner)
local STALE_MOMENT = 0.5
-- a spin with at least this many rotations gets applause
local GOOD_SPIN = 8
-- the camera's bounces (CameraFx.punch; negative pulls back): a hit, a perfect hit, a takeoff, a
-- clean landing and a perfect one
local PUNCH = { good = 0.5, perfect = 0.9, takeoff = -2.6, clean = 2.2, perfectLanding = 3.6 }
-- how high a jump goes for how its takeoff was timed
local TAKEOFF_POWER: { [RoutineChart.Grade]: number } = { Perfect = 1.3, Good = 1, Miss = 0.7 }
-- each hit in a row during a jump sounds this much higher than the last, up to a limit
local PITCH_STEP = 0.05
local PITCH_MOST = 1.5
-- how fast the measured speed of a watched spin follows
local SPIN_SPEED_RATE = 10
local STAMP_COLORS = {
	Clean = Color3.fromHex("FFC83D"),
	Bobble = Color3.fromHex("F0A030"),
	Fall = Color3.fromHex("E5484D"),
	Perfect = Color3.fromHex("FFE27A"),
}

local player = Players.LocalPlayer

export type Kind = RoutineChart.Kind

export type Performance = {
	id: string,
	kind: Kind,
	-- the skater, unless it is a bot
	performer: Player?,
	-- the body skating it, and who it is
	character: Model?,
	name: string,
	rink: BasePart,
	routine: { string },
	seed: number,
	-- the song it is skated to (SongCatalog)
	songId: string,
	startTime: number,
	chart: RoutineChart.Chart,
}

export type Results = {
	performer: Player?,
	name: string,
	kind: Kind,
	-- practice: the jumps skill it trained
	jumps: number?,
	-- competition: the gold for completing it
	gold: number?,
}

-- The tempo of a song (a steady 120 if it is unknown).
local function songBpm(songId: string?): number
	local song = if songId then SongCatalog.get(songId) else nil
	return if song then song.bpm else 120
end

-- The height of the top of a rink's ice.
local function iceTop(rink: BasePart): number
	return rink.Position.Y + rink.Size.Y / 2
end

local PerformanceServiceClient = {}

-- UI state
-- mirrored from the profile
PerformanceServiceClient.jumps = Vide.source(0)
-- the clicked practice rink while its window is open
PerformanceServiceClient.practiceRink = Vide.source(nil :: BasePart?)
-- my last practice's points, for its window
PerformanceServiceClient.lastPractice = Vide.source(nil :: number?)
-- the routine on screen: my own, or the competition I'm watching
PerformanceServiceClient.current = Vide.source(nil :: Performance?)
-- by segment index: each jump's outcome and each spin's rotations, once they're in
PerformanceServiceClient.outcomes = Vide.source({} :: { [number]: RoutineChart.Outcome })
PerformanceServiceClient.rotations = Vide.source({} :: { [number]: number })
PerformanceServiceClient.results = Vide.source(nil :: Results?)
-- the performer's grade for each hit object, by index
PerformanceServiceClient.grades = Vide.source({} :: { [number]: RoutineChart.Grade })
-- the takeoff being held right now, by index
PerformanceServiceClient.following = Vide.source({} :: { [number]: boolean })
-- the last note pressed at the wrong moment (by index), and when
PerformanceServiceClient.nudge = Vide.source(nil :: { index: number, at: number }?)
-- the performer's combo of hits in a row
PerformanceServiceClient.combo = Vide.source(0)
-- a big word for a moment: how a jump landed
PerformanceServiceClient.stamp = Vide.source(nil :: { text: string, color: Color3, at: number }?)

-- Seconds since the current routine began (negative during the countdown).
function PerformanceServiceClient.elapsed(self: PerformanceServiceClient): number
	local current = self.current()
	return if current then workspace:GetServerTimeNow() - current.startTime else 0
end

function PerformanceServiceClient.init(self: PerformanceServiceClient): ()
	self.networker = Networker.client.new("PerformanceService", self)
	self.cleanup = {}
	self.bots = {}
	self.active = {}
	self.reported = {}
	self.localOutcomes = {}
	self.perfect = {}
	self.streak = 0

	self.jumps(Data.client.jumps())
	Data.client.jumps.Changed(function(value)
		self.jumps(value)
	end)

	RhythmAudio.preload()

	RhythmInput.pressed:Connect(function()
		self:_hit()
	end)

	-- walking away from a practice rink closes its window
	RunService.Heartbeat:Connect(function()
		local rink = self.practiceRink()
		if not rink then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			self.practiceRink(nil)
			return
		end
		local offset = rink.CFrame:PointToObjectSpace(root.Position)
		local outside = Vector2.new(
			math.max(math.abs(offset.X) - rink.Size.X / 2, 0),
			math.max(math.abs(offset.Z) - rink.Size.Z / 2, 0)
		)
		if outside.Magnitude > CONFIG.useRange then
			self.practiceRink(nil)
		end
	end)

	local state = self.networker:fetch("getState")
	if state then
		self:onPerformanceStarted(state)
	end
end

-- Skate my routine on the open practice rink.
function PerformanceServiceClient.startPractice(self: PerformanceServiceClient): ()
	local rink = self.practiceRink()
	if rink and not self.current() then
		self.networker:fire("startPractice", rink)
	end
end

function PerformanceServiceClient.closePractice(self: PerformanceServiceClient): ()
	self.practiceRink(nil)
end

function PerformanceServiceClient.isPerformer(self: PerformanceServiceClient): boolean
	local current = self.current()
	return current ~= nil and current.performer == player
end

-- The UI's play area, for turning hit object positions into screen positions.
function PerformanceServiceClient.setPlayArea(self: PerformanceServiceClient, area: GuiObject?): ()
	self.playArea = area
end

-- Server: a practice rink was clicked.
function PerformanceServiceClient.onPracticeRinkOpened(self: PerformanceServiceClient, rink: BasePart): ()
	if not self.current() and SpinServiceClient.phase() == "idle" then
		self.practiceRink(rink)
	end
end

-- Whether a routine event is about the one on screen.
function PerformanceServiceClient._isCurrent(self: PerformanceServiceClient, id: string): boolean
	local current = self.current()
	return current ~= nil and current.id == id
end

-- A table the server keyed by segment index as strings, keyed by number again.
local function byIndex<T>(values: { [string]: T }?): { [number]: T }
	local out = {}
	for key, value in values or {} do
		local index = tonumber(key)
		if index then
			out[index] = value
		end
	end
	return out
end

-- Server: a routine is starting (or already running, for a late joiner).
function PerformanceServiceClient.onPerformanceStarted(self: PerformanceServiceClient, info): ()
	local mine = info.performer == player
	-- a bot is skated by every client, watching or not, so it moves the same for everyone
	if not info.performer then
		self:_skateBot(info)
	end
	local rink = info.rink
	if typeof(rink) ~= "Instance" or not rink:IsA("BasePart") then
		return
	end
	-- a show on the competition rink takes over the screen from any practice I'm in the middle of
	-- (the server is calling it off too, but word of that can arrive after this)
	SpinServiceClient:onSpinCancelled()
	local performance: Performance = {
		id = info.id,
		kind = info.kind,
		performer = info.performer,
		character = info.character,
		name = info.name or "Skater",
		rink = rink,
		routine = info.routine,
		seed = info.seed,
		startTime = info.startTime,
		songId = info.songId,
		chart = RoutineChart.build(info.kind, info.routine, info.seed, songBpm(info.songId)),
	}
	self:_stop()
	self.results(nil)
	self.outcomes(byIndex(info.outcomes))
	self.rotations(byIndex(info.rotations))
	self.grades({})
	self.following({})
	self.nudge(nil)
	self.combo(0)
	self.stamp(nil)
	self.active = {}
	self.reported = {}
	self.localOutcomes = {}
	self.perfect = {}
	self.streak = 0
	self.current(performance)

	-- windows would fight over the camera
	WardrobeServiceClient:close()
	ChoreoServiceClient:close()
	StrengthServiceClient:closeEquipment()
	SpinServiceClient:close()
	self.practiceRink(nil)

	table.insert(
		self.cleanup,
		WatchCamera.start(rink, function()
			return performance.character
		end)
	)
	table.insert(self.cleanup, RhythmAudio.playSong(performance.songId, performance.startTime))
	table.insert(self.cleanup, self:_moments(performance))

	if mine and player.Character then
		self:_perform(performance)
	end
end

-- Skates a bot's body through its program on this client, until the server says it's over.
function PerformanceServiceClient._skateBot(self: PerformanceServiceClient, info): ()
	local rink, character = info.rink, info.character
	if typeof(rink) ~= "Instance" or not rink:IsA("BasePart") then
		return
	end
	if typeof(character) ~= "Instance" or not character:IsA("Model") then
		return
	end
	local chart = RoutineChart.build(info.kind, info.routine, info.seed, songBpm(info.songId))
	local outcomes = byIndex(info.outcomes)
	local stop = SkaterMotion.startBot(character, rink, chart, info.startTime, function(index)
		return outcomes[index]
	end)
	self.bots[info.id] = { outcomes = outcomes, stop = stop }
end

-- Runs my own program: the rhythm game for the jumps, the spin minigame for the spins (each started
-- right where I am, the moment its segment begins), and my body's motion through it all.
function PerformanceServiceClient._perform(self: PerformanceServiceClient, performance: Performance): ()
	local chart = performance.chart
	-- each spin segment's live pose, once it has started
	local spinPoses: { [number]: () -> SkaterMotion.SpinPose } = {}

	RhythmInput.setEnabled(true)
	TouchControls.setHidden("Routine", true)
	table.insert(self.cleanup, function()
		RhythmInput.setEnabled(false)
		TouchControls.setHidden("Routine", false)
	end)
	table.insert(
		self.cleanup,
		SkaterMotion.start(player.Character :: Model, performance.rink, chart, performance.startTime, function(index)
			return self.localOutcomes[index]
		end, function(index)
			local pose = spinPoses[index]
			return if pose then pose() else nil
		end, function(index)
			return self:_takeoffPower(chart, index)
		end)
	)

	local judging = RunService.Heartbeat:Connect(function()
		local t = self:elapsed()
		if t < chart.length then
			-- the cursor has to be free to aim (shift lock would pin it to the screen centre)
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
		self:_judgeTime(t)

		-- a spin segment has begun: straight into the spin minigame, no countdown
		local segment, index = RoutineChart.segmentAt(chart, t)
		if segment and index and segment.kind == "Spin" and not spinPoses[index] then
			RhythmInput.setEnabled(false)
			spinPoses[index] = SpinServiceClient:runSpin({
				trick = segment.trick or TrickCatalog.get("twofootspin") :: TrickCatalog.Trick,
				startsAt = performance.startTime + segment.start,
				seed = performance.seed + index,
				length = segment.finish - t,
				resultsTime = 0,
				onFinished = function(_outcome, rotations)
					self.networker:fire("reportSpin", index, rotations)
					if self:_isCurrent(performance.id) and self.results() == nil then
						RhythmInput.setEnabled(true)
					end
				end,
			})
		end
	end)
	table.insert(self.cleanup, function()
		judging:Disconnect()
	end)
end

-- Server: a jump's outcome is in.
function PerformanceServiceClient.onTrickResult(
	self: PerformanceServiceClient,
	id: string,
	index: number,
	outcome: RoutineChart.Outcome,
	perfect: boolean?
): ()
	local bot = self.bots[id]
	if bot then
		bot.outcomes[index] = outcome
	end
	if not self:_isCurrent(id) then
		return
	end
	if perfect then
		self.perfect[index] = true
	end
	local outcomes = table.clone(self.outcomes())
	outcomes[index] = outcome
	self.outcomes(outcomes)
end

-- Server: a spin's rotations are in.
function PerformanceServiceClient.onSpinResult(self: PerformanceServiceClient, id: string, index: number, rotations: number): ()
	if not self:_isCurrent(id) then
		return
	end
	local all = table.clone(self.rotations())
	all[index] = rotations
	self.rotations(all)
	local current = self.current()
	if current and current.character and rotations >= GOOD_SPIN then
		SkateEffects.finishSpin(current.character, iceTop(current.rink))
		CameraFx.punch(PUNCH.clean)
	end
	if rotations >= GOOD_SPIN then
		RhythmAudio.play("applause")
	end
end

-- Server: the routine is over; show the score.
function PerformanceServiceClient.onPerformanceEnded(self: PerformanceServiceClient, id: string, results: Results): ()
	-- stop skating a bot now, so the server's move back to its spot isn't undone here
	local bot = self.bots[id]
	if bot then
		self.bots[id] = nil
		bot.stop()
	end
	if not self:_isCurrent(id) then
		return
	end
	RhythmInput.setEnabled(false)
	self.results(results)
	if results.performer == player and results.kind == "Practice" then
		self.lastPractice(results.jumps or 0)
	end
end

-- Server: the skater is off the rink; back to what we were doing.
function PerformanceServiceClient.onRinkFree(self: PerformanceServiceClient, id: string): ()
	if not self:_isCurrent(id) then
		return
	end
	self:_stop()
	self.current(nil)
	self.results(nil)
end

function PerformanceServiceClient._stop(self: PerformanceServiceClient): ()
	for _, fn in self.cleanup do
		fn()
	end
	table.clear(self.cleanup)
	CameraFx.setHeld(0)
	CameraFx.setSpin(0)
end

-- How high my jump in segment `index` goes, from how its takeoff was timed.
function PerformanceServiceClient._takeoffPower(
	self: PerformanceServiceClient,
	chart: RoutineChart.Chart,
	index: number
): number
	for objectIndex, object in chart.objects do
		if object.trick == index and object.kind == "Takeoff" then
			return TAKEOFF_POWER[self.grades()[objectIndex] or "Good"]
		end
	end
	return 1
end

-- Where the top-left of the viewport sits in AbsolutePosition space. The pointer is in viewport
-- pixels, but AbsolutePosition can be measured from below the top bar inset (how depends on the
-- client), so this is measured rather than assumed: a zero-size frame at (0, 0) of the play area's
-- full-screen ScreenGui reports it directly.
local function viewportOrigin(area: GuiObject): Vector2
	local screenGui = area:FindFirstAncestorWhichIsA("ScreenGui")
	if not screenGui then
		return Vector2.zero
	end
	local probe = screenGui:FindFirstChild("ViewportOriginProbe")
	if not probe then
		local frame = Instance.new("Frame")
		frame.Name = "ViewportOriginProbe"
		frame.Size = UDim2.new()
		frame.Position = UDim2.new()
		frame.BackgroundTransparency = 1
		frame.Parent = screenGui
		probe = frame
	end
	return (probe :: GuiObject).AbsolutePosition
end

-- The pointer's position across the play area: (0, 0) top left to (1, 1) bottom right.
local function pointerAcrossArea(area: GuiObject): Vector2
	local pointer = RhythmInput.pointer() + viewportOrigin(area)
	return (pointer - area.AbsolutePosition) / area.AbsoluteSize
end

-- Whether the pointer is within `radii` circle radii of play area position `pos`. Always true on a
-- gamepad, which has no pointer.
function PerformanceServiceClient._near(self: PerformanceServiceClient, pos: Vector2, radii: number): boolean
	if RhythmInput.aimless() then
		return true
	end
	local area = self.playArea
	if not area then
		return false
	end
	local offset = (pointerAcrossArea(area) - pos) * area.AbsoluteSize
	local radius = area.AbsoluteSize.Y * CONFIG.circleSize / 2
	return offset.Magnitude <= radius * radii
end

-- Hit was pressed: grade the earliest note in its window under the pointer. Pressing one outside its
-- window doesn't count against it, only jiggles it.
function PerformanceServiceClient._hit(self: PerformanceServiceClient): ()
	local current = self.current()
	if not current or current.performer ~= player then
		return
	end
	local t = self:elapsed()
	local grades = self.grades()
	local mistimed: number? = nil
	for index, object in current.chart.objects do
		local showing = t >= object.time - CONFIG.approachTime and t <= object.endTime + CONFIG.goodWindow
		if grades[index] or self.active[index] or not showing then
			continue
		end
		-- the landing is pressed anywhere
		local isLanding = object.kind == "Landing"
		if not isLanding and not self:_near(object.pos, CONFIG.hitRadius) then
			continue
		end
		if object.kind == "Takeoff" then
			-- pressing it starts the hold; letting go is what's graded (_judgeTime)
			if t >= object.time - CONFIG.holdEarly and t <= object.endTime - CONFIG.holdLeast then
				self:_startHold(index, t)
				return
			end
		else
			local late = if isLanding then CONFIG.landLate else CONFIG.goodWindow
			if t >= object.time - CONFIG.goodWindow and t <= object.time + late then
				self:_grade(index, if math.abs(t - object.time) <= CONFIG.perfectWindow then "Perfect" else "Good")
				return
			end
		end
		mistimed = mistimed or index
	end
	if mistimed then
		self.nudge({ index = mistimed, at = os.clock() })
	end
end

function PerformanceServiceClient._startHold(self: PerformanceServiceClient, index: number, t: number): ()
	self.active[index] = t
	RhythmAudio.play("good", self:_pitch())
	RhythmAudio.play("hold")
	CameraFx.punch(PUNCH.good)
end

-- How high the next hit sounds: each one in a row climbs.
function PerformanceServiceClient._pitch(self: PerformanceServiceClient): number
	return math.min(1 + PITCH_STEP * self.streak, PITCH_MOST)
end

-- A hit's sound, and the combo it builds.
function PerformanceServiceClient._hitSound(self: PerformanceServiceClient, grade: RoutineChart.Grade): ()
	if grade == "Miss" then
		RhythmAudio.play("miss")
		self.combo(0)
		self.streak = 0
		return
	end
	RhythmAudio.play(if grade == "Perfect" then "perfect" else "good", self:_pitch())
	CameraFx.punch(if grade == "Perfect" then PUNCH.perfect else PUNCH.good)
	-- rocks one way, then the other, as the hits chain up
	CameraFx.tilt(if self.streak % 2 == 0 then 9 else -9)
	self.streak += 1
	self.combo(self.combo() + 1)
end

function PerformanceServiceClient._grade(self: PerformanceServiceClient, index: number, grade: RoutineChart.Grade): ()
	local grades = table.clone(self.grades())
	grades[index] = grade
	self.grades(grades)
	self:_hitSound(grade)
end

-- A big word on the screen for a moment (how a jump landed).
function PerformanceServiceClient._stamp(self: PerformanceServiceClient, text: string, color: Color3): ()
	self.stamp({ text = text, color = color, at = os.clock() })
end

-- Edge work, takeoff and landing moments everyone watching sees and hears, every frame of a routine. A moment
-- more than a beat or so in the past (a late joiner) is skipped.
function PerformanceServiceClient._moments(self: PerformanceServiceClient, performance: Performance): () -> ()
	local fired: { [number]: string } = {}
	local character = performance.character
	local iceY = iceTop(performance.rink)
	local watchSpin, stopWatching = self:_watchSpins(performance)
	local connection = RunService.Heartbeat:Connect(function(dt)
		local t = self:elapsed()
		watchSpin(t, dt)
		for index, segment in performance.chart.segments do
			if segment.kind == "Edge" then
				-- the blade carving into the edge
				if not fired[index] and t >= segment.start then
					fired[index] = "edge"
					if t - segment.start < STALE_MOMENT then
						RhythmAudio.playEdge()
					end
				end
				continue
			elseif segment.kind ~= "Jump" then
				continue
			end
			local state = fired[index]
			if not state and t >= segment.takeoff then
				fired[index] = "takeoff"
				if t - segment.takeoff < STALE_MOMENT then
					RhythmAudio.play("takeoff")
					CameraFx.punch(PUNCH.takeoff)
					CameraFx.shake(0.35)
					if character then
						SkateEffects.takeoff(character, iceY)
					end
				end
			elseif state == "takeoff" then
				local lands = RoutineChart.landsAt(segment)
				local outcome = self.localOutcomes[index] or self.outcomes()[index]
				if t >= lands and outcome then
					fired[index] = "landed"
					if t - lands < STALE_MOMENT then
						self:_landed(performance, outcome, self.perfect[index] == true)
					end
					self.streak = 0
				end
			end
		end
	end)
	return function()
		connection:Disconnect()
		stopWatching()
	end
end

-- The show around a spin, for everyone watching: sparkles that thicken and a song that swells the
-- faster the skater turns. Measured from the body itself, so it needs nothing sent.
function PerformanceServiceClient._watchSpins(
	_self: PerformanceServiceClient,
	performance: Performance
): ((number, number) -> (), () -> ())
	local character = performance.character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return function() end, function() end
	end
	local setSparkles, stopSparkles = SkateEffects.spinSparkles(character)
	local lastLook = root.CFrame.LookVector
	local speed = 0
	-- turned so far, to sound a scrape every time round
	local turns = 0
	return function(t, dt)
		local look = root.CFrame.LookVector
		local turned = math.acos(math.clamp(look:Dot(lastLook), -1, 1)) / (2 * math.pi)
		lastLook = look
		local segment = RoutineChart.segmentAt(performance.chart, t)
		if segment and segment.kind == "Spin" and dt > 0 then
			speed += (turned / dt - speed) * (1 - math.exp(-SPIN_SPEED_RATE * dt))
			turns += turned
		else
			speed, turns = 0, 0
		end
		local wound = math.clamp(speed / SPIN.maxRotationsPerSecond, 0, 1)
		setSparkles(wound)
		RhythmAudio.setSwell(wound)
		CameraFx.setSpin(wound)
		if turns >= 1 then
			turns -= 1
			RhythmAudio.playTurn(wound)
			CameraFx.punch(0.25 + 0.5 * wound)
		end
	end, stopSparkles
end

function PerformanceServiceClient._landed(
	self: PerformanceServiceClient,
	performance: Performance,
	outcome: RoutineChart.Outcome,
	perfect: boolean
): ()
	if performance.character then
		SkateEffects.land(performance.character, iceTop(performance.rink), if perfect then "Perfect" else outcome)
	end
	if outcome == "Clean" then
		CameraFx.punch(if perfect then PUNCH.perfectLanding else PUNCH.clean)
	end
	CameraFx.shake(if perfect then 0.6 elseif outcome == "Fall" then 0.8 else 0.35)
	if perfect then
		RhythmAudio.play("land")
		RhythmAudio.play("brake")
		RhythmAudio.play("applause")
		self:_stamp("PERFECT LANDING!", STAMP_COLORS.Perfect)
	elseif outcome == "Clean" then
		RhythmAudio.play("land")
		RhythmAudio.play("applause")
		self:_stamp("CLEAN!", STAMP_COLORS.Clean)
	elseif outcome == "Bobble" then
		RhythmAudio.play("land")
		self:_stamp("Bobble", STAMP_COLORS.Bobble)
	else
		RhythmAudio.play("fall")
		self:_stamp("Fall", STAMP_COLORS.Fall)
	end
end

-- Every frame for the performer: follow the takeoff being held, mark missed notes, and decide each
-- jump once everything in it is judged (its landing comes last).
function PerformanceServiceClient._judgeTime(self: PerformanceServiceClient, t: number): ()
	local current = self.current()
	if not current then
		return
	end
	local objects = current.chart.objects
	-- a finger that's still down from the note before counts as pressing the takeoff
	for index, object in objects do
		local open = object.kind == "Takeoff" and t >= object.time and t <= object.endTime - CONFIG.holdLeast
		if
			open
			and not self.active[index]
			and not self.grades()[index]
			and RhythmInput.isHeld()
			and self:_near(object.pos, CONFIG.hitRadius)
		then
			self:_startHold(index, t)
		end
	end

	local following = {}
	local charge = 0
	for index, pressedAt in self.active do
		local object = objects[index]
		local off = t - object.endTime
		if RhythmInput.isHeld() and off <= CONFIG.holdLate then
			following[index] = true
			charge = (t - pressedAt) / math.max(object.endTime - pressedAt, 0.05)
			continue
		end
		-- let go (or held till it burst): best right as the skater jumps, fine any time after
		-- holdEnough of it
		self.active[index] = nil
		local held = (t - pressedAt) / math.max(object.endTime - pressedAt, 0.05)
		self:_grade(
			index,
			if math.abs(off) <= CONFIG.perfectWindow
				then "Perfect"
				elseif held >= CONFIG.holdEnough then "Good"
				else "Miss"
		)
	end
	self.following(following)
	CameraFx.setHeld(charge)

	for index, object in objects do
		local due = if object.kind == "Takeoff"
			then object.endTime
			else object.time + (if object.kind == "Landing" then CONFIG.landLate else CONFIG.goodWindow)
		if not self.grades()[index] and not self.active[index] and t > due then
			self:_grade(index, "Miss")
		end
	end

	for index, segment in current.chart.segments do
		if segment.kind ~= "Jump" or t < segment.takeoff or self.reported[index] then
			continue
		end
		local notes: { RoutineChart.Grade } = {}
		local takeoff: RoutineChart.Grade, landing: RoutineChart.Grade = "Miss", "Miss"
		local judged = true
		for objectIndex, object in objects do
			if object.trick == index then
				local grade = self.grades()[objectIndex]
				if not grade then
					judged = false
				end
				if object.kind == "Takeoff" then
					takeoff = grade or "Miss"
				elseif object.kind == "Landing" then
					landing = grade or "Miss"
				else
					table.insert(notes, grade or "Miss")
				end
			end
		end
		if judged then
			self.reported[index] = true
			local accuracy = RoutineChart.accuracy(notes, takeoff, landing)
			local outcome = RoutineChart.outcome(accuracy)
			local perfect = landing == "Perfect" and outcome == "Clean"
			self.perfect[index] = perfect
			self.localOutcomes[index] = outcome
			self.networker:fire("reportTrick", index, accuracy, perfect)
		end
	end
end

type PerformanceServiceClient = typeof(PerformanceServiceClient) & {
	networker: Networker.Client,
	-- the bots being skated here, by performance id
	bots: { [string]: { outcomes: { [number]: RoutineChart.Outcome }, stop: () -> () } },
	cleanup: { () -> () },
	playArea: GuiObject?,
	-- takeoffs being held, by index: when each was pressed
	active: { [number]: number },
	reported: { [number]: boolean },
	localOutcomes: { [number]: RoutineChart.Outcome },
	-- by segment index: jumps landed right on time
	perfect: { [number]: boolean },
	-- my hits in a row in this jump, for their rising pitch
	streak: number,
}

return PerformanceServiceClient :: PerformanceServiceClient
