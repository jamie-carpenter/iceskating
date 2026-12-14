-- Vide port of AutoScaledFrame: lay UI out in offset pixels at a 1500x803 reference screen and
-- let a UIScale fit it to the real viewport.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vide = require(ReplicatedStorage.Packages.Vide)
local ViewportSize = require(script.Parent.ViewportSize)

local create = Vide.create
local derive = Vide.derive

local REFERENCE = Vector2.new(1500, 803)

export type Props = {
	Name: string?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	ZIndex: number?,
	Visible: (boolean | () -> boolean)?,
	ScaleFactor: number?,
	MinScale: number?,
	children: { any }?,
}

return function(props: Props)
	local scale = derive(function()
		local viewport = ViewportSize()
		local fit = math.min(viewport.X / REFERENCE.X, viewport.Y / REFERENCE.Y)
		return math.max(props.MinScale or 0.45, (props.ScaleFactor or 1) * fit)
	end)

	return create("Frame")({
		Name = props.Name or "AutoScaledFrame",
		BackgroundTransparency = 1,
		Size = props.Size,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		ZIndex = props.ZIndex or 1,
		Visible = if props.Visible == nil then true else props.Visible,

		create("UIScale")({ Scale = scale }),
		props.children or {},
	})
end
