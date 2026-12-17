-- Everyone plays as a custom skater body instead of their own Roblox avatar. A player's first join
-- asks them to pick a body (female or male); the pick is saved to their profile and used from then
-- on. Characters don't auto-load: this service spawns each one as a copy of its body's rig, and
-- respawns it after a death.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarCatalog = require(ReplicatedStorage.Source.Features.Avatar.AvatarCatalog)
local Data = require(ReplicatedStorage.Source.Game.Data)
local Networker = require(ReplicatedStorage.Packages.Networker)

local AvatarServiceServer = {}

-- Roblox's default R15 Animate script, taken from a stock character. Custom rigs don't come with
-- one, and without it they slide around unanimated.
local function getDefaultAnimate(): LocalScript?
	local ok, stock = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn(`Couldn't build a stock character for its Animate script: {stock}`)
		return nil
	end
	local animate = stock:FindFirstChild("Animate")
	local copy = if animate and animate:IsA("LocalScript") then animate:Clone() else nil
	stock:Destroy()
	return copy
end

-- Where a fresh character stands: on top of the spawn location, or the world origin without one.
local function spawnPoint(): CFrame
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return spawn.CFrame * CFrame.new(0, spawn.Size.Y / 2, 0)
	end
	return CFrame.identity
end

function AvatarServiceServer.init(self: AvatarServiceServer): ()
	-- characters only spawn once we know which body to give them
	Players.CharacterAutoLoads = false
	self.networker = Networker.server.new("AvatarService", self, { self.chooseBody })
	self.animate = getDefaultAnimate()

	local function onPlayerAdded(player: Player)
		-- an avatar that slipped in before auto-loading was turned off isn't a skater body
		if player.Character then
			player.Character:Destroy()
		end
		local data = Data.server.Service:waitForData(player)
		if data and AvatarCatalog.get(data.bodyType()) then
			self:_spawn(player)
		end
	end
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
end

-- Client: pick a body. Only the first pick counts; after that the saved body is used.
function AvatarServiceServer.chooseBody(self: AvatarServiceServer, player: Player, bodyId: unknown): ()
	if type(bodyId) ~= "string" or not AvatarCatalog.get(bodyId) then
		return
	end
	local data = Data.server.Service:waitForData(player)
	if not data or data.bodyType() ~= "" then
		return
	end
	data.bodyType(bodyId)
	self:_spawn(player)
end

function AvatarServiceServer._spawn(self: AvatarServiceServer, player: Player): ()
	local data = Data.server[player]
	local body = if data then AvatarCatalog.get(data.bodyType()) else nil
	if not body or not player:IsDescendantOf(Players) then
		return
	end
	local rigs = ReplicatedStorage:FindFirstChild(AvatarCatalog.RIGS_FOLDER)
	local rig = rigs and rigs:FindFirstChild(body.rig)
	if not rig or not rig:IsA("Model") then
		warn(`No rig named {body.rig} in ReplicatedStorage.{AvatarCatalog.RIGS_FOLDER}`)
		return
	end

	local character = rig:Clone()
	character.Name = player.Name
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	if self.animate and not character:FindFirstChild("Animate") then
		self.animate:Clone().Parent = character
	end

	-- stand the rig on the spawn point: its lowest point meets the ground
	local boxCFrame, boxSize = character:GetBoundingBox()
	local feet = boxCFrame.Position - Vector3.new(0, boxSize.Y / 2, 0)
	local spawn = spawnPoint()
	local facing = spawn.Rotation
	character:PivotTo(CFrame.new(spawn.Position + (character:GetPivot().Position - feet)) * facing)

	local previous = player.Character
	character.Parent = workspace
	player.Character = character
	if previous then
		previous:Destroy()
	end

	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	if humanoid then
		humanoid.Died:Once(function()
			task.wait(Players.RespawnTime)
			if player.Character == character then
				self:_spawn(player)
			end
		end)
	end
end

type AvatarServiceServer = typeof(AvatarServiceServer) & {
	networker: Networker.Server,
	animate: LocalScript?,
}

return AvatarServiceServer :: AvatarServiceServer
