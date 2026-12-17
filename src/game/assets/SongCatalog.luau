-- Songs for routines, all from Roblox's licensed music library (Creator Store audio from APM Music,
-- DistroKid and TooLost, free to use in experiences), grouped by round theme. Each has a 20-second
-- section the routine is skated to: `sectionStart` is on a beat, and `bpm` is the tempo there. Both
-- were measured by analysing the audio (loud, steady-beat stretches), so a tempo can be refined by
-- ear if the notes ever feel early or late on one song.
export type Theme = "Winter" | "Jazz" | "Disco" | "Gala" | "Arcade" | "Sea" | "Villain" | "Olympic"

export type Song = {
	id: string,
	name: string,
	theme: Theme,
	bpm: number,
	-- seconds into the track where the routine's section starts
	sectionStart: number,
}

local function song(theme: Theme, id: string, name: string, bpm: number, sectionStart: number): Song
	return { id = id, name = name, theme = theme, bpm = bpm, sectionStart = sectionStart }
end

local SongCatalog = {}

SongCatalog.songs = {
	song("Winter", "111997473760383", "Snowbound Sanctuary", 115.06, 188.29),
	song("Winter", "1836660728", "Jingle Bells/Deck The Halls", 100.45, 32.46),
	song("Jazz", "94616753856880", "Ballroom Bounce", 124.97, 128.19),
	song("Jazz", "118385947221340", "Jitterbug Jump", 137.46, 131.40),
	song("Disco", "109593406962087", "Funk the Disco", 112.14, 75.02),
	song("Disco", "130633590241078", "Disco Funk Groove", 129.41, 34.05),
	song("Gala", "1836282370", "Swan Lake: Waltz (Tchaikovsky)", 127.85, 239.42),
	song("Gala", "1848047656", "The Nutcracker: March (Tchaikovsky)", 131.27, 129.19),
	song("Gala", "1848047667", "The Nutcracker: Sugar Plum Fairy (Tchaikovsky)", 102.83, 57.57),
	song("Gala", "139660145705193", "The Nutcracker: Dance of the Reed-Flutes (Tchaikovsky)", 121.84, 39.37),
	song("Arcade", "140486290054589", "Insert Coin", 100.00, 93.01),
	song("Arcade", "80098814240104", "Neon Joystick", 140.02, 171.12),
	song("Sea", "73182362541595", "Summer Air Chill House", 125.53, 145.09),
	song("Sea", "135711118647783", "Saltwater Summer Nights", 119.00, 209.28),
	song("Villain", "1839696881", "Dangerous Menace", 89.96, 35.01),
	song("Villain", "9042592568", "Time Bomb", 105.94, 108.35),
	song("Villain", "1847017441", "Rock Hammer C", 117.65, 26.50),
	song("Olympic", "9042799690", "Sound of Victory", 129.87, 75.45),
	song("Olympic", "1836484045", "Gravitate", 133.53, 53.37),
} :: { Song }

local byId: { [string]: Song } = {}
for _, entry in SongCatalog.songs do
	byId[entry.id] = entry
end

function SongCatalog.get(id: string): Song?
	return byId[id]
end

-- The songs for `theme`.
function SongCatalog.forTheme(theme: Theme): { Song }
	local found = {}
	for _, entry in SongCatalog.songs do
		if entry.theme == theme then
			table.insert(found, entry)
		end
	end
	return found
end

-- A random song (a theme's, when one is given and it has any).
function SongCatalog.pick(rng: Random, theme: Theme?): Song
	local pool = if theme then SongCatalog.forTheme(theme) else SongCatalog.songs
	if #pool == 0 then
		pool = SongCatalog.songs
	end
	return pool[rng:NextInteger(1, #pool)]
end

return SongCatalog
