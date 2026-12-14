-- Design tokens shared by every UI component.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetIds = require(ReplicatedStorage.Source.Game.Assets.AssetIds)

local NUNITO = "rbxasset://fonts/families/Nunito.json"

return {
	colors = {
		cream = Color3.fromHex("F4FAFF"),
		ink = Color3.fromHex("1C2B3A"),
		inkSoft = Color3.fromHex("5A7085"),
		white = Color3.fromHex("FFFFFF"),
		gold = Color3.fromHex("FFC83D"),
		ice = Color3.fromHex("BDE6FF"),
		sky = Color3.fromHex("7CC8FF"),
	},

	fonts = {
		display = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		body = Font.new(NUNITO, Enum.FontWeight.Heavy),
		bodyBold = Font.new(NUNITO, Enum.FontWeight.ExtraBold),
	},

	icons = AssetIds.icons,

	stroke = 4,
	shadow = 6,
	radius = {
		card = UDim.new(0, 32),
		banner = UDim.new(0, 28),
		button = UDim.new(0, 30),
		pill = UDim.new(1, 0),
	},
}
