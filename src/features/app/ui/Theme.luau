-- Design tokens shared by every UI component. Matches the Figma UI kit ("Jamie" file): soft
-- candy-pink and ice-blue surfaces with a darker lip underneath, a gloss strip on top and plum text.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetIds = require(ReplicatedStorage.Source.Game.Assets.AssetIds)

local NUNITO = "rbxasset://fonts/families/Nunito.json"

-- One candy surface: a top-to-bottom gradient, the darker lip under it, its border, and the text
-- (and text outline) that reads on it.
export type CandyStyle = {
	top: Color3,
	bottom: Color3,
	lip: Color3,
	border: Color3,
	text: Color3,
	textStroke: Color3?,
}

local function candy(top: string, bottom: string, lip: string, border: string, text: string, textStroke: string?): CandyStyle
	return {
		top = Color3.fromHex(top),
		bottom = Color3.fromHex(bottom),
		lip = Color3.fromHex(lip),
		border = Color3.fromHex(border),
		text = Color3.fromHex(text),
		textStroke = if textStroke then Color3.fromHex(textStroke) else nil,
	}
end

local Theme = {
	colors = {
		-- panel and card fill
		cream = Color3.fromHex("FFFBFD"),
		-- primary text (plum) and secondary text
		ink = Color3.fromHex("8A2C5B"),
		inkSoft = Color3.fromHex("B07A98"),
		-- accent text on light surfaces
		pinkText = Color3.fromHex("D63C84"),
		white = Color3.fromHex("FFFFFF"),
		pink = Color3.fromHex("FF7EB6"),
		gold = Color3.fromHex("FFC83D"),
		ice = Color3.fromHex("BDE6FF"),
		sky = Color3.fromHex("7CC8FF"),
	},

	candy = {
		pink = candy("FFA6CF", "FF5FA2", "D9478A", "FFC6E0", "FFFFFF", "C2306F"),
		ice = candy("B4E1FF", "62B2F2", "3E8FD8", "D6EEFF", "FFFFFF", "2D74B8"),
		white = candy("FFFFFF", "FFEAF4", "F3B3D2", "FFFFFF", "8A2C5B"),
		gold = candy("FFF0B8", "FFC83D", "D99A1E", "FFF6D6", "FFFFFF", "B9800E"),
		-- disabled and locked
		mauve = candy("D9C3D4", "A98CA3", "7E6478", "E9DBE5", "FFFFFF", "6E5568"),
		-- thick outer frame of windows
		frame = candy("FFB8D9", "FF7EB6", "C2306F", "FFFFFF", "FFFFFF", "B02A68"),
		-- inner panel of windows
		cream = candy("FFFBFD", "FFF0F7", "F2C2D8", "FFFFFF", "8A2C5B"),
	},

	fonts = {
		display = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		body = Font.new(NUNITO, Enum.FontWeight.Heavy),
		bodyBold = Font.new(NUNITO, Enum.FontWeight.ExtraBold),
	},

	icons = AssetIds.icons,
	-- dashed edge images (see components/Stitch)
	stitch = AssetIds.stitch,

	stroke = 3,
	shadow = 6,
	radius = {
		card = UDim.new(0, 32),
		banner = UDim.new(0, 28),
		button = UDim.new(0, 30),
		pill = UDim.new(1, 0),
	},
}

-- A candy style for any base colour: lighter on top, the colour at the bottom, a darker lip.
-- Very light colours get plum text; others get white text with a darker outline.
function Theme.candyFrom(color: Color3): CandyStyle
	local white, black = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local _, _, value = color:ToHSV()
	local light = value > 0.95 and (color.R + color.G + color.B) / 3 > 0.9
	return {
		top = color:Lerp(white, 0.4),
		bottom = color,
		lip = color:Lerp(black, 0.22),
		border = color:Lerp(white, 0.6),
		text = if light then Theme.colors.ink else white,
		textStroke = if light then nil else color:Lerp(black, 0.4),
	}
end

return Theme
