-- The spin minigame's rules. Spin speed runs from 0 to 1: holding the button speeds it up, letting
-- go slows it down. A gold zone drifts along the gauge and narrows as the spin goes on; rotations
-- only count while the speed is inside it. Outside it the skater wobbles, and a full wobble ends
-- the spin: a fall if they were too fast, a stall if too slow. Otherwise the spin ends cleanly just
-- before its length is up (GameConfig.spin.length at the spin studio), leaving time for a pose.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)

local CONFIG = GameConfig.spin

-- the zone holds still at the middle for this long, then drifts more and more
local SETTLE_TIME = 2

export type Outcome = "Clean" | "Fall" | "Stall"

export type State = {
	-- seconds into the spin
	t: number,
	speed: number,
	-- 0 (steady) to 1 (the spin ends)
	wobble: number,
	-- rotations done inside the zone
	rotations: number,
	-- seconds it turns for if nothing goes wrong
	length: number,
	-- the zone's width at the end and its drift speed (cycles a second), from the spin's difficulty
	zoneEnd: number,
	drift: number,
	-- seeds where the zone's drift starts
	phase: number,
	-- set once the spin is over
	outcome: Outcome?,
}

local SpinGauge = {}

-- A spin lasting `length` seconds, pose included (default GameConfig.spin.length), of a spin trick of
-- `difficulty` (default 1); `seed` sets how the zone drifts.
function SpinGauge.new(seed: number, length: number?, difficulty: number?): State
	local harder = (difficulty or 1) - 1
	return {
		t = 0,
		length = (length or CONFIG.length) - CONFIG.poseTime,
		zoneEnd = math.max(CONFIG.zoneEnd - CONFIG.zoneEndPerDifficulty * harder, CONFIG.zoneEndMin),
		drift = CONFIG.drift * (1 + CONFIG.driftPerDifficulty * harder),
		-- the middle of the zone, where it holds still at first
		speed = (CONFIG.zoneMin + CONFIG.zoneMax) / 2,
		wobble = 0,
		rotations = 0,
		phase = Random.new(seed):NextNumber(0, 2 * math.pi),
		outcome = nil,
	}
end

-- The zone's low and high edge at the state's time.
function SpinGauge.zone(state: State): (number, number)
	local t = state.t
	local progress = math.clamp(t / state.length, 0, 1)
	local width = CONFIG.zoneStart + (state.zoneEnd - CONFIG.zoneStart) * progress
	local middle = (CONFIG.zoneMin + CONFIG.zoneMax) / 2
	local reach = (CONFIG.zoneMax - CONFIG.zoneMin) / 2 * math.clamp(t / SETTLE_TIME, 0, 1)
	-- two waves at different speeds, so the drift doesn't look like a plain back-and-forth
	local wave = 0.7 * math.sin(2 * math.pi * state.drift * t + state.phase)
		+ 0.3 * math.sin(2 * math.pi * state.drift * 2.3 * t + state.phase * 1.7)
	local center = middle + reach * wave
	return center - width / 2, center + width / 2
end

function SpinGauge.inZone(state: State): boolean
	local low, high = SpinGauge.zone(state)
	return state.speed >= low and state.speed <= high
end

-- Rotations per second at the current speed.
function SpinGauge.rotationRate(state: State): number
	return state.speed * CONFIG.maxRotationsPerSecond
end

-- Moves the spin on by `dt` seconds with the button `held` or not.
function SpinGauge.step(state: State, dt: number, held: boolean): ()
	if state.outcome then
		return
	end
	state.t += dt
	local change = if held then CONFIG.accel else -CONFIG.decel
	state.speed = math.clamp(state.speed + change * dt, 0, 1)

	if SpinGauge.inZone(state) then
		state.rotations += SpinGauge.rotationRate(state) * dt
		state.wobble = math.max(0, state.wobble - dt / CONFIG.wobbleTime)
	else
		state.wobble += dt / CONFIG.wobbleTime
		if state.wobble >= 1 then
			state.wobble = 1
			local _, high = SpinGauge.zone(state)
			state.outcome = if state.speed > high then "Fall" else "Stall"
			return
		end
	end
	if state.t >= state.length then
		state.outcome = "Clean"
	end
end

-- The most rotations a spin can earn in `seconds`.
function SpinGauge.mostRotations(seconds: number): number
	return seconds * CONFIG.maxRotationsPerSecond
end

-- Spins skill earned for `rotations` of a spin trick of `difficulty`: harder spins train faster.
function SpinGauge.skillFor(rotations: number, difficulty: number): number
	return math.floor(rotations) * CONFIG.skillPerRotation * difficulty
end

return SpinGauge
