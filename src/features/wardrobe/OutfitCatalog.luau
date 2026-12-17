-- Everything a skater can put on. An item is a piece of clothing or a hairstyle for one slot (a
-- leotard, a ponytail); once worn it is customized with a color and a texture from its palette, or
-- a preset style that picks both. Items are plain colored blocks for now: `shape` names the blocks
-- in CharacterOutfitServer, and a texture is a Material. When the art lands, items gain models and
-- textures gain real texture assets, without changing how outfits are stored.
export type Slot = "Top" | "Bottom" | "Skates" | "Hair" | "Headwear"

export type Swatch = {
	id: string,
	name: string,
	color: Color3,
}

export type Texture = {
	id: string,
	name: string,
	material: Enum.Material,
}

-- The colors and textures an item can be customized with.
export type Palette = {
	colors: { Swatch },
	textures: { Texture },
}

export type Preset = {
	name: string,
	color: string,
	texture: string,
}

export type Item = {
	id: string,
	name: string,
	slot: Slot,
	shape: string,
	-- key into OutfitCatalog.palettes; clothing when omitted
	palette: string?,
	-- the first preset is what the item looks like when first put on
	presets: { Preset },
}

-- What is worn in one slot.
export type Worn = {
	item: string,
	color: string,
	texture: string,
}

-- slot -> what is worn there; a missing slot is bare
export type Outfit = { [string]: Worn }

local function swatch(id: string, name: string, hex: string): Swatch
	return { id = id, name = name, color = Color3.fromHex(hex) }
end

local function preset(name: string, color: string, texture: string): Preset
	return { name = name, color = color, texture = texture }
end

local OutfitCatalog = {}

-- display order of the slots
OutfitCatalog.slots = { "Top", "Bottom", "Skates", "Hair", "Headwear" } :: { Slot }

OutfitCatalog.palettes = {
	clothing = {
		colors = {
			swatch("snow", "Snow", "F7F9FC"),
			swatch("midnight", "Midnight", "22262E"),
			swatch("ruby", "Ruby", "E5484D"),
			swatch("blush", "Blush", "FF8FC7"),
			swatch("lilac", "Lilac", "B58CFF"),
			swatch("sapphire", "Sapphire", "3E7BFA"),
			swatch("ice", "Ice", "BDE6FF"),
			swatch("mint", "Mint", "6EE7B7"),
			swatch("gold", "Gold", "FFC83D"),
			swatch("silver", "Silver", "C9D2DC"),
		},
		textures = {
			{ id = "satin", name = "Satin", material = Enum.Material.SmoothPlastic },
			{ id = "velvet", name = "Velvet", material = Enum.Material.Fabric },
			{ id = "sequins", name = "Sequins", material = Enum.Material.Foil },
			{ id = "crystal", name = "Crystal", material = Enum.Material.Glass },
			{ id = "glow", name = "Glow", material = Enum.Material.Neon },
		},
	},
	hair = {
		colors = {
			swatch("black", "Black", "1B1B1F"),
			swatch("brown", "Brown", "5A3A22"),
			swatch("chestnut", "Chestnut", "8B4A2B"),
			swatch("auburn", "Auburn", "A0401E"),
			swatch("blonde", "Blonde", "E8C46A"),
			swatch("platinum", "Platinum", "EEE7D5"),
			swatch("pink", "Pink", "FF9EC4"),
			swatch("lavender", "Lavender", "B9A2FF"),
			swatch("teal", "Teal", "3CC6C0"),
			swatch("blue", "Blue", "3E7BFA"),
		},
		textures = {
			{ id = "silky", name = "Silky", material = Enum.Material.SmoothPlastic },
			{ id = "soft", name = "Soft", material = Enum.Material.Fabric },
			{ id = "shimmer", name = "Shimmer", material = Enum.Material.Foil },
			{ id = "glow", name = "Glow", material = Enum.Material.Neon },
		},
	},
} :: { [string]: Palette }

OutfitCatalog.items = {
	{
		id = "leotard",
		name = "Leotard",
		slot = "Top",
		shape = "fitted",
		presets = {
			preset("Swan", "snow", "satin"),
			preset("Black Swan", "midnight", "sequins"),
			preset("Firebird", "ruby", "sequins"),
		},
	},
	{
		id = "jacket",
		name = "Puffer Jacket",
		slot = "Top",
		shape = "puffy",
		presets = {
			preset("Practice", "sapphire", "velvet"),
			preset("Frost", "ice", "satin"),
			preset("Champion", "gold", "sequins"),
		},
	},
	{
		id = "skirt",
		name = "Skating Skirt",
		slot = "Bottom",
		shape = "skirt",
		presets = {
			preset("Sugarplum", "blush", "satin"),
			preset("Aurora", "lilac", "crystal"),
			preset("Midnight", "midnight", "velvet"),
		},
	},
	{
		id = "longskirt",
		name = "Long Skirt",
		slot = "Bottom",
		shape = "longSkirt",
		presets = {
			preset("Ballroom", "ruby", "velvet"),
			preset("Glacier", "ice", "crystal"),
			preset("Moonlight", "silver", "sequins"),
		},
	},
	{
		id = "figureskates",
		name = "Figure Skates",
		slot = "Skates",
		shape = "skate",
		presets = {
			preset("Classic", "snow", "satin"),
			preset("Shadow", "midnight", "satin"),
			preset("Golden", "gold", "sequins"),
		},
	},
	{
		id = "boots",
		name = "Tall Boots",
		slot = "Skates",
		shape = "tallBoot",
		presets = {
			preset("Cozy", "silver", "velvet"),
			preset("Neon Night", "mint", "glow"),
			preset("Berry", "blush", "velvet"),
		},
	},
	{
		id = "bun",
		name = "Ballet Bun",
		slot = "Hair",
		shape = "bun",
		palette = "hair",
		presets = {
			preset("Ballerina", "black", "silky"),
			preset("Golden", "blonde", "silky"),
			preset("Rose Gold", "pink", "shimmer"),
		},
	},
	{
		id = "ponytail",
		name = "High Ponytail",
		slot = "Hair",
		shape = "ponytail",
		palette = "hair",
		presets = {
			preset("Sporty", "brown", "silky"),
			preset("Copper", "auburn", "soft"),
			preset("Platinum", "platinum", "shimmer"),
		},
	},
	{
		id = "waves",
		name = "Long Waves",
		slot = "Hair",
		shape = "longWaves",
		palette = "hair",
		presets = {
			preset("Honey", "blonde", "soft"),
			preset("Raven", "black", "shimmer"),
			preset("Mermaid", "teal", "shimmer"),
		},
	},
	{
		id = "pixie",
		name = "Pixie Cut",
		slot = "Hair",
		shape = "pixie",
		palette = "hair",
		presets = {
			preset("Chestnut", "chestnut", "silky"),
			preset("Pastel", "lavender", "soft"),
			preset("Electric", "blue", "glow"),
		},
	},
	{
		id = "tiara",
		name = "Tiara",
		slot = "Headwear",
		shape = "tiara",
		presets = {
			preset("Princess", "silver", "crystal"),
			preset("Queen", "gold", "sequins"),
			preset("Snowflake", "ice", "crystal"),
		},
	},
	{
		id = "beanie",
		name = "Beanie",
		slot = "Headwear",
		shape = "beanie",
		presets = {
			preset("Cozy", "sapphire", "velvet"),
			preset("Candy", "blush", "velvet"),
			preset("Glow Up", "mint", "glow"),
		},
	},
} :: { Item }

local itemsById: { [string]: Item } = {}
for _, item in OutfitCatalog.items do
	itemsById[item.id] = item
end
function OutfitCatalog.getItem(id: string): Item?
	return itemsById[id]
end

-- Every item for `slot`, in catalog order.
function OutfitCatalog.itemsForSlot(slot: Slot): { Item }
	local items = {}
	for _, item in OutfitCatalog.items do
		if item.slot == slot then
			table.insert(items, item)
		end
	end
	return items
end

function OutfitCatalog.getPalette(item: Item): Palette
	return OutfitCatalog.palettes[item.palette or "clothing"]
end

-- Color `id` from `item`'s palette.
function OutfitCatalog.getColor(item: Item, id: string): Swatch?
	for _, color in OutfitCatalog.getPalette(item).colors do
		if color.id == id then
			return color
		end
	end
	return nil
end

-- Texture `id` from `item`'s palette.
function OutfitCatalog.getTexture(item: Item, id: string): Texture?
	for _, texture in OutfitCatalog.getPalette(item).textures do
		if texture.id == id then
			return texture
		end
	end
	return nil
end

-- What an item looks like when it is first put on.
function OutfitCatalog.defaultWorn(item: Item): Worn
	local first = item.presets[1]
	return { item = item.id, color = first.color, texture = first.texture }
end

return OutfitCatalog
