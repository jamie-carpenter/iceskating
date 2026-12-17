-- Keeps everyone's skating poses going on this client. My own skater strokes across the ice when I
-- move on it (during jumps and spins SkaterMotion and SpinMotion choose the pose instead), and
-- whatever pose I'm in is sent to the server; other players are shown in the pose theirs shared.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local SkatePoses = require(ReplicatedStorage.Source.Features.Skating.SkatePoses)
local SkaterPoser = require(ReplicatedStorage.Source.Features.Skating.SkaterPoser)

-- moving slower than this (studs a second) is standing
local MIN_SPEED = 2

local player = Players.LocalPlayer

local SkatingServiceClient = {}

-- The pose for getting about on foot: stroking on the ice, the usual animations anywhere else.
local function freePose(humanoid: Humanoid, root: BasePart): string?
	local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local onIce = humanoid.FloorMaterial == Enum.Material.Ice
	return if onIce and velocity.Magnitude > MIN_SPEED then "Skate" else nil
end

function SkatingServiceClient.init(self: SkatingServiceClient): ()
	self.networker = Networker.client.new("SkatingService", self)

	local sentFor: Model? = nil
	local sent: string? = nil
	RunService.Heartbeat:Connect(function()
		for _, other in Players:GetPlayers() do
			local character = other.Character
			if not character then
				continue
			end
			if other ~= player then
				SkaterPoser.set(character, character:GetAttribute(SkatePoses.ATTRIBUTE) :: string?)
				continue
			end

			local humanoid = character:FindFirstChildWhichIsA("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			-- a jump or spin holds the humanoid still and poses the body itself
			if humanoid and root and not humanoid.PlatformStand then
				SkaterPoser.set(character, freePose(humanoid, root))
			end
			local pose = SkaterPoser.get(character)
			if pose ~= sent or character ~= sentFor then
				sent, sentFor = pose, character
				self.networker:fire("setPose", pose)
			end
		end
	end)
end

type SkatingServiceClient = typeof(SkatingServiceClient) & {
	networker: Networker.Client,
}

return SkatingServiceClient :: SkatingServiceClient
