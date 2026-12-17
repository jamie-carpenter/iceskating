-- The choreo station: skaters pick their routine (its jumps, then its spins) from the tricks their
-- coaches have taught them (see CoachCatalog). It is saved to the player's profile, which
-- replicates to their client, so this service only checks and applies requests. Clicking a station
-- (a tagged part) opens its window on the client.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)

local CONFIG = GameConfig.choreo

local ChoreoServiceServer = {}

local function isNearStation(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, station in CollectionService:GetTagged(CONFIG.stationTag) do
		if station:IsA("BasePart") and (station.Position - root.Position).Magnitude <= CONFIG.useRange then
			return true
		end
	end
	return false
end

function ChoreoServiceServer.init(self: ChoreoServiceServer): ()
	self.networker = Networker.server.new("ChoreoService", self, { self.setRoutine })

	local function setupStation(station: Instance)
		if not station:IsA("BasePart") then
			warn(`Choreo station {station:GetFullName()} needs to be a part`)
			return
		end
		if station:FindFirstChildWhichIsA("ClickDetector") then
			return
		end
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CONFIG.clickRange
		detector.MouseClick:Connect(function(player)
			self.networker:fire(player, "onChoreoOpened", station)
		end)
		detector.Parent = station
	end
	for _, station in CollectionService:GetTagged(CONFIG.stationTag) do
		setupStation(station)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.stationTag):Connect(setupStation)
end

-- Client: set the routine to these trick ids (its jumps then its spins, all different and taught).
function ChoreoServiceServer.setRoutine(_self: ChoreoServiceServer, player: Player, routine: unknown): ()
	local data = Data.server[player]
	if type(routine) ~= "table" or not data or not isNearStation(player) then
		return
	end
	local ids = table.clone(routine :: { any })
	if not TrickCatalog.isValidRoutine(ids, data.coachLevel()) then
		return
	end
	data.routine(ids)
end

-- The trick ids `player` will perform (for the performance flow).
function ChoreoServiceServer.getRoutine(_self: ChoreoServiceServer, player: Player): { string }
	local data = Data.server[player]
	if not data then
		return TrickCatalog.defaultRoutine()
	end
	return TrickCatalog.resolveRoutine(data.routine(), data.coachLevel())
end

type ChoreoServiceServer = typeof(ChoreoServiceServer) & {
	networker: Networker.Server,
}

return ChoreoServiceServer :: ChoreoServiceServer
