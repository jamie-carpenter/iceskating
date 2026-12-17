-- Customize window for the item the skater just clicked: preset styles, then free color and
-- texture picks. Every pick is worn immediately, so the skater (and everyone else) sees it live.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeServiceClient = require(ReplicatedStorage.Source.Features.Wardrobe.WardrobeServiceClient)
local WardrobeWidgets = require(script.Parent.WardrobeWidgets)

local indexes = Vide.indexes

local Chip = WardrobeWidgets.Chip
local PresetChip = WardrobeWidgets.PresetChip
local Row = WardrobeWidgets.Row
local Section = WardrobeWidgets.Section
local TextChip = WardrobeWidgets.TextChip

local wardrobe = WardrobeServiceClient

return function(item: () -> OutfitCatalog.Item)
	-- what is worn for this item, or nil if the skater took it off
	local worn = function(): OutfitCatalog.Worn?
		local current = wardrobe.outfit()[item().slot]
		return if current and current.item == item().id then current else nil
	end
	-- keep the unchanged half of the look when only the color or only the texture is picked
	local current = function(): OutfitCatalog.Worn
		return worn() or OutfitCatalog.defaultWorn(item())
	end

	-- the palette follows the item, which can change while the window stays open
	local palette = function()
		return OutfitCatalog.getPalette(item())
	end

	local colorChips = indexes(function()
		return palette().colors
	end, function(swatch, index)
		return Chip({
			size = Vector2.new(WardrobeWidgets.SWATCH_SIZE, WardrobeWidgets.SWATCH_SIZE),
			color = function()
				return swatch().color
			end,
			LayoutOrder = index,
			selected = function()
				local w = worn()
				return w ~= nil and w.color == swatch().id
			end,
			onActivated = function()
				wardrobe:style(item().id, swatch().id, current().texture)
			end,
		})
	end)

	local textureChips = indexes(function()
		return palette().textures
	end, function(texture, index)
		return TextChip({
			text = function()
				return texture().name
			end,
			size = Vector2.new(129, 48),
			LayoutOrder = index,
			selected = function()
				local w = worn()
				return w ~= nil and w.texture == texture().id
			end,
			onActivated = function()
				wardrobe:style(item().id, current().color, texture().id)
			end,
		})
	end)

	local presetChips = indexes(function()
		return item().presets
	end, function(preset, index)
		return PresetChip({
			name = function()
				return preset().name
			end,
			color = function()
				local color = OutfitCatalog.getColor(item(), preset().color)
				return if color then color.color else Theme.colors.white
			end,
			LayoutOrder = index,
			selected = function()
				local w = worn()
				return w ~= nil and w.color == preset().color and w.texture == preset().texture
			end,
			onActivated = function()
				wardrobe:style(item().id, preset().color, preset().texture)
			end,
		})
	end)

	return WardrobeWidgets.SidePanel({
		Name = "Wardrobe",
		title = function()
			return item().name
		end,
		children = {
			Section({ title = "Styles", LayoutOrder = 1, children = { presetChips } }),
			Section({ title = "Colors", LayoutOrder = 2, children = { colorChips } }),
			Section({ title = "Textures", LayoutOrder = 3, children = { textureChips } }),

			Row({
				LayoutOrder = 4,
				gap = 16,
				center = true,
				children = {
					PillButton({
						text = "Take Off",
						LayoutOrder = 1,
						Visible = function()
							return worn() ~= nil
						end,
						onActivated = function()
							wardrobe:unequip(item().slot)
						end,
					}),
					PillButton({
						text = "Done",
						style = Theme.candy.ice,
						LayoutOrder = 2,
						onActivated = function()
							wardrobe:close()
						end,
					}),
				},
			}),
		},
	})
end
