-- The round themes from the design: each pairs a look for the dress-up with a set of songs
-- (SongCatalog, by the same theme id).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SongCatalog = require(ReplicatedStorage.Source.Game.Assets.SongCatalog)

-- What dressing for a theme looks like (used to dress the bots): OutfitCatalog clothing and hair
-- colour and texture ids, the headwear that suits it (if any) and a MakeupCatalog look.
export type ThemeStyle = {
	colors: { string },
	textures: { string },
	hairColors: { string },
	headwear: { string },
	makeup: string,
}

export type RoundTheme = {
	id: SongCatalog.Theme,
	name: string,
	-- what to dress for
	cue: string,
	style: ThemeStyle,
}

local function style(
	colors: { string },
	textures: { string },
	hairColors: { string },
	headwear: { string },
	makeup: string
): ThemeStyle
	return { colors = colors, textures = textures, hairColors = hairColors, headwear = headwear, makeup = makeup }
end

local RoundThemes = {}

RoundThemes.themes = {
	{
		id = "Winter",
		name = "Winter Wonderland",
		cue = "Whites, silver, fur trim",
		style = style(
			{ "snow", "ice", "silver" },
			{ "satin", "crystal" },
			{ "platinum", "blonde" },
			{ "tiara", "beanie" },
			"icequeen"
		),
	},
	{
		id = "Jazz",
		name = "Jazz Club Night",
		cue = "Sequins, fedoras, gloves",
		style = style(
			{ "midnight", "gold", "ruby" },
			{ "sequins", "velvet" },
			{ "black", "auburn" },
			{},
			"stageglam"
		),
	},
	{
		id = "Disco",
		name = "Disco on Ice",
		cue = "Metallics, flares, glitter",
		style = style(
			{ "gold", "silver", "lilac" },
			{ "sequins", "glow" },
			{ "blonde", "pink" },
			{},
			"stageglam"
		),
	},
	{
		id = "Gala",
		name = "Swan Lake Gala",
		cue = "Tutus, feathers, black vs white",
		style = style(
			{ "snow", "midnight" },
			{ "satin", "sequins" },
			{ "black", "platinum" },
			{ "tiara" },
			"sugarplum"
		),
	},
	{
		id = "Arcade",
		name = "Neon Arcade",
		cue = "Neon, LED trims, visors",
		style = style(
			{ "mint", "sapphire", "blush" },
			{ "glow" },
			{ "teal", "blue", "pink" },
			{ "beanie" },
			"stageglam"
		),
	},
	{
		id = "Sea",
		name = "Under the Sea",
		cue = "Scales, pearls, flowing fabric",
		style = style(
			{ "ice", "mint", "sapphire" },
			{ "crystal", "sequins" },
			{ "teal", "lavender" },
			{},
			"natural"
		),
	},
	{
		id = "Villain",
		name = "Villain Era",
		cue = "Capes, red and black, spikes",
		style = style(
			{ "midnight", "ruby" },
			{ "velvet", "sequins" },
			{ "black", "auburn" },
			{},
			"midnight"
		),
	},
	{
		id = "Olympic",
		name = "Olympic Gold",
		cue = "National colours, classic dress",
		style = style(
			{ "gold", "ruby", "sapphire", "snow" },
			{ "satin" },
			{ "brown", "blonde" },
			{ "tiara" },
			"natural"
		),
	},
} :: { RoundTheme }

local byId: { [string]: RoundTheme } = {}
for _, theme in RoundThemes.themes do
	byId[theme.id] = theme
end

function RoundThemes.get(id: string): RoundTheme?
	return byId[id]
end

-- `count` different themes at random.
function RoundThemes.pick(rng: Random, count: number): { RoundTheme }
	local pool = table.clone(RoundThemes.themes)
	for i = #pool, 2, -1 do
		local j = rng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	return { table.unpack(pool, 1, math.min(count, #pool)) }
end

return RoundThemes
