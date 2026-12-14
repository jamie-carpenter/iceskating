local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local SkatingServiceServer = {}

function SkatingServiceServer.init(self: SkatingServiceServer): ()
	self.networker = Networker.server.new("SkatingService", self, {})
end

type SkatingServiceServer = typeof(SkatingServiceServer) & {
	networker: Networker.Server,
}

return SkatingServiceServer :: SkatingServiceServer
