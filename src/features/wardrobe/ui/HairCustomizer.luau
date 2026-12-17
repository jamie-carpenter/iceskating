-- Hair station window: a Style tab to pick a hairstyle and one of its preset looks, and a Color tab
-- for free color and texture picks, with the camera on a close-up of the head. Every pick is worn
-- immediately.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FaceCamera = require(ReplicatedStorage.Source.Features.Wardrobe.FaceCamera)
local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeServiceClient = require(ReplicatedStorage.Source.Features.Wardrobe.WardrobeServiceClient)
local WardrobeWidgets = require(script.Parent.WardrobeWidgets)

local cleanup = Vide.cleanup
local indexes = Vide.indexes
local source = Vide.source

local Chip = WardrobeWidgets.Chip
local PresetChip = WardrobeWidgets.PresetChip
local Row = WardrobeWidgets.Row
local Section = WardrobeWidgets.Section
local TextChip = WardrobeWidgets.TextChip

local SLOT = "Hair"
local TAB_GAP = 8
-- straight on like makeup, pulled back and aimed higher to take in the whole hairdo
local CAMERA: FaceCamera.Framing = { distance = 1.9, lift = 0.2 }

local wardrobe = WardrobeServiceClient
local styles = OutfitCatalog.itemsForSlot(SLOT)

return function()
	local tab = source("style")

	local worn = function(): OutfitCatalog.Worn?
		return wardrobe.outfit()[SLOT]
	end
	local wornItem = function(): OutfitCatalog.Item?
		local w = worn()
		return if w then OutfitCatalog.getItem(w.item) else nil
	end
	-- color picks with no hairstyle on put on the first style in that color
	local current = function(): OutfitCatalog.Worn
		return worn() or OutfitCatalog.defaultWorn(styles[1])
	end
	local palette = function()
		return OutfitCatalog.getPalette(wornItem() or styles[1])
	end

	local tabWidth = (WardrobeWidgets.CONTENT_WIDTH - TAB_GAP) / 2
	local tabChips = {}
	for index, def in { { id = "style", name = "Style" }, { id = "color", name = "Color" } } do
		tabChips[index] = TextChip({
			text = def.name,
			size = Vector2.new(tabWidth, 44),
			LayoutOrder = index,
			selected = function()
				return tab() == def.id
			end,
			onActivated = function()
				tab(def.id)
			end,
		})
	end

	local styleChips = {}
	for index, style in styles do
		styleChips[index] = TextChip({
			text = style.name,
			size = Vector2.new((WardrobeWidgets.CONTENT_WIDTH - WardrobeWidgets.ROW_GAP) / 2, 52),
			LayoutOrder = index,
			selected = function()
				local w = worn()
				return w ~= nil and w.item == style.id
			end,
			onActivated = function()
				-- switching styles keeps the current color and texture
				local w = worn()
				if w then
					wardrobe:style(style.id, w.color, w.texture)
				else
					local default = OutfitCatalog.defaultWorn(style)
					wardrobe:style(style.id, default.color, default.texture)
				end
			end,
		})
	end

	local presetChips = indexes(function()
		local item = wornItem()
		return if item then item.presets else {}
	end, function(preset, index)
		return PresetChip({
			name = function()
				return preset().name
			end,
			color = function()
				local item = wornItem()
				local color = if item then OutfitCatalog.getColor(item, preset().color) else nil
				return if color then color.color else Theme.colors.white
			end,
			LayoutOrder = index,
			selected = function()
				local w = worn()
				return w ~= nil and w.color == preset().color and w.texture == preset().texture
			end,
			onActivated = function()
				local item = wornItem()
				if item then
					wardrobe:style(item.id, preset().color, preset().texture)
				end
			end,
		})
	end)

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
				local c = current()
				wardrobe:style(c.item, swatch().id, c.texture)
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
				local c = current()
				wardrobe:style(c.item, c.color, texture().id)
			end,
		})
	end)

	local onTab = function(id: string)
		return function()
			return tab() == id
		end
	end

	local panel = WardrobeWidgets.SidePanel({
		Name = "Hair",
		title = "Hair",
		children = {
			Row({ LayoutOrder = 1, gap = TAB_GAP, children = tabChips }),

			Section({ title = "Hairstyle", LayoutOrder = 2, Visible = onTab("style"), children = styleChips }),
			Section({
				title = "Looks",
				LayoutOrder = 3,
				Visible = function()
					return tab() == "style" and worn() ~= nil
				end,
				children = { presetChips },
			}),
			Section({ title = "Colors", LayoutOrder = 4, Visible = onTab("color"), children = { colorChips } }),
			Section({ title = "Textures", LayoutOrder = 5, Visible = onTab("color"), children = { textureChips } }),

			Row({
				LayoutOrder = 100,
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
							wardrobe:unequip(SLOT)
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

	-- frame the head beside the panel for as long as the window is open
	cleanup(FaceCamera.start(CAMERA, function()
		return panel.AbsolutePosition.X
	end))

	return panel
end
