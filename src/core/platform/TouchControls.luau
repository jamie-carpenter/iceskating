-- Hides Roblox's on-screen joystick and jump button on touch devices while something else needs the
-- whole screen. Each thing hides them under its own name; they come back once nothing does.
local GuiService = game:GetService("GuiService")

local TouchControls = {}

local hiding: { [string]: boolean } = {}

function TouchControls.setHidden(name: string, hidden: boolean): ()
	hiding[name] = if hidden then true else nil
	GuiService.TouchControlsEnabled = next(hiding) == nil
end

return TouchControls
