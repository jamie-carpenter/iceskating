-- Client half of the choreo station: mirrors the player's gold, coach level and routine
-- from their profile for the UI, opens the window when a station is clicked and closes it when the
-- skater walks away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local Vide = require(ReplicatedStorage.Packages.Vide)

local CONFIG = GameConfig.choreo

local player = Players.LocalPlayer

local ChoreoServiceClient = {}

-- UI state, mirrored from the profile
ChoreoServiceClient.currency = Vide.source(0)
ChoreoServiceClient.coachLevel = Vide.source(1)
ChoreoServiceClient.routine = Vide.source({} :: { string })
-- the clicked station while the window is open
ChoreoServiceClient.station = Vide.source(nil :: BasePart?)

-- Keeps `target` equal to a profile value.
local function mirror<T>(value: any, target: (T) -> T)
	target(value())
	value.Changed(function()
		-- arrays change in place, so hand Vide a fresh table to notice it
		local current = value()
		target(if type(current) == "table" then table.clone(current) else current)
	end)
end

function ChoreoServiceClient.init(self: ChoreoServiceClient): ()
	self.networker = Networker.client.new("ChoreoService", self)

	mirror(Data.client.currency, self.currency)
	mirror(Data.client.coachLevel, self.coachLevel)
	mirror(Data.client.routine, self.routine)

	-- walking away from the station closes its window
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

function ChoreoServiceClient.setRoutine(self: ChoreoServiceClient, routine: { string }): ()
	self.networker:fire("setRoutine", routine)
end

function ChoreoServiceClient.close(self: ChoreoServiceClient): ()
	self.station(nil)
end

-- Server: a choreo station was clicked.
function ChoreoServiceClient.onChoreoOpened(self: ChoreoServiceClient, station: BasePart): ()
	self.station(station)
end

type ChoreoServiceClient = typeof(ChoreoServiceClient) & {
	networker: Networker.Client,
}

return ChoreoServiceClient :: ChoreoServiceClient
