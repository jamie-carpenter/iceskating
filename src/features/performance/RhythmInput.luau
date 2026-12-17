-- The rhythm game's input, through the Input Action System: a Hit action (click, Z, X, a gamepad
-- button, or a tap on the play area) and an Aim action (the mouse or touch position). The context
-- only runs during the local player's own routine, at a high priority with Sink so these inputs
-- don't also move the character or the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local RhythmInput = {}

local function getInputsFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild("Inputs")
	if folder and folder:IsA("Folder") then
		return folder
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "Inputs"
	newFolder.Parent = ReplicatedStorage
	return newFolder
end

local function bind(action: InputAction, name: string, keyCode: Enum.KeyCode)
	local binding = Instance.new("InputBinding")
	binding.Name = name
	binding.KeyCode = keyCode
	binding.Parent = action
end

local context = Instance.new("InputContext")
context.Name = "RhythmContext"
context.Priority = 2000
context.Sink = true
context.Enabled = false

local hit = Instance.new("InputAction")
hit.Name = "Hit"
hit.Type = Enum.InputActionType.Bool
bind(hit, "MouseBinding", Enum.KeyCode.MouseLeftButton)
bind(hit, "KeyBinding1", Enum.KeyCode.Z)
bind(hit, "KeyBinding2", Enum.KeyCode.X)
bind(hit, "GamepadBinding1", Enum.KeyCode.ButtonA)
bind(hit, "GamepadBinding2", Enum.KeyCode.ButtonR2)
hit.Parent = context

local aim = Instance.new("InputAction")
aim.Name = "Aim"
aim.Type = Enum.InputActionType.ViewportPosition
bind(aim, "MouseBinding", Enum.KeyCode.MousePosition)
bind(aim, "TouchBinding", Enum.KeyCode.TouchPosition)
aim.Parent = context

context.Parent = getInputsFolder()

function RhythmInput.setEnabled(enabled: boolean): ()
	context.Enabled = enabled
end

-- Fires when Hit is pressed by any device.
RhythmInput.pressed = hit.Pressed

function RhythmInput.isHeld(): boolean
	return hit:GetState() == true
end

-- The pointer's viewport position (same space as AbsolutePosition in an IgnoreGuiInset ScreenGui).
function RhythmInput.pointer(): Vector2
	local state = aim:GetState()
	return if typeof(state) == "Vector2" then state else UserInputService:GetMouseLocation()
end

-- A gamepad has no pointer, and a small finger on a tablet lands anywhere near what it meant to
-- press, so their hits count wherever the target is.
function RhythmInput.aimless(): boolean
	local using = UserInputService.PreferredInput
	return using == Enum.PreferredInput.Gamepad or using == Enum.PreferredInput.Touch
end

-- Makes taps on `button` (the play area) press Hit, for touch. Returns a function that unbinds it.
function RhythmInput.bindButton(button: GuiButton): () -> ()
	local binding = Instance.new("InputBinding")
	binding.Name = "TouchBinding"
	binding.UIButton = button
	binding.Parent = hit
	return function()
		binding:Destroy()
	end
end

return RhythmInput
