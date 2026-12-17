-- Every tunable number for the game lives here.
return {
	wardrobe = {
		-- CollectionService tag on the clickable item displays; each carries an "ItemId" attribute
		itemTag = "WardrobeItem",
		-- CollectionService tag on the clickable part of each makeup station (e.g. its mirror)
		makeupTag = "MakeupStation",
		-- CollectionService tag on the clickable part of each hair station; hairstyles are picked
		-- there rather than from item displays
		hairTag = "HairStation",
		-- how close a skater must be to click an item display
		clickRange = 14,
		-- the server rejects customizing from farther than this from the clicked display or station
		-- (slack over clickRange for lag); the client also closes the window past it
		styleRange = 18,
	},
	choreo = {
		-- CollectionService tag on the clickable part of each choreo station
		stationTag = "ChoreoStation",
		clickRange = 14,
		-- the server rejects routine changes from farther than this from a station (slack
		-- over clickRange for lag); the client also closes the window past it
		useRange = 18,
	},
	strength = {
		-- CollectionService tag on the clickable part of each piece of gym equipment; each carries an
		-- "EquipmentId" attribute (a StrengthCatalog equipment id)
		equipmentTag = "StrengthEquipment",
		clickRange = 14,
		-- the server rejects reps from farther than this from the clicked part (slack over
		-- clickRange for lag); the client also closes the window past it
		useRange = 18,
		-- the most reps per second that count; faster clicks are dropped
		maxClicksPerSecond = 12,
	},
	spin = {
		-- CollectionService tag on each spin pad (a flat part skaters spin in the middle of)
		stationTag = "SpinStation",
		clickRange = 14,
		-- the server rejects spins from farther than this from the pad (slack over clickRange for lag);
		-- the client also closes the window past it
		useRange = 18,
		-- seconds of "3, 2, 1" before the spin starts, and how long a spin lasts if nothing goes wrong
		countdown = 3,
		length = 12,
		-- the needle runs from 0 to 1: it starts in the middle of the gold zone, rises this much per
		-- second while the button is held and falls this much per second while it isn't
		accel = 0.8,
		decel = 0.6,
		-- the gold zone the needle has to stay in: its width (share of the gauge) at the start and the
		-- end of the spin, the range its centre drifts within, and how fast it drifts (cycles a second)
		zoneStart = 0.44,
		zoneEnd = 0.32,
		zoneMin = 0.32,
		zoneMax = 0.74,
		drift = 0.09,
		-- rotations per second at full speed
		maxRotationsPerSecond = 4,
		-- seconds outside the zone before the skater falls (too fast) or the spin stalls (too slow);
		-- back inside the zone the wobble settles at the same rate
		wobbleTime = 2.8,
		-- the last moment of a spin is its finishing pose
		poseTime = 0.35,
		-- spins skill per rotation done inside the zone, times the spin's difficulty
		skillPerRotation = 1,
		-- each difficulty past 1 narrows the zone's end width by this much (to no less than
		-- zoneEndMin) and speeds its drift up by this share
		zoneEndPerDifficulty = 0.015,
		zoneEndMin = 0.18,
		driftPerDifficulty = 0.1,
		-- how long the result shows before the next spin can start
		resultsTime = 2,
	},
	coach = {
		-- CollectionService tag on the clickable part of the coach station
		stationTag = "CoachStation",
		clickRange = 14,
		useRange = 18,
	},
	round = {
		-- rounds run on the competition rink; with them off, the judges' desk runs competitions
		enabled = true,
		-- seconds of each phase (dress-up is short for testing; the design calls for 1:30)
		intermission = 10,
		themeVote = 10,
		prep = 60,
		-- TESTING ONLY, take out before release: a button that ends dress-up early (Studio only)
		testSkip = true,
		results = 20,
		-- the star vote opens this long before a routine ends and stays open this long after
		voteBefore = 5,
		voteAfter = 5,
		-- skaters per round; the rest go first next round
		maxPerformers = 6,
		-- bot skaters added to every round, for testing judging
		bots = 1,
		-- a player who joins with less than this left of dress-up sits the round out
		lateJoin = 30,
		-- share of the final score from the technical score; the rest is the lobby's stars
		technicalWeight = 0.5,
		-- rotations that make a spin worth full technical marks
		fullSpin = 12,
		-- share of the coach's gold reward each placing earns: 1st, 2nd, 3rd, then everyone else
		placeShare = { 1, 0.7, 0.5, 0.3 },
	},
	competition = {
		-- the skill targets to be ready, and the gold for completing, are set by the coach (CoachCatalog)
		-- CollectionService tag on the judges' desk that opens the competition window
		deskTag = "CompetitionDesk",
		clickRange = 14,
		useRange = 18,
		-- a competition is a program of jump and spin segments, shuffled each time: this many of
		-- each. Jumps are the routine's jumps; a spin starts wherever the skater is
		program = { jumps = 2, spins = 2 },
		-- seconds a spin segment lasts
		spinLength = 4,
		-- seconds before each segment that the skater is told what's coming
		warnTime = 2,
	},
	performance = {
		-- CollectionService tag on the competition rink, where everyone watches
		rinkTag = "PerformanceRink",
		-- CollectionService tag on the practice rinks, where a skater trains jumps on their own
		practiceTag = "JumpStation",
		clickRange = 20,
		useRange = 30,
		-- seconds of "3, 2, 1" before the routine starts
		countdown = 3,
		-- jump segments in a practice (the routine's jumps, in turn)
		practiceJumps = 4,
		-- seconds of one jump segment
		jumpLength = 4.5,
		-- between segments the skater carves an edge on their own (no input), this many beats long
		edgeBeats = 2,
		-- within a jump segment (seconds from its start): its notes sit on the song's beats from
		-- beatsFrom on, and the last one is the takeoff: hold it for a beat (two, if beats are
		-- shorter than shortBeat) and let go on the last beat by takeoffBy. The jump and its landing fill the rest of the segment
		beatsFrom = 0.5,
		takeoffBy = 3,
		shortBeat = 0.56,
		-- notes per jump: beatsBase + beatsPerDifficulty * difficulty, rounded
		beatsBase = 2.7,
		beatsPerDifficulty = 0.3,
		-- seconds a note shows before its beat, while its bubble closes in
		approachTime = 1.2,
		-- a note's width as a share of the play area's height (the area fills most of the screen)
		circleSize = 0.17,
		-- how far from a note's centre (in its radii) a click still counts. Touches count anywhere
		hitRadius = 1.9,
		-- hit windows (seconds either side of a beat), kept wide: the players are young
		perfectWindow = 0.16,
		goodWindow = 0.38,
		-- a landing can only be this late (seconds), so the skater's reaction isn't kept waiting
		landLate = 0.26,
		-- the takeoff can be pressed this long before its beat, or up to holdLeast before the jump. Let go
		-- after at least this share of the hold and it still counts; held too long, it goes by itself
		-- after holdLate
		holdEarly = 0.6,
		holdLeast = 0.12,
		holdEnough = 0.45,
		holdLate = 0.2,
		-- shares of a jump's accuracy from its takeoff and its landing (the notes make up the rest)
		takeoffShare = 0.31,
		landingShare = 0.32,
		-- accuracy (perfect = 1, good = goodCredit, miss = 0) needed per outcome; below bobbleAt is a
		-- fall
		goodCredit = 0.8,
		cleanAt = 0.68,
		bobbleAt = 0.2,
		-- jumps skill a practice jump trains: difficulty * skillPerDifficulty * outcome multiplier
		skillPerDifficulty = 10,
		outcomeMultiplier = { Clean = 1, Bobble = 0.5, Fall = 0 },
		-- how long the result shows before everyone goes back
		resultsTime = 3,
		-- volumes of the song and of the rhythm game's sound effects
		musicVolume = 0.6,
		sfxVolume = 1,
		-- seconds added to where the song plays, to line its beats up with the notes (tune by ear)
		audioOffset = 0,
	},
}
