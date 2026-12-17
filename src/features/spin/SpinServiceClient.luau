-- Client half of the spin studio: mirrors the skater's spins skill, opens a pad's window when it is
-- clicked (closing it when the skater walks away), and runs their spin: the countdown, the
-- minigame (SpinGauge) with the hold input, the body's motion, and the report to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraFx = require(ReplicatedStorage.Source.Core.Platform.CameraFx)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local RhythmAudio = require(ReplicatedStorage.Source.Features.Performance.RhythmAudio)
local SkateEffects = require(ReplicatedStorage.Source.Features.Performance.SkateEffects)
local SpinGauge = require(ReplicatedStorage.Source.Features.Spin.SpinGauge)
local SpinInput = require(ReplicatedStorage.Source.Features.Spin.SpinInput)
local SpinMotion = require(ReplicatedStorage.Source.Features.Spin.SpinMotion)
local TouchControls = require(ReplicatedStorage.Source.Core.Platform.TouchControls)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)

local CONFIG = GameConfig.spin

local player = Players.LocalPlayer

export type Phase = "idle" | "countdown" | "spinning" | "result"

-- What the spin HUD shows, refreshed every frame of a spin.
export type Snapshot = {
	speed: number,
	zoneLow: number,
	zoneHigh: number,
	rotations: number,
	wobble: number,
	-- which way the needle is off, while outside the zone
	off: ("fast" | "slow")?,
	timeLeft: number,
}

export type Result = {
	outcome: SpinGauge.Outcome,
	rotations: number,
	-- the spins skill the server added; nil until it answers
	gain: number?,
}

local SpinServiceClient = {}

-- mirrored from the profile
SpinServiceClient.spins = Vide.source(0)
-- the clicked pad while its window is open
SpinServiceClient.pad = Vide.source(nil :: BasePart?)
SpinServiceClient.phase = Vide.source("idle" :: Phase)
-- server time my spin starts
SpinServiceClient.startsAt = Vide.source(0)
SpinServiceClient.gauge = Vide.source(nil :: Snapshot?)
-- how my last spin went
SpinServiceClient.result = Vide.source(nil :: Result?)
-- my coach (mirrored from the profile), and the spin I've picked to practise
SpinServiceClient.coachLevel = Vide.source(1)
SpinServiceClient.chosenSpin = Vide.source("twofootspin")

-- calls off the spin running now, if it can still be called off
local cancelSpin: (() -> ())? = nil

local function snapshot(state: SpinGauge.State): Snapshot
	local low, high = SpinGauge.zone(state)
	return {
		speed = state.speed,
		zoneLow = low,
		zoneHigh = high,
		rotations = math.floor(state.rotations),
		wobble = state.wobble,
		off = if state.speed > high then "fast" elseif state.speed < low then "slow" else nil,
		timeLeft = math.max(0, state.length - state.t),
	}
end

function SpinServiceClient.init(self: SpinServiceClient): ()
	self.networker = Networker.client.new("SpinService", self)

	self.spins(Data.client.spins())
	Data.client.spins.Changed(function(value)
		self.spins(value)
	end)
	self.coachLevel(Data.client.coachLevel())
	Data.client.coachLevel.Changed(function(value)
		self.coachLevel(value)
	end)

	-- walking away closes the window (not mid-spin: the skater is held on the pad then)
	RunService.Heartbeat:Connect(function()
		local pad = self.pad()
		if not pad or self.phase() ~= "idle" then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (pad.Position - root.Position).Magnitude > CONFIG.useRange then
			self.pad(nil)
		end
	end)
end

-- The spins my coaches have taught me, easiest first.
function SpinServiceClient.unlockedSpins(self: SpinServiceClient): { TrickCatalog.Trick }
	local spins = {}
	for _, trick in TrickCatalog.tricks do
		if trick.kind == "Spin" and trick.coach <= self.coachLevel() then
			table.insert(spins, trick)
		end
	end
	return spins
end

-- The spin I'll practise: the one I picked, if I know it, else the first I know.
function SpinServiceClient.practiceSpin(self: SpinServiceClient): TrickCatalog.Trick
	local chosen = TrickCatalog.get(self.chosenSpin())
	if chosen and chosen.kind == "Spin" and chosen.coach <= self.coachLevel() then
		return chosen
	end
	return self:unlockedSpins()[1]
end

-- Picks the next (`step` 1) or previous (-1) spin I know to practise.
function SpinServiceClient.cycleSpin(self: SpinServiceClient, step: number): ()
	local spins = self:unlockedSpins()
	local at = table.find(spins, self:practiceSpin()) or 1
	self.chosenSpin(spins[(at - 1 + step) % #spins + 1].id)
end

-- Start a spin on the open pad.
function SpinServiceClient.start(self: SpinServiceClient): ()
	local pad = self.pad()
	if pad and self.phase() == "idle" then
		self.networker:fire("startSpin", pad, self:practiceSpin().id)
	end
end

function SpinServiceClient.close(self: SpinServiceClient): ()
	if self.phase() == "idle" then
		self.pad(nil)
	end
end

-- Server: a spin pad was clicked.
function SpinServiceClient.onSpinPadOpened(self: SpinServiceClient, pad: BasePart): ()
	if self.phase() == "idle" then
		self.pad(pad)
	end
end

-- Server: my spin of `spinId` on `pad` starts at `startsAt`; `seed` sets how the zone drifts.
function SpinServiceClient.onSpinStarted(
	self: SpinServiceClient,
	pad: BasePart,
	spinId: string,
	startsAt: number,
	seed: number
): ()
	local trick = TrickCatalog.get(spinId)
	if self.phase() ~= "idle" or not trick then
		return
	end
	self.pad(pad)
	self:runSpin({
		trick = trick,
		startsAt = startsAt,
		seed = seed,
		spot = pad,
		onFinished = function(_outcome, rotations)
			self.networker:fire("reportSpin", rotations)
		end,
	})
end

export type SpinOptions = {
	-- the spin trick: how hard the minigame is and how the body holds it
	trick: TrickCatalog.Trick,
	-- server time the spin starts (a countdown shows until then)
	startsAt: number,
	-- sets how the zone drifts
	seed: number,
	-- seconds the spin lasts (default GameConfig.spin.length)
	length: number?,
	-- spin the body in the middle of this part (a spin pad); without it the caller moves the body,
	-- following the pose runSpin returns
	spot: BasePart?,
	-- seconds the result shows afterwards (default GameConfig.spin.resultsTime)
	resultsTime: number?,
	-- told how it went as soon as the spin is over
	onFinished: (SpinGauge.Outcome, number) -> (),
}

-- Runs a spin of the local skater: the countdown to `startsAt`, the minigame with the hold input,
-- the body's motion (if `spot` is given) and the result. Returns the spin's live pose, for moving
-- the body yourself.
function SpinServiceClient.runSpin(self: SpinServiceClient, options: SpinOptions): () -> SpinMotion.Pose
	local state = SpinGauge.new(options.seed, options.length, options.trick.difficulty)
	local function pose(): SpinMotion.Pose
		return {
			rate = if self.phase() == "spinning" then SpinGauge.rotationRate(state) else 0,
			wobble = state.wobble,
			fallen = state.outcome == "Fall",
		}
	end
	local character = player.Character
	if not character or self.phase() ~= "idle" then
		return pose
	end
	self.result(nil)
	self.startsAt(options.startsAt)
	self.gauge(snapshot(state))
	self.phase("countdown")
	SpinInput.setEnabled(true)
	TouchControls.setHidden("Spin", true)

	local stopMotion = if options.spot then SpinMotion.start(character, options.spot, options.trick.pose, pose) else function() end

	-- on a spin pad it sparkles here; in a routine everyone watching sees it (PerformanceServiceClient)
	local setSparkles, stopSparkles = function(_amount: number) end, function() end
	if options.spot then
		setSparkles, stopSparkles = SkateEffects.spinSparkles(character)
	end
	local turns = 0

	local connection: RBXScriptConnection

	-- the server can call the spin off (onSpinCancelled) until it is over
	local cancelled = false
	local function cancel()
		cancelled = true
		connection:Disconnect()
		SpinInput.setEnabled(false)
		TouchControls.setHidden("Spin", false)
		stopSparkles()
		CameraFx.setSpin(0)
		stopMotion()
		self.result(nil)
		self.phase("idle")
		self.pad(nil)
	end
	cancelSpin = cancel

	connection = RunService.Heartbeat:Connect(function(dt)
		if self.phase() == "countdown" then
			if workspace:GetServerTimeNow() < options.startsAt then
				return
			end
			self.phase("spinning")
		end
		if not character.Parent then
			-- respawned mid-spin: count what they had
			state.outcome = state.outcome or "Stall"
		end
		SpinGauge.step(state, dt, SpinInput.isHeld())
		self.gauge(snapshot(state))
		setSparkles(state.speed)
		if options.spot then
			CameraFx.setSpin(state.speed)
		end
		if not state.outcome then
			-- a scrape every turn, higher and louder as it winds up (a routine's spins are heard by
			-- everyone watching, so PerformanceServiceClient plays those)
			if options.spot and math.floor(state.rotations) > turns then
				turns = math.floor(state.rotations)
				RhythmAudio.playTurn(state.speed)
				CameraFx.punch(0.25 + 0.5 * state.speed)
			end
			return
		end

		-- the spin is over: report it, show the result, then give the body back
		connection:Disconnect()
		SpinInput.setEnabled(false)
		TouchControls.setHidden("Spin", false)
		stopSparkles()
		CameraFx.setSpin(0)
		RhythmAudio.play(if state.outcome == "Fall" then "fall" else "brake")
		if options.spot and state.outcome == "Clean" then
			SkateEffects.finishSpin(character, SpinMotion.topOf(options.spot))
		end
		options.onFinished(state.outcome, state.rotations)
		self.result({
			outcome = state.outcome,
			rotations = math.floor(state.rotations),
			gain = nil,
		})
		local resultsTime = options.resultsTime or CONFIG.resultsTime
		local function finish()
			if cancelled then
				return
			end
			if cancelSpin == cancel then
				cancelSpin = nil
			end
			stopMotion()
			self.phase("idle")
		end
		if resultsTime <= 0 then
			finish()
			return
		end
		self.phase("result")
		task.delay(resultsTime, finish)
	end)
	return pose
end

-- Server: my practice spin was called off (my round turn is up).
function SpinServiceClient.onSpinCancelled(_self: SpinServiceClient): ()
	local cancel = cancelSpin
	cancelSpin = nil
	if cancel then
		cancel()
	end
end

-- Server: my last spin added `gain` to my spins skill.
function SpinServiceClient.onSpinScored(self: SpinServiceClient, gain: number): ()
	local result = self.result()
	if result then
		self.result({ outcome = result.outcome, rotations = result.rotations, gain = gain })
	end
end

type SpinServiceClient = typeof(SpinServiceClient) & {
	networker: Networker.Client,
}

return SpinServiceClient :: SpinServiceClient
