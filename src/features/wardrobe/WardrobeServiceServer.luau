-- Shared dressing room. Item displays (tagged parts with an "ItemId" attribute) and hair and
-- makeup stations (tagged parts) stand around a communal area; any number of skaters can use them
-- at once. Clicking an item display puts that item on and opens its customize window on the
-- client; clicking a hair or makeup station opens that station's window. Picks from any window
-- come back here to be checked and shown on the character, where everyone sees them.
--
-- Appearances are per performance: the round flow calls openSession() before dressing and
-- closeSession() when time is up, which locks everyone in and hands back how they look.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterMakeupServer = require(ServerScriptService.Features.Wardrobe.CharacterMakeupServer)
local CharacterOutfitServer = require(ServerScriptService.Features.Wardrobe.CharacterOutfitServer)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local MakeupCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.MakeupCatalog)
local Networker = require(ReplicatedStorage.Packages.Networker)
local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)

local CONFIG = GameConfig.wardrobe

type Outfit = OutfitCatalog.Outfit
type Worn = OutfitCatalog.Worn
type Makeup = MakeupCatalog.Makeup

-- Everything a skater has picked for the performance.
export type Appearance = {
	outfit: Outfit,
	makeup: Makeup,
}

local WardrobeServiceServer = {}

local function cloneSlots<T>(slots: { [string]: T }): { [string]: T }
	local copy = {}
	for key, value in slots do
		copy[key] = table.clone(value :: any)
	end
	return copy
end

local function newAppearance(): Appearance
	return { outfit = {}, makeup = {} }
end

local function isNear(player: Player, tag: string, matches: (Instance) -> boolean): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and matches(part) then
			if (part.Position - root.Position).Magnitude <= CONFIG.styleRange then
				return true
			end
		end
	end
	return false
end

local function anyStation()
	return true
end

-- Hairstyles are customized at a hair station; everything else at one of the item's displays.
local function isNearItem(player: Player, item: OutfitCatalog.Item): boolean
	if item.slot == "Hair" then
		return isNear(player, CONFIG.hairTag, anyStation)
	end
	return isNear(player, CONFIG.itemTag, function(display)
		return display:GetAttribute("ItemId") == item.id
	end)
end

local function isNearMakeup(player: Player): boolean
	return isNear(player, CONFIG.makeupTag, anyStation)
end

local function addClickDetector(part: BasePart, onClick: (Player) -> ())
	if part:FindFirstChildWhichIsA("ClickDetector") then
		return
	end
	local detector = Instance.new("ClickDetector")
	detector.MaxActivationDistance = CONFIG.clickRange
	detector.MouseClick:Connect(onClick)
	detector.Parent = part
end

function WardrobeServiceServer.init(self: WardrobeServiceServer): ()
	self.appearances = {}
	self.sessionOpen = true
	self.networker = Networker.server.new("WardrobeService", self, {
		self.getState,
		self.style,
		self.unequip,
		self.setMakeup,
		self.applyLook,
	})

	local function setupItemDisplay(display: Instance)
		local itemId = display:GetAttribute("ItemId")
		if not display:IsA("BasePart") or type(itemId) ~= "string" or not OutfitCatalog.getItem(itemId) then
			warn(`Wardrobe item display {display:GetFullName()} needs to be a part with a valid ItemId attribute`)
			return
		end
		addClickDetector(display, function(player)
			self:_pickItem(player, itemId, display)
		end)
	end
	for _, display in CollectionService:GetTagged(CONFIG.itemTag) do
		setupItemDisplay(display)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.itemTag):Connect(setupItemDisplay)

	-- clicking a station opens its window on the client
	local function watchStations(tag: string, openMethod: string)
		local function setup(station: Instance)
			if not station:IsA("BasePart") then
				warn(`Wardrobe station {station:GetFullName()} needs to be a part`)
				return
			end
			addClickDetector(station, function(player)
				if self.sessionOpen then
					self.networker:fire(player, openMethod, station)
				end
			end)
		end
		for _, station in CollectionService:GetTagged(tag) do
			setup(station)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(setup)
	end
	watchStations(CONFIG.makeupTag, "onMakeupOpened")
	watchStations(CONFIG.hairTag, "onHairOpened")

	local function onPlayerAdded(player: Player)
		self.appearances[player] = newAppearance()
		player.CharacterAdded:Connect(function(character)
			CharacterOutfitServer.track(character)
			-- body parts can arrive a frame after the model on slow loads
			character:WaitForChild("HumanoidRootPart", 5)
			local appearance = self.appearances[player] or newAppearance()
			CharacterOutfitServer.apply(character, appearance.outfit)
			CharacterMakeupServer.apply(character, appearance.makeup)
		end)
	end
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		self.appearances[player] = nil
	end)
end

-- An item display was clicked (ClickDetector already enforced the range): wear the item if it
-- isn't already worn, then open its customize window.
function WardrobeServiceServer._pickItem(self: WardrobeServiceServer, player: Player, itemId: string, display: BasePart): ()
	local appearance = self.appearances[player]
	local item = OutfitCatalog.getItem(itemId)
	if not self.sessionOpen or not appearance or not item then
		return
	end
	local worn = appearance.outfit[item.slot]
	if not worn or worn.item ~= itemId then
		self:_setSlot(player, item.slot, OutfitCatalog.defaultWorn(item))
	end
	self.networker:fire(player, "onItemOpened", itemId, display)
end

-- Client: fetched once on startup, then kept current by the on*Changed events.
function WardrobeServiceServer.getState(self: WardrobeServiceServer, player: Player)
	local appearance = self.appearances[player] or newAppearance()
	return {
		outfit = appearance.outfit,
		makeup = appearance.makeup,
		sessionOpen = self.sessionOpen,
	}
end

-- Client: wear `itemId` in the given color and texture (a preset style sends its pair). Arguments
-- come straight off the network, so check everything.
function WardrobeServiceServer.style(
	self: WardrobeServiceServer,
	player: Player,
	itemId: unknown,
	colorId: unknown,
	textureId: unknown
): ()
	if type(itemId) ~= "string" or type(colorId) ~= "string" or type(textureId) ~= "string" then
		return
	end
	local item = OutfitCatalog.getItem(itemId)
	if
		not self.sessionOpen
		or not item
		or not OutfitCatalog.getColor(item, colorId)
		or not OutfitCatalog.getTexture(item, textureId)
	then
		return
	end
	if not isNearItem(player, item) then
		return
	end
	self:_setSlot(player, item.slot, { item = itemId, color = colorId, texture = textureId })
end

-- Client: take off whatever is in `slot`.
function WardrobeServiceServer.unequip(self: WardrobeServiceServer, player: Player, slot: unknown): ()
	local appearance = self.appearances[player]
	local worn = if appearance and type(slot) == "string" then appearance.outfit[slot] else nil
	local item = if worn then OutfitCatalog.getItem(worn.item) else nil
	if not self.sessionOpen or not item or not isNearItem(player, item) then
		return
	end
	self:_setSlot(player, slot :: string, nil)
end

-- Client: apply a color (and finish, if the feature has them) to one makeup feature; a nil color
-- wipes the feature off.
function WardrobeServiceServer.setMakeup(
	self: WardrobeServiceServer,
	player: Player,
	featureId: unknown,
	colorId: unknown,
	finishId: unknown
): ()
	if not self.sessionOpen or type(featureId) ~= "string" or not MakeupCatalog.getFeature(featureId) then
		return
	end
	if not isNearMakeup(player) then
		return
	end
	if colorId == nil then
		self:_setMakeup(player, { [featureId] = false })
		return
	end
	local applied = MakeupCatalog.validate(featureId, colorId, finishId)
	if applied then
		self:_setMakeup(player, { [featureId] = applied })
	end
end

-- Client: replace all makeup with a preset look.
function WardrobeServiceServer.applyLook(self: WardrobeServiceServer, player: Player, lookId: unknown): ()
	local look = if type(lookId) == "string" then MakeupCatalog.getLook(lookId) else nil
	if not self.sessionOpen or not look or not isNearMakeup(player) then
		return
	end
	local changes = {}
	for _, feature in MakeupCatalog.features do
		changes[feature.id] = look.makeup[feature.id] or false
	end
	self:_setMakeup(player, changes)
end

function WardrobeServiceServer._setSlot(self: WardrobeServiceServer, player: Player, slot: string, worn: Worn?): ()
	local appearance = self.appearances[player]
	if not appearance then
		return
	end
	local current = appearance.outfit[slot]
	if
		current
		and worn
		and current.item == worn.item
		and current.color == worn.color
		and current.texture == worn.texture
	then
		return
	end
	appearance.outfit[slot] = worn
	if player.Character then
		CharacterOutfitServer.setSlot(player.Character, slot, worn)
	end
	self.networker:fire(player, "onOutfitChanged", cloneSlots(appearance.outfit))
end

-- `changes` maps feature id -> what to apply, or false to wipe it.
function WardrobeServiceServer._setMakeup(
	self: WardrobeServiceServer,
	player: Player,
	changes: { [string]: MakeupCatalog.Applied | false }
): ()
	local appearance = self.appearances[player]
	if not appearance then
		return
	end
	for featureId, change in changes do
		local applied = if change then table.clone(change) else nil
		appearance.makeup[featureId] = applied
		if player.Character then
			CharacterMakeupServer.setFeature(player.Character, featureId, applied)
		end
	end
	self.networker:fire(player, "onMakeupChanged", cloneSlots(appearance.makeup))
end

-- Starts a fresh dressing session for the next performance: everyone's appearance is cleared and
-- the stations open.
function WardrobeServiceServer.openSession(self: WardrobeServiceServer): ()
	for player, _ in self.appearances do
		self.appearances[player] = newAppearance()
		if player.Character then
			CharacterOutfitServer.apply(player.Character, {})
			CharacterMakeupServer.apply(player.Character, {})
		end
		self.networker:fire(player, "onOutfitChanged", {})
		self.networker:fire(player, "onMakeupChanged", {})
	end
	self:_setSessionOpen(true)
end

-- Locks the stations and returns how each skater looks for the performance.
function WardrobeServiceServer.closeSession(self: WardrobeServiceServer): { [Player]: Appearance }
	self:_setSessionOpen(false)
	local snapshot = {}
	for player, _ in self.appearances do
		snapshot[player] = self:getAppearance(player)
	end
	return snapshot
end

function WardrobeServiceServer.getAppearance(self: WardrobeServiceServer, player: Player): Appearance
	local appearance = self.appearances[player] or newAppearance()
	return { outfit = cloneSlots(appearance.outfit), makeup = cloneSlots(appearance.makeup) }
end

function WardrobeServiceServer._setSessionOpen(self: WardrobeServiceServer, open: boolean): ()
	self.sessionOpen = open
	for _, tag in { CONFIG.itemTag, CONFIG.makeupTag, CONFIG.hairTag } do
		for _, part in CollectionService:GetTagged(tag) do
			local detector = part:FindFirstChildWhichIsA("ClickDetector")
			if detector then
				-- 0 disables clicking without losing the detector
				detector.MaxActivationDistance = if open then CONFIG.clickRange else 0
			end
		end
	end
	self.networker:fireAll("onSessionChanged", open)
end

type WardrobeServiceServer = typeof(WardrobeServiceServer) & {
	networker: Networker.Server,
	appearances: { [Player]: Appearance },
	sessionOpen: boolean,
}

return WardrobeServiceServer :: WardrobeServiceServer
