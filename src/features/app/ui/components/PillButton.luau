-- Candy pill button (Figma "Pill Button"): optional icon plus a label, a stitched edge, and it
-- sinks into its lip when pressed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local Panel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create
local source = Vide.source
local spring = Vide.spring

local HEIGHT = 52
local SHADOW_UP, SHADOW_DOWN = 6, 2

export type Props = {
	text: string | () -> string,
	-- icon name from Theme.icons, shown before the label
	icon: string?,
	-- candy style (default white); or color, a base colour to derive one from
	style: Theme.CandyStyle?,
	color: Color3?,
	width: number?,
	onActivated: () -> (),
	LayoutOrder: number?,
	Visible: (boolean | () -> boolean)?,
}

return function(props: Props)
	local pressed = source(false)
	local width = props.width or 180
	local style = props.style or (if props.color then Theme.candyFrom(props.color) else Theme.candy.white)
	local shadow = spring(function()
		return if pressed() then SHADOW_DOWN else SHADOW_UP
	end, 0.1)

	return create("Frame")({
		Name = "PillButton",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, HEIGHT + SHADOW_UP),
		LayoutOrder = props.LayoutOrder or 0,
		Visible = if props.Visible == nil then true else props.Visible,

		Panel({
			Size = function()
				return UDim2.fromOffset(width, HEIGHT + shadow())
			end,
			Position = function()
				return UDim2.fromOffset(0, SHADOW_UP - shadow())
			end,
			CornerRadius = Theme.radius.pill,
			Shadow = function()
				return math.round(shadow())
			end,
			Style = style,
			Stitch = true,
			children = {
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 8),
				}),
				if props.icon then Icon({ icon = props.icon, size = 36, LayoutOrder = 1 }) else nil,
				Label({
					Text = props.text,
					TextSize = 26,
					Color = style.text,
					StrokeColor = style.textStroke,
					StrokeThickness = 3,
					LayoutOrder = 2,
				}),
			},
		}),

		create("TextButton")({
			Name = "Hitbox",
			BackgroundTransparency = 1,
			Text = "",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			MouseButton1Down = function()
				pressed(true)
			end,
			MouseButton1Up = function()
				pressed(false)
			end,
			MouseLeave = function()
				pressed(false)
			end,
			Activated = function()
				props.onActivated()
			end,
		}),
	})
end
