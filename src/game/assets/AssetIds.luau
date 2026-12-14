-- Uploaded through tools/openCloud.js; the full record is assets/manifest.json.
local function id(assetId: number): string
	return `rbxassetid://{assetId}`
end
local _ = id

return {
	models = {},

	-- Developer products (tools/openCloud.js products:create).
	products = {},

	icons = {} :: { [string]: string },
}
