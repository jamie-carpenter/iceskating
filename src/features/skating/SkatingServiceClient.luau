local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage.Packages.Networker)

local SkatingServiceClient = {}

function SkatingServiceClient.init(self: SkatingServiceClient): ()
	self.networker = Networker.client.new("SkatingService", self)
end

type SkatingServiceClient = typeof(SkatingServiceClient) & {
	networker: Networker.Client,
}

return SkatingServiceClient :: SkatingServiceClient
