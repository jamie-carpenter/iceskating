local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

type Reactive<T> = T | () -> T

export type Props = {
	Name: string?,
	Text: Reactive<string>,
	TextSize: Reactive<number>?,
	Font: Font?,
	Color: Reactive<Color3>?,
	-- text outline; a reactive colour can be nil to hide it
	StrokeColor: (Color3 | () -> Color3?)?,
	StrokeThickness: number?,
	Size: UDim2?,
	AutomaticSize: Enum.AutomaticSize?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	TextXAlignment: Enum.TextXAlignment?,
	TextWrapped: boolean?,
	RichText: boolean?,
	Visible: Reactive<boolean>?,
	TextTransparency: Reactive<number>?,
	ZIndex: number?,
}

return function(props: Props)
	return create("TextLabel")({
		Name = props.Name or "Label",
		BackgroundTransparency = 1,
		FontFace = props.Font or Theme.fonts.display,
		Text = props.Text,
		TextSize = props.TextSize or 24,
		TextColor3 = props.Color or Theme.colors.ink,
		TextTransparency = props.TextTransparency or 0,
		Size = props.Size or UDim2.new(),
		AutomaticSize = props.AutomaticSize or (if props.Size then Enum.AutomaticSize.None else Enum.AutomaticSize.XY),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center,
		TextWrapped = props.TextWrapped or false,
		RichText = props.RichText or false,
		Visible = if props.Visible == nil then true else props.Visible,

		if props.StrokeColor
			then create("UIStroke")({
				Color = function()
					local stroke = props.StrokeColor
					local color = if type(stroke) == "function" then stroke() else stroke
					return color or Color3.new(1, 1, 1)
				end,
				Transparency = function()
					local stroke = props.StrokeColor
					return if type(stroke) == "function" and stroke() == nil then 1 else 0
				end,
				Thickness = props.StrokeThickness or 3,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
				LineJoinMode = Enum.LineJoinMode.Round,
			})
			else nil,
	})
end
