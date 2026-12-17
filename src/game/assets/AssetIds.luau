-- Uploaded through tools/openCloud.js; the full record is assets/manifest.json.
local function id(assetId: number): string
	return `rbxassetid://{assetId}`
end

return {
	models = {},

	-- Developer products (tools/openCloud.js products:create).
	products = {},

	-- UI icons from the Figma UI kit (assets/ui/icon-*.png)
	icons = {
		coin = id(77908153549835),
		gem = id(121736554331478),
		shop = id(91566232807603),
		wardrobe = id(116019748778714),
		trophy = id(119311828048768),
		gift = id(105821338433253),
		settings = id(87014084216913),
		skate = id(114838558975841),
		snowflake = id(85341533254128),
		lock = id(104028098048239),
		star = id(137314238273347),
		crown = id(96725198308733),
	} :: { [string]: string },

	-- shop item art (assets/ui/art-*.png)
	art = {
		tiara = id(78286479079092),
		dress = id(129285637600885),
		skates = id(111421564120457),
	},

	-- dashed stitched-edge pieces (assets/ui/stitch-*.png), drawn by components/Stitch
	stitch = {
		dashH = id(86384959277088),
		dashV = id(91153896827025),
		corner = id(105381991591532),
	},
}
