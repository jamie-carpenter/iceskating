-- The coach station. Clicking it opens the coaches window, where a skater hires the next coach up
-- the ladder (CoachCatalog) with gold. Their coach level is saved to their profile, which
-- replicates to their client; it unlocks the coach's tricks and sets the next competition's skill
-- targets.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CoachCatalog = require(ReplicatedStorage.Source.Features.Coach.CoachCatalog)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)

local CONFIG = GameConfig.coach

local CoachServiceServer = {}

-- For testing in Studio: give Workspace a "StartCompetitionReady" attribute set to true and every
-- skill is raised to the coach's targets on joining and on hiring a coach.
CoachServiceServer.TEST_READY = RunService:IsStudio() and workspace:GetAttribute("StartCompetitionReady") == true

-- Raises a just-loaded profile's skills to its coach's targets (TEST_READY only).
function CoachServiceServer.readyForTesting(data: Data.Profile): ()
	for skill, target in CoachCatalog.get(data.coachLevel).targets do
		data[skill] = math.max(data[skill], target)
	end
end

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

function CoachServiceServer.init(self: CoachServiceServer): ()
	self.networker = Networker.server.new("CoachService", self, { self.hire })

	local function setup(station: Instance)
		if not station:IsA("BasePart") then
			warn(`Coach station {station:GetFullName()} needs to be a part`)
			return
		end
		if station:FindFirstChildWhichIsA("ClickDetector") then
			return
		end
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CONFIG.clickRange
		detector.MouseClick:Connect(function(player)
			self.networker:fire(player, "onCoachOpened", station)
		end)
		detector.Parent = station
	end
	for _, station in CollectionService:GetTagged(CONFIG.stationTag) do
		setup(station)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.stationTag):Connect(setup)
end

-- Client: hire the next coach up the ladder.
function CoachServiceServer.hire(_self: CoachServiceServer, player: Player): ()
	local data = Data.server[player]
	if not data or not isNearStation(player) then
		return
	end
	local nextCoach = CoachCatalog.nextCoach(data.coachLevel())
	if not nextCoach or data.currency() < nextCoach.price then
		return
	end
	data.currency(function(gold)
		return gold - nextCoach.price
	end)
	data.coachLevel(nextCoach.level)

	if CoachServiceServer.TEST_READY then
		data.jumps(math.max(data.jumps(), nextCoach.targets.jumps))
		data.spins(math.max(data.spins(), nextCoach.targets.spins))
		data.strength(math.max(data.strength(), nextCoach.targets.strength))
	end
end

type CoachServiceServer = typeof(CoachServiceServer) & {
	networker: Networker.Server,
}

return CoachServiceServer :: CoachServiceServer
