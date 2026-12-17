-- Makeup window: a tab of preset looks, then a tab per feature (eyes, shadow, lips, blush) with
-- its colors and, where it has them, finishes. Every pick is applied immediately.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FaceCamera = require(ReplicatedStorage.Source.Features.Wardrobe.FaceCamera)
local MakeupCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.MakeupCatalog)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeServiceClient = require(ReplicatedStorage.Source.Features.Wardrobe.WardrobeServiceClient)
local WardrobeWidgets = require(script.Parent.WardrobeWidgets)

local cleanup = Vide.cleanup
local create = Vide.create
local source = Vide.source

local Chip = WardrobeWidgets.Chip
local PresetChip = WardrobeWidgets.PresetChip
local Row = WardrobeWidgets.Row
local Section = WardrobeWidgets.Section
local TextChip = WardrobeWidgets.TextChip

local LOOKS_TAB = "looks"
local TAB_GAP = 8

local wardrobe = WardrobeServiceClient

local function isLookApplied(look: MakeupCatalog.Look, makeup: MakeupCatalog.Makeup): boolean
	for _, feature in MakeupCatalog.features do
		local want, have = look.makeup[feature.id], makeup[feature.id]
		if (want == nil) ~= (have == nil) then
			return false
		end
		if want and have and (want.color ~= have.color or want.finish ~= have.finish) then
			return false
		end
	end
	return true
end

-- the dot on a look's chip: its lip color, or its eye color for a bare-lipped look
local function lookColor(look: MakeupCatalog.Look): Color3
	for _, featureId in { "lips", "eyes" } do
		local applied = look.makeup[featureId]
		local feature = MakeupCatalog.getFeature(featureId)
		local swatch = if applied and feature then MakeupCatalog.getColor(feature, applied.color) else nil
		if swatch then
			return swatch.color
		end
	end
	return Theme.colors.white
end

local function FeatureTab(feature: MakeupCatalog.Feature, visible: () -> boolean, order: number)
	local applied = function(): MakeupCatalog.Applied?
		return wardrobe.makeup()[feature.id]
	end

	local colorChips = {}
	for index, swatch in feature.colors do
		colorChips[index] = Chip({
			size = Vector2.new(WardrobeWidgets.SWATCH_SIZE, WardrobeWidgets.SWATCH_SIZE),
			color = swatch.color,
			LayoutOrder = index,
			selected = function()
				local a = applied()
				return a ~= nil and a.color == swatch.id
			end,
			onActivated = function()
				local a = applied()
				wardrobe:setMakeup(feature.id, swatch.id, a and a.finish)
			end,
		})
	end

	local finishChips = {}
	for index, finishId in feature.finishes do
		local finish = MakeupCatalog.getFinish(finishId)
		finishChips[index] = TextChip({
			text = if finish then finish.name else finishId,
			size = Vector2.new(129, 48),
			LayoutOrder = index,
			selected = function()
				local a = applied()
				return a ~= nil and a.finish == finishId
			end,
			onActivated = function()
				-- picking a finish first puts on the feature's first color
				local a = applied()
				wardrobe:setMakeup(feature.id, if a then a.color else feature.colors[1].id, finishId)
			end,
		})
	end

	return create("Frame")({
		Name = feature.name,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
		Visible = visible,

		create("UIListLayout")({
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 16),
		}),
		Section({ title = "Colors", LayoutOrder = 1, children = colorChips }),
		if #finishChips > 0 then Section({ title = "Finish", LayoutOrder = 2, children = finishChips }) else nil,
	})
end

return function()
	local tab = source(LOOKS_TAB)
	local tabIds = { LOOKS_TAB }
	local tabNames = { [LOOKS_TAB] = "Looks" }
	for _, feature in MakeupCatalog.features do
		table.insert(tabIds, feature.id)
		tabNames[feature.id] = feature.name
	end

	local tabWidth = (WardrobeWidgets.CONTENT_WIDTH - TAB_GAP * (#tabIds - 1)) / #tabIds
	local tabChips = {}
	for index, id in tabIds do
		tabChips[index] = TextChip({
			text = tabNames[id],
			size = Vector2.new(tabWidth, 44),
			textSize = 19,
			LayoutOrder = index,
			selected = function()
				return tab() == id
			end,
			onActivated = function()
				tab(id)
			end,
		})
	end

	local lookChips = {}
	for index, look in MakeupCatalog.looks do
		lookChips[index] = PresetChip({
			name = look.name,
			color = lookColor(look),
			LayoutOrder = index,
			selected = function()
				return isLookApplied(look, wardrobe.makeup())
			end,
			onActivated = function()
				wardrobe:applyLook(look.id)
			end,
		})
	end

	local featureTabs = {}
	for index, feature in MakeupCatalog.features do
		featureTabs[index] = FeatureTab(feature, function()
			return tab() == feature.id
		end, 2 + index)
	end

	local panel = WardrobeWidgets.SidePanel({
		Name = "Makeup",
		title = "Makeup",
		children = {
			Row({ LayoutOrder = 1, gap = TAB_GAP, children = tabChips }),

			Row({
				LayoutOrder = 2,
				Visible = function()
					return tab() == LOOKS_TAB
				end,
				children = lookChips,
			}),
			featureTabs,

			Row({
				LayoutOrder = 100,
				gap = 16,
				center = true,
				children = {
					PillButton({
						text = "Wipe Off",
						LayoutOrder = 1,
						Visible = function()
							return tab() ~= LOOKS_TAB and wardrobe.makeup()[tab()] ~= nil
						end,
						onActivated = function()
							wardrobe:setMakeup(tab(), nil, nil)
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

	-- frame the face beside the panel for as long as the window is open
	cleanup(FaceCamera.start(nil, function()
		return panel.AbsolutePosition.X
	end))

	return panel
end
