-- Currency counter (Figma "Currency Pill"): a white candy pill with an oversized icon breaking out
-- of its left end and the amount in pink.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local Panel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

local HEIGHT = 50
local ICON = 66

export type Props = {
	icon: string,
	amount: string | () -> string,
	width: number?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
}

return function(props: Props)
	local width = props.width or 190
	return create("Frame")({
		Name = "CurrencyPill",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, HEIGHT + 5),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,

		Panel({
			Size = UDim2.fromScale(1, 1),
			CornerRadius = Theme.radius.pill,
			Shadow = 5,
			Style = Theme.candy.white,
			children = {
				Label({
					Text = props.amount,
					TextSize = 28,
					Color = Theme.colors.pinkText,
					TextXAlignment = Enum.TextXAlignment.Right,
					Size = UDim2.new(1, -20, 1, 0),
				}),
			},
		}),
		-- the icon pops out past the pill's left end
		Icon({
			icon = props.icon,
			size = ICON,
			Position = UDim2.new(0, -ICON / 3, 0.5, -3),
			AnchorPoint = Vector2.new(0, 0.5),
		}),
	})
end
