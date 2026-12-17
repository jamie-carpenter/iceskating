-- The sound of a routine, on this client: the round's song, kept in step with the shared program
-- clock, and the rhythm game's sound effects, nearly all of them real blades on real ice (short cuts
-- and scrapes for hits and spins, a toe pick, a landing's plant and its long scrape), plus the crowd
-- and the round results reveal's drumrolls and fanfare. Uses the Audio API: the song and the crowd
-- are wired straight to the speakers (2D), the blades through an equalizer that keeps them crisp.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local SongCatalog = require(ReplicatedStorage.Source.Game.Assets.SongCatalog)

local CONFIG = GameConfig.performance

-- keeping the song in step with the program clock. A player's reported position moves in coarse
-- steps, so the drift is averaged over a moment, and small drift is eased out by playing a touch
-- fast or slow (inaudible) rather than by jumping, which stutters; only a big drift jumps
local DRIFT_SMOOTHING = 3
local DRIFT_IGNORE = 0.03
local DRIFT_JUMP = 0.35
-- the most the speed is nudged (1.5% is too little to hear as pitch), and how much per second of drift
local NUDGE_MAX = 0.015
local NUDGE_PER_SECOND = 0.3
-- a song starts a little late (output latency), so it fades in from silence and, this far in while
-- still quiet, jumps once into step if it's off by more than START_TOLERANCE
local FADE_IN = 0.6
local SETTLE_TIME = 0.3
local START_TOLERANCE = 0.02
local FADE_TIME = 1.2
-- copies of each effect, so quick repeats overlap instead of cutting each other off
local POOL_SIZE = 3

export type Effect =
	"perfect"
	| "good"
	| "miss"
	| "hold"
	| "takeoff"
	| "land"
	| "brake"
	| "spin"
	| "applause"
	| "fall"
	| "rollShort"
	| "roll"
	| "fanfare"

-- A stretch of a licensed recording (Pro Sound Effects and APM Music, via the Creator Store).
type Clip = {
	id: string,
	volume: number,
	speed: number?,
	-- seconds in to start, and how long to play (default: all of it)
	start: number?,
	length: number?,
	-- a blade on the ice, which goes through the equalizer
	blade: boolean?,
}

-- The blade recordings were searched by measuring them: cuts start right on a sharp, bright attack,
-- and volumes even them out.
-- Hockey Skates Sliding Back and Forth CU 1: four hard scrapes
local SCRAPES = "9114814002"
-- Hockey Skates Single Kid Skates Away 1: toe pushes
local PUSHES = "9114813552"
-- Hockey Skates Plant Skates Firmly On Ice 1
local PLANT = "9114812949"
-- Ice Skate Hockey Pass Bys 1: one long braking scrape
local BRAKE = "9114867753"

-- The four scrapes, each `length` seconds long.
local function scrapes(volume: number, length: number, speed: number?): { Clip }
	local clips = {}
	for _, cut in { { 2.8, 1 }, { 3.82, 1 }, { 1.67, 1 }, { 0.81, 1.5 } } do
		table.insert(clips, {
			id = SCRAPES,
			volume = volume * cut[2],
			speed = speed,
			start = cut[1],
			length = length,
			blade = true,
		})
	end
	return clips
end

-- Each effect's clips, played in turn so repeats don't sound the same.
local EFFECTS: { [Effect]: { Clip } } = {
	-- a press: a crisp cut of the blade, longer and harder for a perfect one
	perfect = scrapes(1.3, 0.26, 1.15),
	good = scrapes(0.75, 0.17, 1),
	-- a dull skid
	miss = scrapes(0.4, 0.2, 0.6),
	-- digging in through the takeoff's hold
	hold = { { id = SCRAPES, volume = 0.9, start = 1.32, length = 0.6, speed = 0.8, blade = true } },
	-- the toe pick
	takeoff = {
		{ id = PUSHES, volume = 1.6, start = 0.9, length = 0.3, blade = true },
		{ id = PUSHES, volume = 1.6, start = 0.58, length = 0.3, blade = true },
	},
	land = { { id = PLANT, volume = 1.3, start = 1.3, length = 0.5, blade = true } },
	-- the long scrape out of a good landing, or stopping a spin dead
	brake = { { id = BRAKE, volume = 2, start = 2.5, length = 0.9, speed = 1.1, blade = true } },
	-- one turn of a spin
	spin = scrapes(0.8, 0.24, 1),
	-- Wrestling Crowd 5
	applause = { { id = "9120974507", volume = 0.6 } },
	-- Body Fall Thud 2
	fall = { { id = "9113480915", volume = 0.9 } },
	-- results reveal (APM Music): a short snare roll whose cymbal crash lands 0.95s in, a long
	-- snare roll that builds to its peak about 3.5s in, and the winner's fanfare
	rollShort = { { id = "120301655619697", volume = 0.8 } },
	roll = { { id = "1842251033", volume = 0.8 } },
	fanfare = { { id = "1844584698", volume = 0.8 } },
}

-- Scrapes for edge work: the best long stretches. One is picked at random each edge.
local EDGE_CLIPS: { Clip } = {
	{ id = SCRAPES, start = 2.86, length = 1.2, volume = 0.9 },
	{ id = SCRAPES, start = 1.32, length = 1.2, volume = 0.9 },
	{ id = PUSHES, start = 0.6, length = 1.2, volume = 1.1 },
	{ id = BRAKE, start = 1.79, length = 1.2, volume = 1.8 },
}
-- seconds a clip takes to fade at its end (less for short ones)
local CLIP_FADE = 0.25
-- how much louder the song gets at full swell, and how fast it follows
local SWELL_GAIN = 0.6
local SWELL_RATE = 4

local RhythmAudio = {}

local edges: { AudioPlayer } = {}
-- 0 to 1: how much the song is swelling under a spin
local swell = 0

local output: AudioDeviceOutput? = nil
local crispness: AudioEqualizer? = nil
-- each effect's players, in turn through its clips
local pools: { [Effect]: { { clip: Clip, player: AudioPlayer } } } = {}
local cursor: { [Effect]: number } = {}

local function getOutput(): AudioDeviceOutput
	if output and output.Parent then
		return output
	end
	local device = Instance.new("AudioDeviceOutput")
	device.Name = "RhythmOutput"
	device.Parent = SoundService
	output = device
	return device
end

local function wire(from: Instance, to: Instance)
	local connection = Instance.new("Wire")
	connection.SourceInstance = from
	connection.TargetInstance = to
	connection.Parent = from
end

-- The equalizer the blade sounds go through: less rumble, more bite.
local function getCrispness(): AudioEqualizer
	if crispness and crispness.Parent then
		return crispness
	end
	local equalizer = Instance.new("AudioEqualizer")
	equalizer.Name = "BladeCrispness"
	equalizer.LowGain = -10
	equalizer.MidGain = 1
	equalizer.HighGain = 6
	equalizer.Parent = SoundService
	wire(equalizer, getOutput())
	crispness = equalizer
	return equalizer
end

-- A player of `assetId` wired to the speakers, or to `through` on the way there.
local function newPlayer(name: string, assetId: string, through: Instance?): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = `rbxassetid://{assetId}`
	wire(player, through or getOutput())
	player.Parent = SoundService
	return player
end

-- Plays `clip` on `player`, faded out where the clip ends (the recording usually runs on).
local function playClip(player: AudioPlayer, clip: Clip, pitch: number, gain: number)
	local speed = (clip.speed or 1) * pitch
	local playedAt = os.clock()
	player:SetAttribute("PlayedAt", playedAt)
	player.Volume = clip.volume * gain * CONFIG.sfxVolume
	player.PlaybackSpeed = speed
	player.TimePosition = clip.start or 0
	player:Play()
	if not clip.length then
		return
	end
	local length = clip.length / speed
	local fadeTime = math.min(CLIP_FADE, length * 0.4)
	task.delay(length - fadeTime, function()
		-- unless it was started again since
		if player:GetAttribute("PlayedAt") ~= playedAt then
			return
		end
		local fade = TweenService:Create(player, TweenInfo.new(fadeTime), { Volume = 0 })
		fade:Play()
		fade.Completed:Once(function()
			if player:GetAttribute("PlayedAt") == playedAt then
				player:Stop()
			end
		end)
	end)
end

-- Loads every effect up front so the first hit isn't late.
function RhythmAudio.preload(): ()
	for name, effect in EFFECTS do
		local pool = {}
		for i = 1, math.max(POOL_SIZE, #effect) do
			local clip = effect[(i - 1) % #effect + 1]
			local through = if clip.blade then getCrispness() else nil
			pool[i] = { clip = clip, player = newPlayer(`Sfx_{name}_{i}`, clip.id, through) }
		end
		pools[name] = pool
		cursor[name] = 1
	end
	for i, clip in EDGE_CLIPS do
		edges[i] = newPlayer(`Sfx_edge_{i}`, clip.id)
	end
end

-- A blade carving the ice ("crrrr"), for edge work: a random clip's scrape, faded out at its end.
function RhythmAudio.playEdge(): ()
	if #edges == 0 then
		return
	end
	local index = math.random(1, #edges)
	playClip(edges[index], EDGE_CLIPS[index], 1, 1)
end

-- Plays an effect, `pitch` times as fast (and high) and `gain` times as loud as usual.
function RhythmAudio.play(name: Effect, pitch: number?, gain: number?): ()
	local pool = pools[name]
	if not pool then
		return
	end
	local index = cursor[name]
	cursor[name] = index % #pool + 1
	local entry = pool[index]
	playClip(entry.player, entry.clip, pitch or 1, gain or 1)
end

-- Lifts the song by `amount` (0 to 1) as a spin winds up; 0 lets it back down.
function RhythmAudio.setSwell(amount: number): ()
	swell = math.clamp(amount, 0, 1)
end

-- One turn of a spin: a scrape, higher and louder the more it has wound up (0 to 1).
function RhythmAudio.playTurn(wound: number): ()
	RhythmAudio.play("spin", 0.95 + 0.5 * wound, 0.7 + 0.5 * wound)
end

-- Cuts off every copy of `name` that is playing.
function RhythmAudio.stop(name: Effect): ()
	for _, entry in pools[name] or {} do
		entry.player:Stop()
	end
end

-- Plays `songId` for a program that starts (chart time 0) at server time `startTime`: the song's
-- section starts then, with the countdown before it as a lead-in. Keeps it in step with the clock.
-- Returns a function that fades it out and cleans up.
function RhythmAudio.playSong(songId: string, startTime: number): () -> ()
	local song = SongCatalog.get(songId)
	if not song then
		return function() end
	end
	local player = newPlayer("Song", song.id)
	player.Volume = 0
	local stopped = false
	swell = 0
	local lift = 0
	-- once the fade-in is over the volume is free to swell
	local fadedIn = false
	-- the drift controller waits until the start has been put in step
	local settled = false

	-- where in the song the program clock is now
	local function songTime(): number
		return song.sectionStart + (workspace:GetServerTimeNow() - startTime) + CONFIG.audioOffset
	end

	task.spawn(function()
		local waited = 0
		while not player.IsReady and waited < 5 and not stopped do
			waited += task.wait()
		end
		if stopped or not player.IsReady then
			return
		end
		-- before the lead-in, wait for it
		while songTime() < 0 and not stopped do
			task.wait()
		end
		if stopped then
			return
		end
		player.TimePosition = songTime()
		player:Play()
		TweenService:Create(player, TweenInfo.new(FADE_IN), { Volume = CONFIG.musicVolume }):Play()
		task.delay(FADE_IN, function()
			fadedIn = true
		end)
		task.wait(SETTLE_TIME)
		if stopped then
			return
		end
		if math.abs(player.TimePosition - songTime()) > START_TOLERANCE then
			player.TimePosition = songTime()
		end
		settled = true
	end)

	local drift = 0
	local connection = RunService.Heartbeat:Connect(function(dt)
		if not player.IsPlaying or not settled then
			return
		end
		if fadedIn then
			lift += (swell - lift) * (1 - math.exp(-SWELL_RATE * dt))
			player.Volume = CONFIG.musicVolume * (1 + SWELL_GAIN * lift)
		end
		-- positive: the song is ahead of the clock
		local now = player.TimePosition - songTime()
		if math.abs(now) > DRIFT_JUMP then
			player.TimePosition = songTime()
			player.PlaybackSpeed = 1
			drift = 0
			return
		end
		drift += (now - drift) * (1 - math.exp(-DRIFT_SMOOTHING * dt))
		local nudge = if math.abs(drift) < DRIFT_IGNORE
			then 0
			else math.clamp(-drift * NUDGE_PER_SECOND, -NUDGE_MAX, NUDGE_MAX)
		player.PlaybackSpeed = 1 + nudge
	end)

	return function()
		if stopped then
			return
		end
		stopped = true
		connection:Disconnect()
		local fade = TweenService:Create(player, TweenInfo.new(FADE_TIME), { Volume = 0 })
		fade:Play()
		fade.Completed:Once(function()
			player:Destroy()
		end)
	end
end

return RhythmAudio
