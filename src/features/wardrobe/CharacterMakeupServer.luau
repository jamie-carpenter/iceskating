-- Puts makeup on a character's face. Placeholder look: small colored blocks welded on the front of
-- the head (eyes, shadow above them, lips, blush on the cheeks), placed from the head's
-- FaceFrontAttachment and scaled by head size. This is the only file that knows how makeup looks
-- on a face, so swapping blocks for face textures happens here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MakeupCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.MakeupCatalog)

type Piece = {
	-- position on the face as fractions of head size (x right, y up), in front of FaceFront
	at: Vector2,
	-- size as fractions of head width (x) and height (y)
	size: Vector2,
}

local FOLDER_NAME = "Makeup"
local DEPTH = 0.06

-- left/right pairs share their y and size
local function pair(x: number, y: number, size: Vector2): { Piece }
	return { { at = Vector2.new(-x, y), size = size }, { at = Vector2.new(x, y), size = size } }
end

local PIECES: { [string]: { Piece } } = {
	eyes = pair(0.17, 0.08, Vector2.new(0.1, 0.12)),
	eyeshadow = pair(0.17, 0.18, Vector2.new(0.16, 0.06)),
	lips = { { at = Vector2.new(0, -0.12), size = Vector2.new(0.2, 0.06) } },
	blush = pair(0.27, -0.06, Vector2.new(0.12, 0.07)),
}

-- where the face sits on the head, in head space
local function faceFront(head: BasePart): CFrame
	local attachment = head:FindFirstChild("FaceFrontAttachment")
	if attachment and attachment:IsA("Attachment") then
		return attachment.CFrame
	end
	return CFrame.new(0, 0, -head.Size.Z / 2)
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

local function buildPiece(head: BasePart, piece: Piece, featureId: string, color: Color3, material: Enum.Material): BasePart
	local s = head.Size
	local block = Instance.new("Part")
	block.Name = featureId
	block.Size = Vector3.new(s.X * piece.size.X, s.Y * piece.size.Y, DEPTH)
	block.CFrame = head.CFrame * faceFront(head) * CFrame.new(s.X * piece.at.X, s.Y * piece.at.Y, -DEPTH / 2)
	block.Color = color
	block.Material = material
	block.Anchored = false
	block.Massless = true
	block.CanCollide = false
	block.CanTouch = false
	block.CanQuery = false
	block.CastShadow = false
	block:SetAttribute("Feature", featureId)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = block
	weld.Parent = block

	return block
end

local CharacterMakeupServer = {}

-- Shows `applied` for `featureId`, replacing what was there; nil leaves the feature bare.
function CharacterMakeupServer.setFeature(character: Model, featureId: string, applied: MakeupCatalog.Applied?): ()
	local folder = getFolder(character)
	for _, child in folder:GetChildren() do
		if child:GetAttribute("Feature") == featureId then
			child:Destroy()
		end
	end

	local head = character:FindFirstChild("Head")
	local feature = MakeupCatalog.getFeature(featureId)
	local swatch = if applied and feature then MakeupCatalog.getColor(feature, applied.color) else nil
	if not applied or not swatch or not head or not head:IsA("BasePart") then
		return
	end
	local finish = if applied.finish then MakeupCatalog.getFinish(applied.finish) else nil
	local material = if finish then finish.material else Enum.Material.SmoothPlastic

	for _, piece in PIECES[featureId] or {} do
		buildPiece(head, piece, featureId, swatch.color, material).Parent = folder
	end
end

-- Rebuilds every feature from `makeup` (used when a character respawns).
function CharacterMakeupServer.apply(character: Model, makeup: MakeupCatalog.Makeup): ()
	for _, feature in MakeupCatalog.features do
		CharacterMakeupServer.setFeature(character, feature.id, makeup[feature.id])
	end
end

return CharacterMakeupServer
