-- Compact pill button for panel cards (prices, Equip, Free!): optional icon plus a word or two.
-- Sinks into its shadow when pressed; greys out when disabled.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local Panel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create
local source = Vide.source
local spring = Vide.spring

type Reactive<T> = T | () -> T

local function read<T>(value: Reactive<T>): T
	return if type(value) == "function" then (value :: () -> T)() else value :: T
end

export type Props = {
	text: Reactive<string>,
	icon: Reactive<string?>?,
	color: Reactive<Color3>?,
	textColor: Reactive<Color3>?,
	width: number,
	height: number?,
	textSize: number?,
	enabled: (() -> boolean)?,
	onActivated: () -> (),
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	Visible: Reactive<boolean>?,
}

return function(props: Props)
	local height = props.height or 40
	local pressed = source(false)
	local enabled = props.enabled or function()
		return true
	end
	local shadow = spring(function()
		return if pressed() or not enabled() then 1 else 4
	end, 0.1)

	return create("Frame")({
		Name = "SmallButton",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(props.width, height + 4),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Visible = if props.Visible == nil then true else props.Visible,

		Panel({
			Size = function()
				return UDim2.fromOffset(props.width, height + shadow())
			end,
			Position = function()
				return UDim2.fromOffset(0, 4 - shadow())
			end,
			CornerRadius = Theme.radius.pill,
			StrokeThickness = 3,
			Shadow = function()
				return math.round(shadow())
			end,
			Color = function()
				return if enabled() then read(props.color or Theme.colors.gold) else Color3.fromHex("EADCCB")
			end,
			children = {
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				}),
				Icon({
					icon = function()
						return if props.icon then read(props.icon) or "" else ""
					end,
					size = math.floor(height * 0.62),
					LayoutOrder = 1,
					Visible = function()
						return props.icon ~= nil and read(props.icon) ~= nil
					end,
				}),
				Label({
					Text = props.text,
					TextSize = props.textSize or 22,
					Color = function()
						return if enabled() then read(props.textColor or Theme.colors.ink) else Theme.colors.inkSoft
					end,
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
				if enabled() then
					props.onActivated()
				end
			end,
		}),
	})
end
