-- Dresses a character in an outfit. Placeholder look: each item shape is one or more colored blocks
-- welded over body parts, sized from those parts so they fit any avatar scale. This is the only
-- file that knows how items look on a body, so swapping blocks for real art happens here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)

type Piece = {
	-- first body part found wins (R15 name, then R6 fallback)
	parts: { string },
	size: (partSize: Vector3) -> Vector3,
	offset: (partSize: Vector3) -> CFrame,
}

local FOLDER_NAME = "Outfit"
local HIDE_HAIR_ATTRIBUTE = "WardrobeHidesHair"
local ORIGINAL_TRANSPARENCY_ATTRIBUTE = "WardrobeOriginalTransparency"

local function onTorso(size: (Vector3) -> Vector3, offset: (Vector3) -> CFrame): { Piece }
	return { { parts = { "UpperTorso", "Torso" }, size = size, offset = offset } }
end

local function onHips(size: (Vector3) -> Vector3, offset: (Vector3) -> CFrame): { Piece }
	return { { parts = { "LowerTorso", "Torso" }, size = size, offset = offset } }
end

local function onHead(size: (Vector3) -> Vector3, offset: (Vector3) -> CFrame): { Piece }
	return { { parts = { "Head" }, size = size, offset = offset } }
end

local function headPiece(scale: Vector3, at: Vector3): Piece
	return {
		parts = { "Head" },
		size = function(s)
			return s * scale
		end,
		offset = function(s)
			return CFrame.new(s * at)
		end,
	}
end

-- a hairstyle: a cap over the scalp plus the style's own pieces
local HAIR_CAP = headPiece(Vector3.new(1.08, 0.4, 1.1), Vector3.new(0, 0.36, 0.03))
local function hair(...: Piece): { Piece }
	return { HAIR_CAP, ... }
end

-- one piece per foot, measured from the foot (R15) or leg (R6)
local function onFeet(size: (Vector3) -> Vector3, offset: (Vector3) -> CFrame): { Piece }
	return {
		{ parts = { "LeftFoot", "Left Leg" }, size = size, offset = offset },
		{ parts = { "RightFoot", "Right Leg" }, size = size, offset = offset },
	}
end

local SHAPES: { [string]: { Piece } } = {
	fitted = onTorso(function(s)
		return s * Vector3.new(1.08, 1.02, 1.2)
	end, function()
		return CFrame.identity
	end),
	puffy = onTorso(function(s)
		return s * Vector3.new(1.35, 1.15, 1.7)
	end, function()
		return CFrame.identity
	end),
	skirt = onHips(function(s)
		return Vector3.new(s.X * 1.4, 0.9, s.Z * 1.7)
	end, function(s)
		return CFrame.new(0, -s.Y / 2, 0)
	end),
	longSkirt = onHips(function(s)
		return Vector3.new(s.X * 1.5, 3, s.Z * 1.8)
	end, function(s)
		return CFrame.new(0, -s.Y / 2 - 1, 0)
	end),
	skate = onFeet(function(s)
		return Vector3.new(s.X * 1.15, 0.7, s.Z * 1.3)
	end, function(s)
		return CFrame.new(0, -s.Y / 2 + 0.25, 0)
	end),
	tallBoot = onFeet(function(s)
		return Vector3.new(s.X * 1.2, 1.8, s.Z * 1.3)
	end, function(s)
		return CFrame.new(0, -s.Y / 2 + 0.8, 0)
	end),
	bun = hair(headPiece(Vector3.new(0.42, 0.36, 0.42), Vector3.new(0, 0.62, 0.22))),
	ponytail = hair(headPiece(Vector3.new(0.3, 0.9, 0.28), Vector3.new(0, 0, 0.62))),
	longWaves = hair(headPiece(Vector3.new(1.12, 1.35, 0.3), Vector3.new(0, -0.15, 0.5))),
	pixie = { headPiece(Vector3.new(1.14, 0.5, 1.16), Vector3.new(0, 0.3, 0.04)) },
	tiara = onHead(function(s)
		return Vector3.new(s.X * 0.8, 0.3, s.Z * 0.25)
	end, function(s)
		return CFrame.new(0, s.Y * 0.55, -s.Z * 0.15)
	end),
	beanie = onHead(function(s)
		return s * Vector3.new(1.12, 0.55, 1.12)
	end, function(s)
		return CFrame.new(0, s.Y * 0.42, 0)
	end),
}

local function findPart(character: Model, names: { string }): BasePart?
	for _, name in names do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function getFolder(character: Model): Folder
	local folder = character:FindFirstChild(FOLDER_NAME)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = FOLDER_NAME
	newFolder.Parent = character
	return newFolder
end

local function clearSlot(folder: Folder, slot: string)
	for _, child in folder:GetChildren() do
		if child:GetAttribute("Slot") == slot then
			child:Destroy()
		end
	end
end

-- A worn hairstyle hides the avatar's own hair accessories; the original transparency is kept on
-- the handle so it can be put back.
local function setAvatarHairHidden(character: Model, hidden: boolean)
	character:SetAttribute(HIDE_HAIR_ATTRIBUTE, hidden)
	for _, accessory in character:GetChildren() do
		if not accessory:IsA("Accessory") or accessory.AccessoryType ~= Enum.AccessoryType.Hair then
			continue
		end
		local handle = accessory:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") then
			continue
		end
		local original = handle:GetAttribute(ORIGINAL_TRANSPARENCY_ATTRIBUTE)
		if hidden and original == nil then
			handle:SetAttribute(ORIGINAL_TRANSPARENCY_ATTRIBUTE, handle.Transparency)
			handle.Transparency = 1
		elseif not hidden and type(original) == "number" then
			handle.Transparency = original
			handle:SetAttribute(ORIGINAL_TRANSPARENCY_ATTRIBUTE, nil)
		end
	end
end

local function buildPiece(
	bodyPart: BasePart,
	piece: Piece,
	slot: string,
	item: OutfitCatalog.Item,
	worn: OutfitCatalog.Worn
): BasePart
	local color = OutfitCatalog.getColor(item, worn.color)
	local texture = OutfitCatalog.getTexture(item, worn.texture)

	local block = Instance.new("Part")
	block.Name = slot
	block.Size = piece.size(bodyPart.Size)
	block.CFrame = bodyPart.CFrame * piece.offset(bodyPart.Size)
	block.Color = if color then color.color else Color3.new(1, 1, 1)
	block.Material = if texture then texture.material else Enum.Material.SmoothPlastic
	block.TopSurface = Enum.SurfaceType.Smooth
	block.BottomSurface = Enum.SurfaceType.Smooth
	block.Anchored = false
	block.Massless = true
	block.CanCollide = false
	block.CanTouch = false
	block.CanQuery = false
	block.CastShadow = false
	block:SetAttribute("Slot", slot)
	block:SetAttribute("ItemId", worn.item)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = bodyPart
	weld.Part1 = block
	weld.Parent = block

	return block
end

local CharacterOutfitServer = {}

-- Shows `worn` in `slot`, replacing whatever was there; nil leaves the slot bare.
function CharacterOutfitServer.setSlot(character: Model, slot: string, worn: OutfitCatalog.Worn?): ()
	local folder = getFolder(character)
	clearSlot(folder, slot)

	local item = if worn then OutfitCatalog.getItem(worn.item) else nil
	if slot == "Hair" then
		setAvatarHairHidden(character, item ~= nil)
	end
	if not worn or not item then
		return
	end

	for _, piece in SHAPES[item.shape] or {} do
		local bodyPart = findPart(character, piece.parts)
		if bodyPart then
			buildPiece(bodyPart, piece, slot, item, worn).Parent = folder
		end
	end
end

-- Rebuilds every slot from `outfit` (used when a character respawns).
function CharacterOutfitServer.apply(character: Model, outfit: OutfitCatalog.Outfit): ()
	for _, slot in OutfitCatalog.slots do
		CharacterOutfitServer.setSlot(character, slot, outfit[slot])
	end
end

-- Call once per character: avatar hair can finish loading after the outfit goes on, so keep
-- hiding it while a hairstyle is worn.
function CharacterOutfitServer.track(character: Model): ()
	character.ChildAdded:Connect(function(child)
		if child:IsA("Accessory") and character:GetAttribute(HIDE_HAIR_ATTRIBUTE) then
			setAvatarHairHidden(character, true)
		end
	end)
end

return CharacterOutfitServer
