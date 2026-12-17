-- The spin minigame's input, through the Input Action System: a Hold action (the mouse button,
-- Space, a gamepad button, or holding a finger on the screen). The context only runs during the
-- local player's spin, at a high priority with Sink so these inputs don't also jump the character
-- or turn the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpinInput = {}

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
context.Name = "SpinContext"
context.Priority = 2000
context.Sink = true
context.Enabled = false

local hold = Instance.new("InputAction")
hold.Name = "Hold"
hold.Type = Enum.InputActionType.Bool
bind(hold, "MouseBinding", Enum.KeyCode.MouseLeftButton)
bind(hold, "KeyBinding", Enum.KeyCode.Space)
bind(hold, "GamepadBinding1", Enum.KeyCode.ButtonA)
bind(hold, "GamepadBinding2", Enum.KeyCode.ButtonR2)
hold.Parent = context

context.Parent = getInputsFolder()

function SpinInput.setEnabled(enabled: boolean): ()
	context.Enabled = enabled
end

function SpinInput.isHeld(): boolean
	return hold:GetState() == true
end

-- Makes holding `button` (a full-screen area) hold the action, for touch. Returns a function that
-- unbinds it.
function SpinInput.bindButton(button: GuiButton): () -> ()
	local binding = Instance.new("InputBinding")
	binding.Name = "TouchBinding"
	binding.UIButton = button
	binding.Parent = hold
	return function()
		binding:Destroy()
	end
end

return SpinInput
