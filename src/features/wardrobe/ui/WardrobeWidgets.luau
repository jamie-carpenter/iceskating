-- Building blocks shared by the station windows (Figma "Station Windows"): the side-docked candy
-- panel with its title tab, titled sections and selectable chips.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local Panel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

type Children = { any }
type Reactive<T> = T | () -> T

local WardrobeWidgets = {}

-- docked to the side so the skater stays in view while trying things on
WardrobeWidgets.PANEL_WIDTH = 480
-- the pink frame around the cream inner panel, and the inner panel's own padding
WardrobeWidgets.FRAME = 14
WardrobeWidgets.PADDING = 22
WardrobeWidgets.CONTENT_WIDTH = WardrobeWidgets.PANEL_WIDTH - 2 * WardrobeWidgets.FRAME - 2 * WardrobeWidgets.PADDING
WardrobeWidgets.ROW_GAP = 10
WardrobeWidgets.SWATCH_SIZE = 56

-- Text on a chip: white with a pink outline when selected, plum otherwise.
function WardrobeWidgets.chipText(selected: () -> boolean): (() -> Color3, () -> Color3?)
	return function()
		return if selected() then Theme.candy.pink.text else Theme.candy.white.text
	end, function()
		return if selected() then Theme.candy.pink.textStroke else nil
	end
end

-- A selectable candy tile: pink when selected, white otherwise. With `color` it is a colour
-- swatch instead: that colour inside a white rim that turns gold when selected.
function WardrobeWidgets.Chip(props: {
	size: Vector2,
	color: Reactive<Color3>?,
	selected: () -> boolean,
	onActivated: () -> (),
	LayoutOrder: number?,
	children: Children?,
})
	local swatch = props.color ~= nil
	return create("Frame")({
		Name = "Chip",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(props.size.X, props.size.Y),
		LayoutOrder = props.LayoutOrder or 0,

		Panel({
			Size = UDim2.fromScale(1, 1),
			CornerRadius = UDim.new(0, if swatch then 16 else 18),
			Shadow = 4,
			Gloss = not swatch,
			Stitch = not swatch,
			Style = function()
				if props.selected() then
					return if swatch then Theme.candy.gold else Theme.candy.pink
				end
				return Theme.candy.white
			end,
			children = {
				if swatch
					then create("Frame")({
						Name = "Color",
						Position = UDim2.fromOffset(6, 6),
						Size = UDim2.new(1, -12, 1, -12),
						BackgroundColor3 = props.color,
						create("UICorner")({ CornerRadius = UDim.new(0, 11) }),
						create("UIGradient")({
							Rotation = 90,
							Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(225, 225, 225)),
						}),
					})
					else nil,
				props.children or {},
			},
		}),

		create("TextButton")({
			Name = "Hitbox",
			BackgroundTransparency = 1,
			Text = "",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			Activated = props.onActivated,
		}),
	})
end

-- A chip with a centered word on it.
function WardrobeWidgets.TextChip(props: {
	text: Reactive<string>,
	size: Vector2,
	textSize: number?,
	selected: () -> boolean,
	onActivated: () -> (),
	LayoutOrder: number?,
})
	local color, stroke = WardrobeWidgets.chipText(props.selected)
	return WardrobeWidgets.Chip({
		size = props.size,
		selected = props.selected,
		onActivated = props.onActivated,
		LayoutOrder = props.LayoutOrder,
		children = {
			Label({
				Text = props.text,
				TextSize = props.textSize or 22,
				Color = color,
				StrokeColor = stroke,
				StrokeThickness = 3,
				Size = UDim2.fromScale(1, 1),
			}),
		},
	})
end

-- A chip with a colour dot and a name, for preset styles and looks.
function WardrobeWidgets.PresetChip(props: {
	name: Reactive<string>,
	color: Reactive<Color3>,
	selected: () -> boolean,
	onActivated: () -> (),
	LayoutOrder: number?,
})
	local color, stroke = WardrobeWidgets.chipText(props.selected)
	return WardrobeWidgets.Chip({
		size = Vector2.new((WardrobeWidgets.CONTENT_WIDTH - WardrobeWidgets.ROW_GAP) / 2, 56),
		selected = props.selected,
		onActivated = props.onActivated,
		LayoutOrder = props.LayoutOrder,
		children = {
			create("Frame")({
				Name = "Dot",
				Size = UDim2.fromOffset(32, 32),
				Position = UDim2.new(0, 12, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = props.color,
				create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				create("UIStroke")({ Color = Theme.colors.white, Thickness = 3 }),
			}),
			Label({
				Text = props.name,
				TextSize = 21,
				Color = color,
				StrokeColor = stroke,
				StrokeThickness = 3,
				Size = UDim2.new(1, -60, 1, 0),
				Position = UDim2.fromOffset(54, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		},
	})
end

-- A titled, wrapping row of chips.
function WardrobeWidgets.Section(props: {
	title: string,
	LayoutOrder: number,
	Visible: Reactive<boolean>?,
	children: Children,
})
	return create("Frame")({
		Name = props.title,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
		Visible = if props.Visible == nil then true else props.Visible,

		create("UIListLayout")({
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		Label({
			Text = string.upper(props.title),
			Font = Theme.fonts.body,
			TextSize = 17,
			Color = Theme.colors.inkSoft,
			LayoutOrder = 0,
		}),
		WardrobeWidgets.Row({ LayoutOrder = 1, children = props.children }),
	})
end

-- A full-width, wrapping horizontal row.
function WardrobeWidgets.Row(props: {
	LayoutOrder: number?,
	gap: number?,
	center: boolean?,
	Visible: Reactive<boolean>?,
	children: Children,
})
	return create("Frame")({
		Name = "Row",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder or 0,
		Visible = if props.Visible == nil then true else props.Visible,

		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = if props.center then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left,
			Wraps = true,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, props.gap or WardrobeWidgets.ROW_GAP),
		}),
		props.children,
	})
end

-- The side-docked window: a thick pink candy frame around a cream panel holding a vertical stack
-- of `children`, with the title on a pink tab overlapping the top edge.
function WardrobeWidgets.SidePanel(props: {
	Name: string,
	title: Reactive<string>,
	children: Children,
})
	local width = WardrobeWidgets.PANEL_WIDTH
	local title = Panel({
		Name = "TitleTab",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 58),
		Position = UDim2.new(0.5, 0, 0, -34),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 3,
		Style = Theme.candy.pink,
		CornerRadius = UDim.new(0, 22),
		Shadow = 5,
		children = {
			create("UIPadding")({ PaddingLeft = UDim.new(0, 34), PaddingRight = UDim.new(0, 34) }),
			Label({
				Text = props.title,
				TextSize = 36,
				Color = Theme.candy.pink.text,
				StrokeColor = Theme.candy.pink.textStroke,
				StrokeThickness = 4,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
			}),
		},
		-- snowflake badge sitting on top of the tab
		overlay = {
			Icon({
				icon = "snowflake",
				size = 46,
				Position = UDim2.new(0.5, 0, 0, -30),
				AnchorPoint = Vector2.new(0.5, 0),
			}),
		},
	})

	return AutoScaledFrame({
		Name = props.Name,
		Size = UDim2.fromOffset(width, 0),
		Position = UDim2.new(1, -24, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		children = {
			Panel({
				Size = UDim2.fromOffset(width, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Position = UDim2.fromScale(1, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				Style = Theme.candy.frame,
				CornerRadius = UDim.new(0, 40),
				Shadow = 10,
				StrokeThickness = 4,
				Stitch = true,
				Padding = WardrobeWidgets.FRAME,
				children = {
					Panel({
						Name = "Inner",
						Size = UDim2.fromScale(1, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						Style = Theme.candy.cream,
						CornerRadius = UDim.new(0, 28),
						Shadow = 0,
						Gloss = false,
						StrokeThickness = 0,
						Padding = WardrobeWidgets.PADDING,
						children = {
							create("UIListLayout")({
								SortOrder = Enum.SortOrder.LayoutOrder,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								Padding = UDim.new(0, 16),
							}),
							-- room under the overlapping title tab
							create("Frame")({
								Name = "TitleSpace",
								BackgroundTransparency = 1,
								Size = UDim2.fromOffset(0, 16),
								LayoutOrder = -1,
							}),
							props.children,
						},
					}),
				},
				overlay = { title },
			}),
		},
	})
end

return WardrobeWidgets
