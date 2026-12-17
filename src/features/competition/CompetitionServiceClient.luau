-- Client half of the judges' desk: opens the competition window when the desk is clicked (closing
-- it when the skater walks away) and asks the server to compete.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local Vide = require(ReplicatedStorage.Packages.Vide)

local CONFIG = GameConfig.competition

local player = Players.LocalPlayer

local CompetitionServiceClient = {}

-- the clicked desk while its window is open
CompetitionServiceClient.desk = Vide.source(nil :: BasePart?)

function CompetitionServiceClient.init(self: CompetitionServiceClient): ()
	self.networker = Networker.client.new("CompetitionService", self)

	-- walking away closes the window
	RunService.Heartbeat:Connect(function()
		local desk = self.desk()
		if not desk then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (desk.Position - root.Position).Magnitude > CONFIG.useRange then
			self.desk(nil)
		end
	end)
end

function CompetitionServiceClient.compete(self: CompetitionServiceClient): ()
	local desk = self.desk()
	if desk then
		self.networker:fire("compete", desk)
		self.desk(nil)
	end
end

function CompetitionServiceClient.close(self: CompetitionServiceClient): ()
	self.desk(nil)
end

-- Server: the judges' desk was clicked.
function CompetitionServiceClient.onDeskOpened(self: CompetitionServiceClient, desk: BasePart): ()
	self.desk(desk)
end

type CompetitionServiceClient = typeof(CompetitionServiceClient) & {
	networker: Networker.Client,
}

return CompetitionServiceClient :: CompetitionServiceClient
