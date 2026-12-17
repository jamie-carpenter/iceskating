-- Candy surface used by every card, button and window (Figma UI kit): a top-to-bottom gradient body
-- with a light border, a darker lip showing under it and a gloss strip across the top.
-- The outer frame is the lip; its bottom padding lets a strip of it show under the body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stitch = require(ReplicatedStorage.Source.Features.App.UI.Components.Stitch)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

type Reactive<T> = T | () -> T

local function read<T>(value: Reactive<T>): T
	return if type(value) == "function" then (value :: () -> T)() else value :: T
end

export type Props = {
	Name: string?,
	Size: Reactive<UDim2>?,
	Position: Reactive<UDim2>?,
	AnchorPoint: Vector2?,
	AutomaticSize: Enum.AutomaticSize?,
	LayoutOrder: Reactive<number>?,
	Visible: Reactive<boolean>?,
	ZIndex: number?,
	-- the candy style; or Color, a base colour to derive one from (default: white candy)
	Style: Reactive<Theme.CandyStyle>?,
	Color: Reactive<Color3>?,
	StrokeThickness: Reactive<number>?,
	CornerRadius: UDim?,
	-- height of the lip (animate it to make buttons press down)
	Shadow: Reactive<number>?,
	Gloss: boolean?,
	-- the dashed stitched edge just inside the border (not on width-hugging panels)
	Stitch: boolean?,
	Padding: number?,
	children: { any }?,
	-- extra children of the body outside the padded content (badges, title tabs)
	overlay: { any }?,
}

return function(props: Props)
	local corner = props.CornerRadius or Theme.radius.card
	local automatic = props.AutomaticSize or Enum.AutomaticSize.None
	local autoX = automatic == Enum.AutomaticSize.X or automatic == Enum.AutomaticSize.XY
	local autoY = automatic == Enum.AutomaticSize.Y or automatic == Enum.AutomaticSize.XY
	local padding = UDim.new(0, props.Padding or 0)
	local shadow = props.Shadow or Theme.shadow

	local style = function(): Theme.CandyStyle
		if props.Style then
			return read(props.Style)
		elseif props.Color then
			return Theme.candyFrom(read(props.Color))
		end
		return Theme.candy.white
	end

	return create("Frame")({
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.new(),
		AutomaticSize = automatic,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		Visible = if props.Visible == nil then true else props.Visible,
		ZIndex = props.ZIndex or 1,
		BackgroundColor3 = function()
			return style().lip
		end,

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
			BackgroundColor3 = Theme.colors.white,

			create("UICorner")({ CornerRadius = corner }),
			create("UIGradient")({
				Rotation = 90,
				Color = function()
					local s = style()
					return ColorSequence.new(s.top, s.bottom)
				end,
			}),
			create("UIStroke")({
				Color = function()
					return style().border
				end,
				Thickness = props.StrokeThickness or Theme.stroke,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),

			-- gloss: a soft white strip across the top (needs a known width to size against)
			if props.Gloss ~= false and not autoX
				then create("Frame")({
					Name = "Gloss",
					BackgroundColor3 = Theme.colors.white,
					BackgroundTransparency = 0.55,
					Position = UDim2.new(0.07, 0, 0, 4),
					Size = UDim2.new(0.86, 0, 0, 12),
					ZIndex = 0,
					create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				})
				else nil,
			if props.Stitch and not autoX then Stitch({ corner = corner, ZIndex = 0 }) else nil,

			create("Frame")({
				Name = "Content",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(if autoX then 0 else 1, if autoY then 0 else 1),
				AutomaticSize = automatic,
				ZIndex = 1,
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
			props.overlay or {},
		}),
	})
end
