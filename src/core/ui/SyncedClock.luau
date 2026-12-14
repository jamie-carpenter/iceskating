-- Server-synchronised time as a Vide source, updated every frame so countdowns (and their tick
-- sounds) change exactly on the second. Derived values only propagate when they actually change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Vide = require(ReplicatedStorage.Packages.Vide)

local now = Vide.source(workspace:GetServerTimeNow())

RunService.Heartbeat:Connect(function()
	now(workspace:GetServerTimeNow())
end)

return now
