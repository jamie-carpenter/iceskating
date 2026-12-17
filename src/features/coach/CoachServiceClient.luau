-- Client half of the coach station: mirrors the skater's gold and coach level, opens the coaches
-- window when the station is clicked (closing it when the skater walks away) and asks to hire.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local Vide = require(ReplicatedStorage.Packages.Vide)

local CONFIG = GameConfig.coach

local player = Players.LocalPlayer

local CoachServiceClient = {}

-- mirrored from the profile
CoachServiceClient.gold = Vide.source(0)
CoachServiceClient.coachLevel = Vide.source(1)
-- the clicked station while its window is open
CoachServiceClient.station = Vide.source(nil :: BasePart?)

function CoachServiceClient.init(self: CoachServiceClient): ()
	self.networker = Networker.client.new("CoachService", self)

	self.gold(Data.client.currency())
	Data.client.currency.Changed(function(value)
		self.gold(value)
	end)
	self.coachLevel(Data.client.coachLevel())
	Data.client.coachLevel.Changed(function(value)
		self.coachLevel(value)
	end)

	-- walking away closes the window
	RunService.Heartbeat:Connect(function()
		local station = self.station()
		if not station then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (station.Position - root.Position).Magnitude > CONFIG.useRange then
			self.station(nil)
		end
	end)
end

function CoachServiceClient.hire(self: CoachServiceClient): ()
	self.networker:fire("hire")
end

function CoachServiceClient.close(self: CoachServiceClient): ()
	self.station(nil)
end

-- Server: the coach station was clicked.
function CoachServiceClient.onCoachOpened(self: CoachServiceClient, station: BasePart): ()
	self.station(station)
end

type CoachServiceClient = typeof(CoachServiceClient) & {
	networker: Networker.Client,
}

return CoachServiceClient :: CoachServiceClient
