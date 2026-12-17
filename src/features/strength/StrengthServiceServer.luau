-- The strength gym. Clicking a piece of equipment opens its training window; every click there is a
-- rep that adds the equipment's gain to the skater's strength.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local StrengthCatalog = require(ReplicatedStorage.Source.Features.Strength.StrengthCatalog)

local CONFIG = GameConfig.strength

type Bucket = { tokens: number, at: number }

local StrengthServiceServer = {}

local function isNear(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (part.Position - root.Position).Magnitude <= CONFIG.useRange
end

function StrengthServiceServer.init(self: StrengthServiceServer): ()
	self.networker = Networker.server.new("StrengthService", self, { self.rep })
	self.buckets = {}

	local function setup(part: Instance)
		if not part:IsA("BasePart") then
			warn(`Strength equipment {part:GetFullName()} needs to be a part`)
			return
		end
		if part:GetAttribute("EquipmentId") == nil then
			warn(`Strength equipment {part:GetFullName()} needs an "EquipmentId" attribute`)
		end
		if part:FindFirstChildWhichIsA("ClickDetector") then
			return
		end
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CONFIG.clickRange
		detector.MouseClick:Connect(function(player)
			self.networker:fire(player, "onEquipmentOpened", part)
		end)
		detector.Parent = part
	end
	for _, part in CollectionService:GetTagged(CONFIG.equipmentTag) do
		setup(part)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.equipmentTag):Connect(setup)

	Players.PlayerRemoving:Connect(function(player)
		self.buckets[player] = nil
	end)
end

-- Whether one more rep from `player` counts right now (at most maxClicksPerSecond, with a second's
-- worth of burst).
function StrengthServiceServer._takeClick(self: StrengthServiceServer, player: Player): boolean
	local now = os.clock()
	local bucket = self.buckets[player]
	if not bucket then
		bucket = { tokens = CONFIG.maxClicksPerSecond, at = now }
		self.buckets[player] = bucket
	end
	bucket.tokens = math.min(CONFIG.maxClicksPerSecond, bucket.tokens + (now - bucket.at) * CONFIG.maxClicksPerSecond)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

-- Client: one rep on this piece of equipment.
function StrengthServiceServer.rep(self: StrengthServiceServer, player: Player, part: unknown): ()
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part:HasTag(CONFIG.equipmentTag) then
		return
	end
	local equipmentId = part:GetAttribute("EquipmentId")
	local equipment = if type(equipmentId) == "string" then StrengthCatalog.getEquipment(equipmentId) else nil
	local data = Data.server[player]
	if not equipment or not data or not isNear(player, part) then
		return
	end
	if data.strength() < equipment.required or not self:_takeClick(player) then
		return
	end
	data.strength(function(strength)
		return strength + equipment.gain
	end)
end

type StrengthServiceServer = typeof(StrengthServiceServer) & {
	networker: Networker.Server,
	buckets: { [Player]: Bucket },
}

return StrengthServiceServer :: StrengthServiceServer
