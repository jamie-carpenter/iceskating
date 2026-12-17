local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AvatarServiceServer = require(ServerScriptService.Features.Avatar.AvatarServiceServer)
local ChoreoServiceServer = require(ServerScriptService.Features.Choreo.ChoreoServiceServer)
local CoachServiceServer = require(ServerScriptService.Features.Coach.CoachServiceServer)
local CompetitionServiceServer = require(ServerScriptService.Features.Competition.CompetitionServiceServer)
local Data = require(ReplicatedStorage.Source.Game.Data)
local PerformanceServiceServer = require(ServerScriptService.Features.Performance.PerformanceServiceServer)
local RoundServiceServer = require(ServerScriptService.Features.Round.RoundServiceServer)
local SkatingServiceServer = require(ServerScriptService.Features.Skating.SkatingServiceServer)
local SpinServiceServer = require(ServerScriptService.Features.Spin.SpinServiceServer)
local StrengthServiceServer = require(ServerScriptService.Features.Strength.StrengthServiceServer)
local WardrobeServiceServer = require(ServerScriptService.Features.Wardrobe.WardrobeServiceServer)

-- For testing in Studio (see CoachServiceServer.TEST_READY): join with every skill already at the
-- target the coach sets
if CoachServiceServer.TEST_READY then
	function Data.server.Service.onPlayerInit(_self, _player: Player, data: Data.Profile)
		CoachServiceServer.readyForTesting(data)
	end
end

Data.server.Service:init()
AvatarServiceServer:init()
ChoreoServiceServer:init()
CoachServiceServer:init()
CompetitionServiceServer:init()
PerformanceServiceServer:init()
RoundServiceServer:init()
SkatingServiceServer:init()
SpinServiceServer:init()
StrengthServiceServer:init()
WardrobeServiceServer:init()
