-- Icon from the Figma icon set (exported at 256px), by name or a reactive name.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

export type Props = {
	Name: string?,
	icon: string | () -> string,
	size: number,
	LayoutOrder: number?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Visible: (boolean | () -> boolean)?,
	ImageTransparency: (number | () -> number)?,
}

return function(props: Props)
	local icon = props.icon
	return create("ImageLabel")({
		Name = props.Name or "Icon",
		BackgroundTransparency = 1,
		Image = if type(icon) == "function" then function()
			return Theme.icons[icon()] or ""
		end else Theme.icons[icon],
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(props.size, props.size),
		LayoutOrder = props.LayoutOrder or 0,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		Visible = if props.Visible == nil then true else props.Visible,
		ImageTransparency = props.ImageTransparency or 0,
	})
end
