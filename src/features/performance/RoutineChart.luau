-- Turns a routine into the timeline everyone shares: a program of segments, each a jump (rhythm hit
-- objects, then the jump) or a spin (the spin minigame, started wherever the skater is). A
-- practice is the routine's jumps; a competition is jumps and spins shuffled into a new order each
-- time. Built the same on every machine from the kind, the routine and a seed, so the server only
-- has to send those. Also works out the jumps skill a practice trains, and lays the skating path
-- out on the rink.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)

local CONFIG = GameConfig.performance
local COMPETITION = GameConfig.competition

-- keeps hit objects clear of the play area's edges (positions are 0 to 1 across it)
local EDGE = 0.16
-- and above the landing's place, by the skater's feet
local LOWEST = 0.6
-- how far apart one note and the next are, in heights of the play area, which is about this many
-- times as wide as it is tall
local HOP_MIN = 0.62
local HOP_MAX = 0.95
local AREA_ASPECT = 2.2
local HOP_TRIES = 24
-- the jump skated when the routine has none
local DEFAULT_JUMP = "waltz"

export type Kind = "Practice" | "Round" | "Competition"
export type Outcome = "Clean" | "Bobble" | "Fall"
export type Grade = "Perfect" | "Good" | "Miss"
-- an Edge is the automatic edge work between the others: no input, just the skater carving
export type SegmentKind = "Jump" | "Spin" | "Edge"

-- A note (press it on its beat), the takeoff (press it, hold, and let go at endTime) or the landing
-- (press anywhere as the skater touches down).
export type HitObject = {
	kind: "Circle" | "Takeoff" | "Landing",
	-- seconds from the routine start
	time: number,
	endTime: number,
	-- position in the play area, (0, 0) top left to (1, 1) bottom right
	pos: Vector2,
	-- which segment of the program it belongs to, and its number within that segment
	trick: number,
	number: number,
}

export type Segment = {
	kind: SegmentKind,
	-- the jump skated, or the routine's spin a spin segment is named for (nil for a plain spin)
	trick: TrickCatalog.Trick?,
	-- seconds from the routine start
	start: number,
	finish: number,
	-- when the jump leaves the ice (a spin's start)
	takeoff: number,
}

export type Chart = {
	objects: { HitObject },
	segments: { Segment },
	-- seconds of the whole program
	length: number,
}

local RoutineChart = {}

-- how far through a jump's time after takeoff it lands (the rest is the landing reaction)
RoutineChart.LANDING_SHARE = 0.5
-- where the landing prompt shows in the play area: by the skater's feet
local LANDING_POS = Vector2.new(0.5, 0.84)

local function clampPos(pos: Vector2): Vector2
	return Vector2.new(math.clamp(pos.X, EDGE, 1 - EDGE), math.clamp(pos.Y, EDGE, LOWEST))
end

-- Somewhere new for the next note: clear of the last one (so their bubbles don't overlap and the
-- trail between them has room to show) but not a long reach away.
local function hop(rng: Random, from: Vector2): Vector2
	local best, bestMiss = from, math.huge
	for _ = 1, HOP_TRIES do
		local pos = clampPos(Vector2.new(rng:NextNumber(), rng:NextNumber()))
		local apart = ((pos - from) * Vector2.new(AREA_ASPECT, 1)).Magnitude
		local miss = math.max(HOP_MIN - apart, apart - HOP_MAX, 0)
		if miss < bestMiss then
			best, bestMiss = pos, miss
		end
		if miss == 0 then
			break
		end
	end
	return best
end

-- The order of segments: a practice's jumps, or a competition's jumps and spins shuffled.
local function program(kind: Kind, seed: number): { SegmentKind }
	local kinds: { SegmentKind } = {}
	if kind == "Practice" then
		for _ = 1, CONFIG.practiceJumps do
			table.insert(kinds, "Jump")
		end
		return kinds
	end
	for _ = 1, COMPETITION.program.jumps do
		table.insert(kinds, "Jump")
	end
	for _ = 1, COMPETITION.program.spins do
		table.insert(kinds, "Spin")
	end
	local rng = Random.new(seed)
	for i = #kinds, 2, -1 do
		local j = rng:NextInteger(1, i)
		kinds[i], kinds[j] = kinds[j], kinds[i]
	end
	return kinds
end

-- The beat at or before `t` (chart time 0 is on a beat).
local function beatAtOrBefore(t: number, beat: number): number
	return math.floor(t / beat + 1e-6) * beat
end

-- When the jump in a segment starting at `start` takes off: the last beat by takeoffBy.
local function takeoffTime(start: number, beat: number): number
	return beatAtOrBefore(start + CONFIG.takeoffBy, beat)
end

-- When the jump in `segment` touches down.
function RoutineChart.landsAt(segment: Segment): number
	return segment.takeoff + (segment.finish - segment.takeoff) * RoutineChart.LANDING_SHARE
end

-- The hit objects for the jump in `segment` (number `index` of the program): notes on the song's
-- beats (`beat` seconds apart), then the takeoff hold and the landing.
local function addBeats(objects: { HitObject }, segment: Segment, index: number, seed: number, beat: number)
	local trick = segment.trick :: TrickCatalog.Trick
	-- harder jumps pack more notes into the same window
	local wanted = math.round(CONFIG.beatsBase + CONFIG.beatsPerDifficulty * trick.difficulty)
	-- the last note is the takeoff, held for a beat (two of a fast song's) until the jump
	local lastTime = segment.takeoff - beat * (if beat < CONFIG.shortBeat then 2 else 1)
	-- the notes count back from there on whole beats, which small hands can keep up with
	local room = math.floor((lastTime - (segment.start + CONFIG.beatsFrom)) / beat + 1e-6)
	local count = math.max(1, math.min(wanted, room + 1))
	local times = {}
	for j = count - 1, 0, -1 do
		table.insert(times, lastTime - j * beat)
	end

	local rng = Random.new(seed + index * 7919)
	local pos = Vector2.new(rng:NextNumber(0.25, 0.75), rng:NextNumber(0.25, 0.55))
	for number, time in times do
		local isTakeoff = number == #times
		table.insert(objects, {
			kind = if isTakeoff then "Takeoff" else "Circle",
			time = time,
			endTime = if isTakeoff then segment.takeoff else time,
			pos = pos,
			trick = index,
			number = number,
		})
		pos = hop(rng, pos)
	end

	local lands = RoutineChart.landsAt(segment)
	table.insert(objects, {
		kind = "Landing",
		time = lands,
		endTime = lands,
		pos = LANDING_POS,
		trick = index,
		number = #times + 1,
	})
end

-- The program of `kind` for `routine`, built from `seed`, its notes on a song with `bpm` beats a
-- minute whose section starts on a beat at chart time 0.
function RoutineChart.build(kind: Kind, routine: { string }, seed: number, bpm: number): Chart
	local beat = 60 / bpm
	local jumps = TrickCatalog.routineTricks(routine, "Jump")
	if #jumps == 0 then
		table.insert(jumps, TrickCatalog.get(DEFAULT_JUMP) :: TrickCatalog.Trick)
	end
	local spins = TrickCatalog.routineTricks(routine, "Spin")

	local objects, segments = {}, {}
	local t = 0
	local jumpCount, spinCount = 0, 0
	local kinds = program(kind, seed)
	for index, segmentKind in kinds do
		local segment: Segment
		if segmentKind == "Jump" then
			jumpCount += 1
			segment = {
				kind = "Jump",
				trick = jumps[(jumpCount - 1) % #jumps + 1],
				start = t,
				finish = t + CONFIG.jumpLength,
				takeoff = takeoffTime(t, beat),
			}
			-- its notes belong to its place among all the segments, edges included
			addBeats(objects, segment, #segments + 1, seed + index, beat)
		else
			spinCount += 1
			segment = {
				kind = "Spin",
				trick = if #spins > 0 then spins[(spinCount - 1) % #spins + 1] else nil,
				start = t,
				finish = t + COMPETITION.spinLength,
				takeoff = t,
			}
		end
		table.insert(segments, segment)
		t = segment.finish
		if index < #kinds then
			-- edge work into the next one
			local edge: Segment = {
				kind = "Edge",
				trick = nil,
				start = t,
				finish = t + CONFIG.edgeBeats * beat,
				takeoff = t,
			}
			table.insert(segments, edge)
			t = edge.finish
		end
	end
	return { objects = objects, segments = segments, length = t }
end

-- The segment being skated at time `t`, and its index.
function RoutineChart.segmentAt(chart: Chart, t: number): (Segment?, number?)
	for index, segment in chart.segments do
		if t >= segment.start and t < segment.finish then
			return segment, index
		end
	end
	return nil, nil
end

-- The next jump or spin to start after time `t`, and its index (edge work is skipped).
function RoutineChart.nextSegment(chart: Chart, t: number): (Segment?, number?)
	for index, segment in chart.segments do
		if segment.start > t and segment.kind ~= "Edge" then
			return segment, index
		end
	end
	return nil, nil
end

-- A segment's name for the screen.
function RoutineChart.segmentName(segment: Segment): string
	if segment.trick then
		return segment.trick.name
	end
	return if segment.kind == "Spin" then "Spin" else "Jump"
end

local function credit(grade: Grade): number
	return if grade == "Perfect" then 1 elseif grade == "Good" then CONFIG.goodCredit else 0
end

-- How well a jump was skated, 0 to 1: the average of its notes, then its takeoff and its landing,
-- which count for a share of their own however many notes there are. Missing either one alone is enough
-- to spoil a clean jump, and a good landing can save a poor run-up.
function RoutineChart.accuracy(notes: { Grade }, takeoff: Grade, landing: Grade): number
	local total = 0
	for _, grade in notes do
		total += credit(grade)
	end
	local average = if #notes > 0 then total / #notes else credit(takeoff)
	return average * (1 - CONFIG.takeoffShare - CONFIG.landingShare)
		+ credit(takeoff) * CONFIG.takeoffShare
		+ credit(landing) * CONFIG.landingShare
end

function RoutineChart.outcome(accuracy: number): Outcome
	if accuracy >= CONFIG.cleanAt then
		return "Clean"
	elseif accuracy >= CONFIG.bobbleAt then
		return "Bobble"
	end
	return "Fall"
end

-- The jumps skill a practice trains from its jumps' outcomes (a jump with no outcome counts as a
-- fall): harder jumps train more.
function RoutineChart.jumpSkill(chart: Chart, outcomes: { [number]: Outcome }): number
	local skill = 0
	for index, segment in chart.segments do
		if segment.kind == "Jump" and segment.trick then
			local multiplier = CONFIG.outcomeMultiplier[outcomes[index] or "Fall"] or 0
			skill += segment.trick.difficulty * CONFIG.skillPerDifficulty * multiplier
		end
	end
	return math.round(skill)
end

-- The oval the skater glides around: centre on top of the rink, and its two radii.
function RoutineChart.rinkPath(rink: BasePart): (CFrame, number, number)
	local top = rink.CFrame * CFrame.new(0, rink.Size.Y / 2, 0)
	return top, math.max(rink.Size.X / 2 - 8, 4), math.max(rink.Size.Z / 2 - 6, 3)
end

-- Where on the oval the routine starts, as an angle (also the server's teleport point).
RoutineChart.START_ANGLE = math.pi / 2

function RoutineChart.pathPoint(rink: BasePart, angle: number): Vector3
	local top, radiusX, radiusZ = RoutineChart.rinkPath(rink)
	return (top * CFrame.new(radiusX * math.cos(angle), 0, radiusZ * math.sin(angle))).Position
end

return RoutineChart
