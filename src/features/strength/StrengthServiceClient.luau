-- Client half of the strength gym: mirrors the skater's strength from their profile and opens the
-- training window when equipment is clicked, closing it when the skater walks away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local StrengthCatalog = require(ReplicatedStorage.Source.Features.Strength.StrengthCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)

local CONFIG = GameConfig.strength

local player = Players.LocalPlayer

-- how far the equipment's weight lifts on a rep
local LIFT_HEIGHT = 1.2
local LIFT_TIME = 0.12

local StrengthServiceClient = {}

-- UI state, mirrored from the profile
StrengthServiceClient.strength = Vide.source(0)
-- the clicked equipment while its training window is open
StrengthServiceClient.equipment = Vide.source(nil :: BasePart?)

-- the client's copy of the server's click limit, so dropped clicks show no gain
local tokens = CONFIG.maxClicksPerSecond
local tokensAt = os.clock()
local function takeClick(): boolean
	local now = os.clock()
	tokens = math.min(CONFIG.maxClicksPerSecond, tokens + (now - tokensAt) * CONFIG.maxClicksPerSecond)
	tokensAt = now
	if tokens < 1 then
		return false
	end
	tokens -= 1
	return true
end

local function equipmentOf(part: BasePart?): StrengthCatalog.Equipment?
	local id = part and part:GetAttribute("EquipmentId")
	return if type(id) == "string" then StrengthCatalog.getEquipment(id) else nil
end


StrengthServiceClient.equipmentOf = equipmentOf


function StrengthServiceClient.init(self: StrengthServiceClient): ()
	self.networker = Networker.client.new("StrengthService", self)

	self.strength(Data.client.strength())
	Data.client.strength.Changed(function(value)
		self.strength(value)
	end)

	-- walking away closes the window
	RunService.Heartbeat:Connect(function()
		local part = self.equipment()
		if not part then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (part.Position - root.Position).Magnitude > CONFIG.useRange then
			self.equipment(nil)
		end
	end)
end

-- One rep on the open equipment. Returns the strength it adds, or nil if it doesn't count (locked
-- equipment, or clicking faster than the server accepts).
function StrengthServiceClient.rep(self: StrengthServiceClient): number?
	local part = self.equipment()
	local equipment = equipmentOf(part)
	if not part or not equipment or self.strength() < equipment.required or not takeClick() then
		return nil
	end
	self.networker:fire("rep", part)

	-- bob the equipment's weight (only this skater sees it)
	local weight = part.Parent and part.Parent:FindFirstChild("Weight")
	if weight and weight:IsA("BasePart") and not weight:GetAttribute("Lifting") then
		weight:SetAttribute("Lifting", true)
		local rest = weight.CFrame
		local tween = TweenService:Create(
			weight,
			TweenInfo.new(LIFT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
			{ CFrame = rest + Vector3.new(0, LIFT_HEIGHT, 0) }
		)
		tween.Completed:Once(function()
			weight.CFrame = rest
			weight:SetAttribute("Lifting", nil)
		end)
		tween:Play()
	end
	return equipment.gain
end

function StrengthServiceClient.closeEquipment(self: StrengthServiceClient): ()
	self.equipment(nil)
end

-- Server: a piece of equipment was clicked.
function StrengthServiceClient.onEquipmentOpened(self: StrengthServiceClient, part: BasePart): ()
	self.equipment(part)
end

type StrengthServiceClient = typeof(StrengthServiceClient) & {
	networker: Networker.Client,
}

return StrengthServiceClient :: StrengthServiceClient
