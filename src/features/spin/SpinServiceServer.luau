-- The spin studio. Clicking a spin pad opens its window; starting a spin moves the skater to the
-- middle of the pad and gives them a countdown. Their client runs the minigame (SpinGauge) and
-- spins their body, then reports the rotations they earned. The server caps that at what is
-- possible in the time the spin ran and adds it to their spins skill.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local SpinGauge = require(ReplicatedStorage.Source.Features.Spin.SpinGauge)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)

local CONFIG = GameConfig.spin

-- a report this long after a spin should have ended no longer counts
local REPORT_GRACE = 5

type Spin = {
	pad: BasePart,
	-- the spin trick being practised
	trick: TrickCatalog.Trick,
	-- server time the spin starts (after the countdown)
	startsAt: number,
}

local SpinServiceServer = {}

-- whether skaters can start a practice spin (a round closes it while everyone is watching the rink)
SpinServiceServer.practiceOpen = true

local function isNear(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (part.Position - root.Position).Magnitude <= CONFIG.useRange
end

function SpinServiceServer.init(self: SpinServiceServer): ()
	self.networker = Networker.server.new("SpinService", self, { self.startSpin, self.reportSpin })
	self.spins = {}

	local function setup(pad: Instance)
		if not pad:IsA("BasePart") then
			warn(`Spin pad {pad:GetFullName()} needs to be a part`)
			return
		end
		if pad:FindFirstChildWhichIsA("ClickDetector") then
			return
		end
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = CONFIG.clickRange
		detector.MouseClick:Connect(function(player)
			self.networker:fire(player, "onSpinPadOpened", pad)
		end)
		detector.Parent = pad
	end
	for _, pad in CollectionService:GetTagged(CONFIG.stationTag) do
		setup(pad)
	end
	CollectionService:GetInstanceAddedSignal(CONFIG.stationTag):Connect(setup)

	Players.PlayerRemoving:Connect(function(player)
		self.spins[player] = nil
	end)
end

-- Client: start a spin of `spinId` (a spin my coaches have taught me) on this pad.
function SpinServiceServer.startSpin(self: SpinServiceServer, player: Player, pad: unknown, spinId: unknown): ()
	if not self.practiceOpen then
		return
	end
	if typeof(pad) ~= "Instance" or not pad:IsA("BasePart") or not pad:HasTag(CONFIG.stationTag) then
		return
	end
	local data = Data.server[player]
	local trick = if type(spinId) == "string" then TrickCatalog.get(spinId) else nil
	if not data or not trick or trick.kind ~= "Spin" or trick.coach > data.coachLevel() then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or not isNear(player, pad) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local current = self.spins[player]
	if current and now < current.startsAt + CONFIG.length + REPORT_GRACE then
		return
	end
	-- one skater per pad
	for other, spin in self.spins do
		if other ~= player and spin.pad == pad and now < spin.startsAt + CONFIG.length + REPORT_GRACE then
			return
		end
	end

	local spin: Spin = { pad = pad, trick = trick, startsAt = now + CONFIG.countdown }
	self.spins[player] = spin

	-- stand them in the middle of the pad, keeping the way they face
	local pivot = character:GetPivot()
	local height = pivot.Position.Y - pad.Position.Y
	character:PivotTo(pivot.Rotation + pad.Position + Vector3.new(0, math.max(height, 0), 0))

	self.networker:fire(player, "onSpinStarted", pad, trick.id, spin.startsAt, math.random(1, 2 ^ 30))
end

-- Client: my spin is over and earned this many rotations.
function SpinServiceServer.reportSpin(self: SpinServiceServer, player: Player, rotations: unknown): ()
	local spin = self.spins[player]
	local data = Data.server[player]
	if not spin or not data then
		return
	end
	self.spins[player] = nil
	if type(rotations) ~= "number" or rotations ~= rotations then
		return
	end
	local elapsed = workspace:GetServerTimeNow() - spin.startsAt
	if elapsed < 0 or elapsed > CONFIG.length + REPORT_GRACE then
		return
	end
	-- no more than full speed the whole time it ran
	local possible = SpinGauge.mostRotations(math.min(elapsed, CONFIG.length))
	local gain = SpinGauge.skillFor(math.clamp(rotations, 0, possible), spin.trick.difficulty)
	if gain > 0 then
		data.spins(function(spins)
			return spins + gain
		end)
	end
	self.networker:fire(player, "onSpinScored", gain)
end

-- Stops `player`'s practice spin (earning nothing), say because their round turn is up.
function SpinServiceServer.cancel(self: SpinServiceServer, player: Player): ()
	if self.spins[player] then
		self.spins[player] = nil
		self.networker:fire(player, "onSpinCancelled")
	end
end

type SpinServiceServer = typeof(SpinServiceServer) & {
	networker: Networker.Server,
	spins: { [Player]: Spin },
}

return SpinServiceServer :: SpinServiceServer
