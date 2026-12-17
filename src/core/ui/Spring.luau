-- A number that moves like it's on a spring: it chases its target, overshoots and settles. Step it
-- once a frame; kick it to make it jump.
local STEP = 1 / 240

export type Spring = {
	value: number,
	velocity: number,
	target: number,
	-- bounces a second, and how soon they die out (1 never overshoots; lower is bouncier)
	frequency: number,
	damping: number,
	step: (self: Spring, dt: number) -> number,
	kick: (self: Spring, velocity: number) -> (),
	snap: (self: Spring, value: number) -> (),
}

local Spring = {}
Spring.__index = Spring

function Spring.new(value: number, frequency: number, damping: number): Spring
	return setmetatable({
		value = value,
		velocity = 0,
		target = value,
		frequency = frequency,
		damping = damping,
	}, Spring) :: any
end

-- Moves it on by `dt` seconds and returns where it is.
function Spring.step(self: Spring, dt: number): number
	local omega = 2 * math.pi * self.frequency
	local left = math.min(dt, 0.1)
	while left > 0 do
		local h = math.min(left, STEP)
		local pull = omega * omega * (self.target - self.value) - 2 * self.damping * omega * self.velocity
		self.velocity += pull * h
		self.value += self.velocity * h
		left -= h
	end
	return self.value
end

-- Adds `velocity` (units a second), without moving the target.
function Spring.kick(self: Spring, velocity: number): ()
	self.velocity += velocity
end

-- Puts it at `value`, at rest there.
function Spring.snap(self: Spring, value: number): ()
	self.value, self.target, self.velocity = value, value, 0
end

return Spring
