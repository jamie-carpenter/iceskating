-- Everything the makeup station offers. Each feature (eyes, lips, ...) takes a color from its own
-- palette and, for some, a finish; any feature can be left bare. Looks are preset combinations
-- across every feature. Placeholder rendering is small colored blocks on the face
-- (CharacterMakeupServer); when the art lands, colors and finishes drive face textures instead.
export type Swatch = {
	id: string,
	name: string,
	color: Color3,
}

export type Finish = {
	id: string,
	name: string,
	material: Enum.Material,
}

export type Feature = {
	id: string,
	name: string,
	colors: { Swatch },
	-- finish ids this feature offers; empty means it has none
	finishes: { string },
}

-- What is applied for one feature.
export type Applied = {
	color: string,
	finish: string?,
}

-- feature id -> what is applied; a missing feature is bare
export type Makeup = { [string]: Applied }

export type Look = {
	id: string,
	name: string,
	makeup: Makeup,
}

local function swatch(id: string, name: string, hex: string): Swatch
	return { id = id, name = name, color = Color3.fromHex(hex) }
end

local MakeupCatalog = {}

MakeupCatalog.finishes = {
	{ id = "matte", name = "Matte", material = Enum.Material.SmoothPlastic },
	{ id = "shimmer", name = "Shimmer", material = Enum.Material.Foil },
	{ id = "gloss", name = "Gloss", material = Enum.Material.Glass },
} :: { Finish }

MakeupCatalog.features = {
	{
		id = "eyes",
		name = "Eyes",
		colors = {
			swatch("brown", "Brown", "6B4226"),
			swatch("hazel", "Hazel", "8E7618"),
			swatch("green", "Green", "3FA34D"),
			swatch("blue", "Blue", "3E7BFA"),
			swatch("grey", "Grey", "8C99A6"),
			swatch("violet", "Violet", "8B5CF6"),
			swatch("ice", "Ice", "9EDCFF"),
		},
		finishes = {},
	},
	{
		id = "eyeshadow",
		name = "Shadow",
		colors = {
			swatch("frost", "Frost", "DDF3FF"),
			swatch("pink", "Pink", "FF9EC4"),
			swatch("lilac", "Lilac", "B58CFF"),
			swatch("sky", "Sky", "7CC8FF"),
			swatch("gold", "Gold", "FFC83D"),
			swatch("silver", "Silver", "C9D2DC"),
			swatch("smoky", "Smoky", "3A3F4A"),
		},
		finishes = { "matte", "shimmer" },
	},
	{
		id = "lips",
		name = "Lips",
		colors = {
			swatch("nude", "Nude", "D9A38C"),
			swatch("pink", "Pink", "FF8FC7"),
			swatch("rose", "Rose", "E5677F"),
			swatch("coral", "Coral", "FF7A59"),
			swatch("red", "Red", "C81E3A"),
			swatch("berry", "Berry", "8E2A5B"),
			swatch("plum", "Plum", "5B2245"),
		},
		finishes = { "matte", "gloss", "shimmer" },
	},
	{
		id = "blush",
		name = "Blush",
		colors = {
			swatch("peach", "Peach", "FFB4A2"),
			swatch("pink", "Pink", "FF9EC4"),
			swatch("rose", "Rose", "F08AA0"),
		},
		finishes = {},
	},
} :: { Feature }

MakeupCatalog.looks = {
	{
		id = "natural",
		name = "Natural",
		makeup = {
			eyes = { color = "brown" },
			lips = { color = "nude", finish = "matte" },
			blush = { color = "peach" },
		},
	},
	{
		id = "icequeen",
		name = "Ice Queen",
		makeup = {
			eyes = { color = "ice" },
			eyeshadow = { color = "frost", finish = "shimmer" },
			lips = { color = "pink", finish = "gloss" },
		},
	},
	{
		id = "stageglam",
		name = "Stage Glam",
		makeup = {
			eyes = { color = "hazel" },
			eyeshadow = { color = "gold", finish = "shimmer" },
			lips = { color = "red", finish = "matte" },
			blush = { color = "rose" },
		},
	},
	{
		id = "sugarplum",
		name = "Sugarplum",
		makeup = {
			eyes = { color = "blue" },
			eyeshadow = { color = "pink", finish = "shimmer" },
			lips = { color = "pink", finish = "gloss" },
			blush = { color = "pink" },
		},
	},
	{
		id = "midnight",
		name = "Midnight",
		makeup = {
			eyes = { color = "grey" },
			eyeshadow = { color = "smoky", finish = "matte" },
			lips = { color = "plum", finish = "matte" },
		},
	},
} :: { Look }

local featuresById: { [string]: Feature } = {}
for _, feature in MakeupCatalog.features do
	featuresById[feature.id] = feature
end
local finishesById: { [string]: Finish } = {}
for _, finish in MakeupCatalog.finishes do
	finishesById[finish.id] = finish
end
local looksById: { [string]: Look } = {}
for _, look in MakeupCatalog.looks do
	looksById[look.id] = look
end

function MakeupCatalog.getFeature(id: string): Feature?
	return featuresById[id]
end

function MakeupCatalog.getFinish(id: string): Finish?
	return finishesById[id]
end

function MakeupCatalog.getLook(id: string): Look?
	return looksById[id]
end

function MakeupCatalog.getColor(feature: Feature, colorId: string): Swatch?
	for _, color in feature.colors do
		if color.id == colorId then
			return color
		end
	end
	return nil
end

-- Checks an application from the network, filling in the feature's first finish when it has
-- finishes and none was given. Returns nil if anything is invalid.
function MakeupCatalog.validate(featureId: unknown, colorId: unknown, finishId: unknown): Applied?
	if type(featureId) ~= "string" or type(colorId) ~= "string" then
		return nil
	end
	local feature = featuresById[featureId]
	if not feature or not MakeupCatalog.getColor(feature, colorId) then
		return nil
	end
	if #feature.finishes == 0 then
		return if finishId == nil then { color = colorId } else nil
	end
	if finishId == nil then
		return { color = colorId, finish = feature.finishes[1] }
	end
	if type(finishId) ~= "string" or not table.find(feature.finishes, finishId) then
		return nil
	end
	return { color = colorId, finish = finishId }
end

return MakeupCatalog
