-- Client half of the skater body pick: mirrors the saved body for the UI and sends the first pick.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Source.Game.Data)
local Networker = require(ReplicatedStorage.Packages.Networker)
local Vide = require(ReplicatedStorage.Packages.Vide)

local AvatarServiceClient = {}

-- UI state: the saved body id, "" until the player picks
AvatarServiceClient.bodyType = Vide.source("")
-- the body sent to the server while waiting for it to be saved
AvatarServiceClient.pending = Vide.source(nil :: string?)

function AvatarServiceClient.init(self: AvatarServiceClient): ()
	self.networker = Networker.client.new("AvatarService", self)

	self.bodyType(Data.client.bodyType())
	Data.client.bodyType.Changed(function(bodyType)
		self.bodyType(bodyType)
		self.pending(nil)
	end)
end

function AvatarServiceClient.choose(self: AvatarServiceClient, bodyId: string): ()
	if self.pending() then
		return
	end
	self.pending(bodyId)
	self.networker:fire("chooseBody", bodyId)
end

type AvatarServiceClient = typeof(AvatarServiceClient) & {
	networker: Networker.Client,
}

return AvatarServiceClient :: AvatarServiceClient
