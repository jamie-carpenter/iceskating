-- Passes on which skating pose each player is in. A skater's own client decides it and moves its
-- joints; this shares it as an attribute on their character for everyone else's client to show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)
local SkatePoses = require(ReplicatedStorage.Source.Features.Skating.SkatePoses)

local SkatingServiceServer = {}

function SkatingServiceServer.init(self: SkatingServiceServer): ()
	self.networker = Networker.server.new("SkatingService", self, { self.setPose })
end

-- Client: the skating pose I'm in now (nil for none).
function SkatingServiceServer.setPose(_self: SkatingServiceServer, player: Player, name: unknown): ()
	local character = player.Character
	if character and (name == nil or SkatePoses.isPose(name)) then
		character:SetAttribute(SkatePoses.ATTRIBUTE, name)
	end
end

type SkatingServiceServer = typeof(SkatingServiceServer) & {
	networker: Networker.Server,
}

return SkatingServiceServer :: SkatingServiceServer
