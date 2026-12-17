-- Client half of the shared dressing room: opens the item, hair or makeup window when the server
-- says a display or station was clicked, closes it when the skater walks away, and mirrors this player's
-- outfit and makeup for the UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local MakeupCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.MakeupCatalog)
local Networker = require(ReplicatedStorage.Packages.Networker)
local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)

local CONFIG = GameConfig.wardrobe

local player = Players.LocalPlayer

-- The open window. `anchor` is the clicked part (nil if it streamed out before the window opened).
export type Panel = {
	kind: "item",
	item: OutfitCatalog.Item,
	anchor: BasePart?,
} | {
	kind: "makeup" | "hair",
	anchor: BasePart?,
}

local WardrobeServiceClient = {}

-- UI state
WardrobeServiceClient.outfit = Vide.source({} :: OutfitCatalog.Outfit)
WardrobeServiceClient.makeup = Vide.source({} :: MakeupCatalog.Makeup)
WardrobeServiceClient.sessionOpen = Vide.source(true)
WardrobeServiceClient.panel = Vide.source(nil :: Panel?)

function WardrobeServiceClient.init(self: WardrobeServiceClient): ()
	self.networker = Networker.client.new("WardrobeService", self)

	local state = self.networker:fetch("getState")
	if state then
		self.outfit(state.outfit)
		self.makeup(state.makeup)
		self.sessionOpen(state.sessionOpen)
	end

	-- walking away from the clicked display or station closes its window
	RunService.Heartbeat:Connect(function()
		local panel = self.panel()
		if not panel or not panel.anchor then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (panel.anchor.Position - root.Position).Magnitude > CONFIG.styleRange then
			self.panel(nil)
		end
	end)
end

function WardrobeServiceClient.style(self: WardrobeServiceClient, itemId: string, colorId: string, textureId: string): ()
	self.networker:fire("style", itemId, colorId, textureId)
end

function WardrobeServiceClient.unequip(self: WardrobeServiceClient, slot: string): ()
	self.networker:fire("unequip", slot)
end

-- A nil color wipes the feature off.
function WardrobeServiceClient.setMakeup(self: WardrobeServiceClient, featureId: string, colorId: string?, finishId: string?): ()
	self.networker:fire("setMakeup", featureId, colorId, finishId)
end

function WardrobeServiceClient.applyLook(self: WardrobeServiceClient, lookId: string): ()
	self.networker:fire("applyLook", lookId)
end

function WardrobeServiceClient.close(self: WardrobeServiceClient): ()
	self.panel(nil)
end

-- Server: an item display was clicked and its item is now worn.
function WardrobeServiceClient.onItemOpened(self: WardrobeServiceClient, itemId: string, display: BasePart?): ()
	local item = OutfitCatalog.getItem(itemId)
	if item then
		self.panel({ kind = "item", item = item, anchor = display })
	end
end

-- Server: a makeup station was clicked.
function WardrobeServiceClient.onMakeupOpened(self: WardrobeServiceClient, station: BasePart?): ()
	self.panel({ kind = "makeup", anchor = station })
end

-- Server: a hair station was clicked.
function WardrobeServiceClient.onHairOpened(self: WardrobeServiceClient, station: BasePart?): ()
	self.panel({ kind = "hair", anchor = station })
end

-- Server: this player's outfit changed.
function WardrobeServiceClient.onOutfitChanged(self: WardrobeServiceClient, outfit: OutfitCatalog.Outfit): ()
	self.outfit(outfit)
end

-- Server: this player's makeup changed.
function WardrobeServiceClient.onMakeupChanged(self: WardrobeServiceClient, makeup: MakeupCatalog.Makeup): ()
	self.makeup(makeup)
end

-- Server: dressing opened or locked for a performance.
function WardrobeServiceClient.onSessionChanged(self: WardrobeServiceClient, open: boolean): ()
	self.sessionOpen(open)
	if not open then
		self.panel(nil)
	end
end

type WardrobeServiceClient = typeof(WardrobeServiceClient) & {
	networker: Networker.Client,
}

return WardrobeServiceClient :: WardrobeServiceClient
