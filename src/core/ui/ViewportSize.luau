local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vide = require(ReplicatedStorage.Packages.Vide)

local size = Vide.source(Vector2.new(1500, 803))
local connection: RBXScriptConnection?

local function track(camera: Camera?)
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if not camera then
		return
	end
	size(camera.ViewportSize)
	connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		size(camera.ViewportSize)
	end)
end

track(workspace.CurrentCamera)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	track(workspace.CurrentCamera)
end)

return size
