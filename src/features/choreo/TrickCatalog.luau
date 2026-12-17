-- Every jump and spin a skater can put in a routine. Coaches teach them (see CoachCatalog): a
-- trick is unlocked once the skater's coach is at least the trick's coach level. Difficulty runs
-- from 1 to MAX_DIFFICULTY: harder jumps pack more beats into the rhythm game and harder spins have
-- a narrower, faster gold zone, and both train their skill faster. A routine is ROUTINE_JUMPS
-- different jumps then ROUTINE_SPINS different spins.
export type Kind = "Jump" | "Spin"
-- How the body holds a spin (each is a position in SkatePoses, but Combination runs through several).
export type SpinPose = "TwoFoot" | "Upright" | "Sit" | "Camel" | "Layback" | "Biellmann" | "Combination"

export type Trick = {
	id: string,
	name: string,
	kind: Kind,
	-- 1 (easiest) to MAX_DIFFICULTY
	difficulty: number,
	-- the coach level that teaches it
	coach: number,
	-- jumps: turns in the air
	turns: number,
	-- spins: how the body holds it
	pose: SpinPose,
}

local function jump(id: string, name: string, coach: number, difficulty: number, turns: number): Trick
	return { id = id, name = name, kind = "Jump", difficulty = difficulty, coach = coach, turns = turns, pose = "Upright" }
end

local function spin(id: string, name: string, coach: number, difficulty: number, pose: SpinPose): Trick
	return { id = id, name = name, kind = "Spin", difficulty = difficulty, coach = coach, turns = 0, pose = pose }
end

local TrickCatalog = {}

TrickCatalog.ROUTINE_JUMPS = 3
TrickCatalog.ROUTINE_SPINS = 2
TrickCatalog.MAX_DIFFICULTY = 10

-- in display order: by coach, easiest first
TrickCatalog.tricks = {
	-- Rink Coach
	jump("waltz", "Waltz Jump", 1, 1, 0.5),
	jump("toeloop", "Toe Loop", 1, 1, 1),
	jump("salchow", "Salchow", 1, 1, 1),
	spin("twofootspin", "Two-Foot Spin", 1, 1, "TwoFoot"),
	spin("scratchspin", "Scratch Spin", 1, 1, "Upright"),
	-- Club Coach
	jump("loop", "Loop Jump", 2, 2, 1),
	jump("flip", "Flip", 2, 2, 1),
	jump("lutz", "Lutz", 2, 2, 1),
	spin("sitspin", "Sit Spin", 2, 2, "Sit"),
	-- Regional Coach
	jump("axel", "Axel", 3, 3, 1.5),
	jump("doubletoeloop", "Double Toe Loop", 3, 3, 2),
	jump("doublesalchow", "Double Salchow", 3, 3, 2),
	spin("camelspin", "Camel Spin", 3, 3, "Camel"),
	-- National Coach
	jump("doubleloop", "Double Loop", 4, 4, 2),
	jump("doubleflip", "Double Flip", 4, 4, 2),
	jump("doublelutz", "Double Lutz", 4, 4, 2),
	jump("doubleaxel", "Double Axel", 4, 5, 2.5),
	spin("laybackspin", "Layback Spin", 4, 4, "Layback"),
	spin("flyingcamel", "Flying Camel", 4, 4, "Camel"),
	-- World Coach
	jump("tripletoeloop", "Triple Toe Loop", 5, 5, 3),
	jump("triplesalchow", "Triple Salchow", 5, 5, 3),
	jump("tripleloop", "Triple Loop", 5, 6, 3),
	jump("tripleflip", "Triple Flip", 5, 6, 3),
	jump("triplelutz", "Triple Lutz", 5, 6, 3),
	jump("tripleaxel", "Triple Axel", 5, 7, 3.5),
	spin("biellmannspin", "Biellmann Spin", 5, 5, "Biellmann"),
	spin("flyingsitspin", "Flying Sit Spin", 5, 5, "Sit"),
	-- Olympic Coach
	jump("quadtoeloop", "Quad Toe Loop", 6, 8, 4),
	jump("quadsalchow", "Quad Salchow", 6, 8, 4),
	jump("quadlutz", "Quad Lutz", 6, 9, 4),
	jump("quadaxel", "Quadruple Axel", 6, 10, 4.5),
	spin("combospin", "Combination Spin", 6, 6, "Combination"),
} :: { Trick }

local byId: { [string]: Trick } = {}
for _, entry in TrickCatalog.tricks do
	byId[entry.id] = entry
end

function TrickCatalog.get(id: string): Trick?
	return byId[id]
end

-- Whether a skater whose coach is at `coachLevel` has been taught the trick.
function TrickCatalog.isUnlocked(id: string, coachLevel: number): boolean
	local entry = byId[id]
	return entry ~= nil and entry.coach <= coachLevel
end

-- The routine's slot kinds, in order: its jumps, then its spins.
function TrickCatalog.slotKind(index: number): Kind
	return if index <= TrickCatalog.ROUTINE_JUMPS then "Jump" else "Spin"
end

function TrickCatalog.routineLength(): number
	return TrickCatalog.ROUTINE_JUMPS + TrickCatalog.ROUTINE_SPINS
end

-- The routine every skater starts with: the first jumps and spins in the catalog.
function TrickCatalog.defaultRoutine(): { string }
	local routine = {}
	for index = 1, TrickCatalog.routineLength() do
		local kind = TrickCatalog.slotKind(index)
		for _, entry in TrickCatalog.tricks do
			if entry.kind == kind and entry.coach == 1 and not table.find(routine, entry.id) then
				table.insert(routine, entry.id)
				break
			end
		end
	end
	return routine
end

-- Whether `routine` is a full routine (its jumps then its spins, all different) the skater has been
-- taught.
function TrickCatalog.isValidRoutine(routine: { string }, coachLevel: number): boolean
	if #routine ~= TrickCatalog.routineLength() then
		return false
	end
	for index, id in routine do
		local entry = if type(id) == "string" then byId[id] else nil
		if not entry or entry.kind ~= TrickCatalog.slotKind(index) or entry.coach > coachLevel then
			return false
		end
		if table.find(routine, id) ~= index then
			return false
		end
	end
	return true
end

-- The routine a skater actually performs: their saved one if it is still valid, else the default.
function TrickCatalog.resolveRoutine(saved: { string }, coachLevel: number): { string }
	return if TrickCatalog.isValidRoutine(saved, coachLevel) then table.clone(saved) else TrickCatalog.defaultRoutine()
end

-- The routine's tricks of `kind`, in order.
function TrickCatalog.routineTricks(routine: { string }, kind: Kind): { Trick }
	local found = {}
	for _, id in routine do
		local entry = byId[id]
		if entry and entry.kind == kind then
			table.insert(found, entry)
		end
	end
	return found
end

return TrickCatalog
