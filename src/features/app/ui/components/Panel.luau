-- Cream card with a chunky ink outline and a hard drop shadow (Figma: Panel / PhaseBanner / StatPill).
-- The outer frame is the shadow; its bottom padding lets a strip of it show under the body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

type Reactive<T> = T | () -> T

export type Props = {
	Name: string?,
	Size: Reactive<UDim2>?,
	Position: Reactive<UDim2>?,
	AnchorPoint: Vector2?,
	AutomaticSize: Enum.AutomaticSize?,
	LayoutOrder: Reactive<number>?,
	Visible: Reactive<boolean>?,
	ZIndex: number?,
	Color: Reactive<Color3>?,
	StrokeColor: Reactive<Color3>?,
	StrokeThickness: Reactive<number>?,
	CornerRadius: UDim?,
	Shadow: Reactive<number>?,
	Padding: number?,
	children: { any }?,
}

return function(props: Props)
	local corner = props.CornerRadius or Theme.radius.card
	local automatic = props.AutomaticSize or Enum.AutomaticSize.None
	local autoX = automatic == Enum.AutomaticSize.X or automatic == Enum.AutomaticSize.XY
	local autoY = automatic == Enum.AutomaticSize.Y or automatic == Enum.AutomaticSize.XY
	local padding = UDim.new(0, props.Padding or 0)
	local shadow = props.Shadow or Theme.shadow

	return create("Frame")({
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.new(),
		AutomaticSize = automatic,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		Visible = if props.Visible == nil then true else props.Visible,
		ZIndex = props.ZIndex or 1,
		BackgroundColor3 = Theme.colors.ink,

		create("UICorner")({ CornerRadius = corner }),
		create("UIPadding")({
			PaddingBottom = if type(shadow) == "function" then function()
				return UDim.new(0, shadow())
			end else UDim.new(0, shadow),
		}),

		create("Frame")({
			Name = "Body",
			Size = UDim2.fromScale(if autoX then 0 else 1, if autoY then 0 else 1),
			AutomaticSize = automatic,
			BackgroundColor3 = props.Color or Theme.colors.cream,

			create("UICorner")({ CornerRadius = corner }),
			create("UIStroke")({
				Color = props.StrokeColor or Theme.colors.ink,
				Thickness = props.StrokeThickness or Theme.stroke,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			if props.Padding
				then create("UIPadding")({
					PaddingTop = padding,
					PaddingBottom = padding,
					PaddingLeft = padding,
					PaddingRight = padding,
				})
				else nil,
			props.children or {},
		}),
	})
end
