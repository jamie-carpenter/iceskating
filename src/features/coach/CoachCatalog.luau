-- The ladder of coaches, from the rink coach every skater starts with up to an Olympic coach. Each
-- coach teaches harder jumps and spins (TrickCatalog tricks with that coach level), and readies the
-- skater for a harder competition: higher skill targets, above all strength for the bigger jumps,
-- and more gold for completing it. Hiring the next coach costs gold.
export type Coach = {
	-- 1 for the first coach, up the ladder
	level: number,
	name: string,
	title: string,
	-- the competition this coach readies the skater for
	competition: string,
	-- gold to hire (0 for the first coach)
	price: number,
	-- skills needed to be ready for this coach's competition
	targets: { jumps: number, spins: number, strength: number },
	-- gold for completing this coach's competition
	reward: number,
}

local CoachCatalog = {}

CoachCatalog.coaches = {
	{
		level = 1,
		name = "Coach Penny",
		title = "Rink Coach",
		competition = "Rink Show",
		price = 0,
		targets = { jumps = 150, spins = 100, strength = 300 },
		reward = 150,
	},
	{
		level = 2,
		name = "Coach Marco",
		title = "Club Coach",
		competition = "Club Cup",
		price = 300,
		targets = { jumps = 400, spins = 250, strength = 1200 },
		reward = 350,
	},
	{
		level = 3,
		name = "Coach Ingrid",
		title = "Regional Coach",
		competition = "Regional Championship",
		price = 900,
		targets = { jumps = 900, spins = 550, strength = 3500 },
		reward = 900,
	},
	{
		level = 4,
		name = "Coach Hana",
		title = "National Coach",
		competition = "National Championship",
		price = 2500,
		targets = { jumps = 1800, spins = 1100, strength = 8000 },
		reward = 2000,
	},
	{
		level = 5,
		name = "Coach Elena",
		title = "World Coach",
		competition = "World Championship",
		price = 6000,
		targets = { jumps = 3500, spins = 2000, strength = 18000 },
		reward = 4500,
	},
	{
		level = 6,
		name = "Coach Viktor",
		title = "Olympic Coach",
		competition = "Olympic Games",
		price = 15000,
		targets = { jumps = 6000, spins = 3500, strength = 40000 },
		reward = 10000,
	},
} :: { Coach }

-- The coach at `level` (clamped to the ladder).
function CoachCatalog.get(level: number): Coach
	return CoachCatalog.coaches[math.clamp(level, 1, #CoachCatalog.coaches)]
end

-- The coach after `level`, or nil at the top of the ladder.
function CoachCatalog.nextCoach(level: number): Coach?
	return CoachCatalog.coaches[level + 1]
end

return CoachCatalog
