-- Shows whichever wardrobe window is open: an item's customizer, the hair station or the makeup
-- station.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HairCustomizer = require(script.Parent.HairCustomizer)
local ItemCustomizer = require(script.Parent.ItemCustomizer)
local MakeupCustomizer = require(script.Parent.MakeupCustomizer)
local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeServiceClient = require(ReplicatedStorage.Source.Features.Wardrobe.WardrobeServiceClient)

local show = Vide.show

local wardrobe = WardrobeServiceClient

local function openItem(): OutfitCatalog.Item?
	local panel = wardrobe.panel()
	return if panel and panel.kind == "item" then panel.item else nil
end

local function isOpen(kind: string): () -> boolean
	return function()
		local panel = wardrobe.panel()
		return panel ~= nil and panel.kind == kind
	end
end

return function()
	return {
		show(openItem, ItemCustomizer),
		show(isOpen("hair"), HairCustomizer),
		show(isOpen("makeup"), MakeupCustomizer),
	}
end
