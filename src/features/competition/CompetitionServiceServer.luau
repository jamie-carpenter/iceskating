-- The judges' desk by the competition rink. Clicking it opens the competition window; a skater who
-- has reached all three skill targets their coach sets (CoachCatalog) can compete from there. The
-- competition itself (jumps and spins in a shuffled order) runs in PerformanceServiceServer;
-- skating it to the end earns the coach's gold reward here.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CoachCatalog = require(ReplicatedStorage.Source.Features.Coach.CoachCatalog)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local PerformanceServiceServer = require(ServerScriptService.Features.Performance.PerformanceServiceServer)

local CONFIG = GameConfig.competition

local CompetitionServiceServer = {}

local function isNear(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (part.Position - root.Position).Magnitude <= CONFIG.useRange
end

-- Whether `player` has reached every skill target their coach sets.
function CompetitionServiceServer.isReady(_self: CompetitionServiceServer, player: Player): boolean
	local data = Data.server[player]
	if not data then
		return false
	end
	local skills = { jumps = data.jumps(), spins = data.spins(), strength = data.strength() }
	for skill, target in CoachCatalog.get(data.coachLevel()).targets do
		if (skills[skill] or 0) < target then
			return false
		end
	end
	return true
end

function CompetitionServiceServer.init(self: CompetitionServiceServer): ()
	self.networker = Networker.server.new("CompetitionService", self, { self.compete })

	local function setup(desk: Instance)
		if not desk:IsA("BasePart") then
			warn(`Competition desk {desk:GetFullName()} needs to be a part`)
			return
		end
		if desk:FindFirstChildWhichIsA("ClickDetector") then
			return
		end
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CONFIG.clickRange
		detector.MouseClick:Connect(function(player)
			self.networker:fire(player, "onDeskOpened", desk)
		end)
		detector.Parent = desk
	end
	for _, desk in CollectionService:GetTagged(CONFIG.deskTag) do
		setup(desk)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.deskTag):Connect(setup)
end

-- Client: compete now, from this desk.
function CompetitionServiceServer.compete(self: CompetitionServiceServer, player: Player, desk: unknown): ()
	if typeof(desk) ~= "Instance" or not desk:IsA("BasePart") or not desk:HasTag(CONFIG.deskTag) then
		return
	end
	-- with rounds on, the rink is theirs
	if GameConfig.round.enabled or not isNear(player, desk) or not self:isReady(player) then
		return
	end
	PerformanceServiceServer:startCompetition(player, function(): number
		-- skated to the end: the coach's reward
		local data = Data.server[player]
		if not data then
			return 0
		end
		local reward = CoachCatalog.get(data.coachLevel()).reward
		data.currency(function(gold)
			return gold + reward
		end)
		data.competitionsCompleted(function(count)
			return count + 1
		end)
		return reward
	end)
end

type CompetitionServiceServer = typeof(CompetitionServiceServer) & {
	networker: Networker.Server,
}

return CompetitionServiceServer :: CompetitionServiceServer
