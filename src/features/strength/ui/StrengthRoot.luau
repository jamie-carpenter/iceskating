-- Strength gym UI: the training window for the clicked equipment. Every click on the Lift button,
-- or anywhere else on the screen, is a rep.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CandyPanel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local StrengthCatalog = require(ReplicatedStorage.Source.Features.Strength.StrengthCatalog)
local StrengthServiceClient = require(ReplicatedStorage.Source.Features.Strength.StrengthServiceClient)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeWidgets = require(ReplicatedStorage.Source.Features.Wardrobe.UI.WardrobeWidgets)

local create = Vide.create
local show = Vide.show
local spring = Vide.spring

local Row = WardrobeWidgets.Row

local CONTENT_WIDTH = WardrobeWidgets.CONTENT_WIDTH
local FLOAT_TIME = 0.7

local strength = StrengthServiceClient

-- An invisible button under all other UI: clicking anywhere else on the screen calls `onClick`.
local function ClickAnywhere(onClick: () -> ())
	return create("TextButton")({
		Name = "ClickAnywhere",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Activated = onClick,
	})
end

-- A "+N" that rises out of `parent` at a random spot and fades.
local function floatText(parent: GuiObject, text: string)
	local x = 0.2 + math.random() * 0.6
	local label = Instance.new("TextLabel")
	label.Name = "Floater"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(120, 40)
	label.Position = UDim2.fromScale(x, 0.55)
	label.Rotation = math.random(-12, 12)
	label.FontFace = Theme.fonts.display
	label.Text = text
	label.TextSize = 34
	label.TextColor3 = Theme.colors.white
	label.ZIndex = 5
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.candy.pink.textStroke :: Color3
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = parent

	local info = TweenInfo.new(FLOAT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(label, info, { Position = UDim2.fromScale(x, -0.1), TextTransparency = 1 }):Play()
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	task.delay(FLOAT_TIME, function()
		label:Destroy()
	end)
end

-- Pops a UIScale up and lets it settle back.
local function bump(scale: UIScale)
	scale.Scale = 1.12
	TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

-- A candy progress bar filled to `progress` (0..1).
local function ProgressBar(props: { progress: () -> number, LayoutOrder: number? })
	local fill = spring(props.progress, 0.2)
	return create("Frame")({
		Name = "ProgressBar",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundColor3 = Theme.candy.white.lip,
		LayoutOrder = props.LayoutOrder or 0,
		create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
		create("Frame")({
			Name = "Fill",
			BackgroundColor3 = Theme.colors.white,
			Size = function()
				return UDim2.fromScale(math.clamp(fill(), 0, 1), 1)
			end,
			Visible = function()
				return fill() > 0.01
			end,
			create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			create("UIGradient")({
				Rotation = 90,
				Color = ColorSequence.new(Theme.candy.pink.top, Theme.candy.pink.bottom),
			}),
		}),
	})
end

-- The big strength number in a white card, with a "+N" floating out of it on every rep.
local function StrengthCard(LayoutOrder: number)
	local scale = create("UIScale")({})
	local card = CandyPanel({
		Name = "StrengthCard",
		Size = UDim2.fromOffset(CONTENT_WIDTH, 118),
		LayoutOrder = LayoutOrder,
		Style = Theme.candy.white,
		CornerRadius = UDim.new(0, 26),
		Shadow = 5,
		Stitch = true,
		children = {
			Label({
				Text = "STRENGTH",
				Font = Theme.fonts.body,
				TextSize = 17,
				Color = Theme.colors.inkSoft,
				Size = UDim2.new(1, 0, 0, 22),
				Position = UDim2.fromOffset(0, 14),
			}),
			create("Frame")({
				Name = "Number",
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 64),
				Position = UDim2.fromOffset(0, 38),
				scale,
				Label({
					Text = function()
						return tostring(strength.strength())
					end,
					TextSize = 60,
					Color = Theme.colors.pinkText,
					Size = UDim2.fromScale(1, 1),
				}),
			}),
		},
	})
	return card, scale
end

local function TrainingPanel()
	local equipment = function()
		return strength.equipmentOf(strength.equipment())
	end
	local unlocked = function()
		local e = equipment()
		return e ~= nil and strength.strength() >= e.required
	end
	local nextUp = function()
		return StrengthCatalog.nextEquipment(strength.strength())
	end

	local card, scale = StrengthCard(1)
	local function lift()
		local gain = strength:rep()
		if gain then
			floatText(card, `+{gain}`)
			bump(scale)
		end
	end

	return create("Frame")({
		Name = "StrengthTraining",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),

		ClickAnywhere(lift),
		WardrobeWidgets.SidePanel({
			Name = "Training",
			title = function()
				local e = equipment()
				return if e then e.name else "Training"
			end,
			children = {
				card,

				-- what a rep gives, or what it takes to use this equipment
				create("Frame")({
					Name = "Status",
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(CONTENT_WIDTH, 34),
					LayoutOrder = 2,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 6),
					}),
					Icon({
						icon = "lock",
						size = 30,
						Visible = function()
							return not unlocked()
						end,
					}),
					Label({
						Text = function()
							local e = equipment()
							if not e then
								return ""
							end
							return if unlocked() then `+{e.gain} strength per rep` else `Needs {e.required} strength`
						end,
						TextSize = 24,
					}),
				}),

				-- progress toward the next piece of equipment
				create("Frame")({
					Name = "Next",
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(CONTENT_WIDTH, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					LayoutOrder = 3,
					Visible = function()
						return nextUp() ~= nil
					end,
					create("UIListLayout")({
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 6),
					}),
					Label({
						Text = function()
							local n = nextUp()
							return if n then `{n.name} unlocks at {n.required}` else ""
						end,
						Font = Theme.fonts.bodyBold,
						TextSize = 17,
						Color = Theme.colors.inkSoft,
						Size = UDim2.new(1, 0, 0, 22),
						LayoutOrder = 1,
					}),
					ProgressBar({
						LayoutOrder = 2,
						progress = function()
							local n = nextUp()
							return if n then strength.strength() / n.required else 1
						end,
					}),
				}),

				Row({
					LayoutOrder = 4,
					center = true,
					children = {
						PillButton({
							text = "Lift!",
							style = Theme.candy.pink,
							width = 200,
							LayoutOrder = 1,
							Visible = unlocked,
							onActivated = lift,
						}),
						PillButton({
							text = "Done",
							style = Theme.candy.ice,
							width = 150,
							LayoutOrder = 2,
							onActivated = function()
								strength:closeEquipment()
							end,
						}),
					},
				}),
				Label({
					Text = "Tip: click anywhere to lift",
					Font = Theme.fonts.bodyBold,
					TextSize = 16,
					Color = Theme.colors.inkSoft,
					LayoutOrder = 5,
					Visible = unlocked,
				}),
			},
		}),
	})
end

return function()
	return show(function()
		return strength.equipment() ~= nil
	end, TrainingPanel)
end
