-- Competition readiness at the top of the screen: one bar each for jumps, spins and strength,
-- filling toward what the skater's coach sets for their competition (CoachCatalog) as they
-- trains. Hidden while a routine is on the rink, whose banner takes the same spot. Also the judges'
-- desk window, where a skater who has reached all three can compete.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local CandyPanel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local CompetitionServiceClient = require(ReplicatedStorage.Source.Features.Competition.CompetitionServiceClient)
local CoachCatalog = require(ReplicatedStorage.Source.Features.Coach.CoachCatalog)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local PerformanceServiceClient = require(ReplicatedStorage.Source.Features.Performance.PerformanceServiceClient)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeWidgets = require(ReplicatedStorage.Source.Features.Wardrobe.UI.WardrobeWidgets)

local cleanup = Vide.cleanup
local create = Vide.create
local show = Vide.show
local source = Vide.source
local spring = Vide.spring

local CONTENT_WIDTH = WardrobeWidgets.CONTENT_WIDTH
local WIDTH = 660
local BAR_WIDTH = 190
local BAR_HEIGHT = 30
local ICON = 46

type Skill = "jumps" | "spins" | "strength"

local SKILLS: { { id: Skill, name: string, icon: string, style: Theme.CandyStyle } } = {
	{ id = "jumps", name = "Jumps", icon = "skate", style = Theme.candy.ice },
	{ id = "spins", name = "Spins", icon = "snowflake", style = Theme.candyFrom(Color3.fromHex("B39DFF")) },
	{ id = "strength", name = "Strength", icon = "star", style = Theme.candy.pink },
}

-- A profile value as a Vide source.
local function fromProfile(value: any): () -> number
	local current = source(value())
	cleanup(value.Changed(function(new)
		current(new)
	end))
	return current
end

-- One skill: its name, then a bar that fills toward the target (gold once it's reached), with the
-- skill's icon on the bar's left end.
local function SkillBar(
	skill: typeof(SKILLS[1]),
	amount: () -> number,
	target: () -> number,
	LayoutOrder: number
)
	local progress = function()
		return math.clamp(amount() / target(), 0, 1)
	end
	local fill = spring(progress, 0.3)
	local style = function()
		return if progress() >= 1 then Theme.candy.gold else skill.style
	end

	return create("Frame")({
		Name = skill.name,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(BAR_WIDTH, 22 + BAR_HEIGHT),
		LayoutOrder = LayoutOrder,

		Label({
			Text = string.upper(skill.name),
			Font = Theme.fonts.body,
			TextSize = 15,
			Color = Theme.colors.inkSoft,
			Size = UDim2.new(1, -ICON / 2, 0, 18),
			Position = UDim2.fromOffset(ICON / 2, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
		}),

		create("Frame")({
			Name = "Track",
			BackgroundColor3 = Theme.candy.white.lip,
			Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT),
			Position = UDim2.fromOffset(0, 22),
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
					Color = function()
						local s = style()
						return ColorSequence.new(s.top, s.bottom)
					end,
				}),
			}),

			Label({
				Text = function()
					return `{math.min(amount(), target())} / {target()}`
				end,
				TextSize = 19,
				Color = Theme.colors.white,
				StrokeColor = Theme.colors.ink,
				StrokeThickness = 2.5,
				Size = UDim2.new(1, -ICON / 2, 1, 0),
				Position = UDim2.fromOffset(ICON / 2, 0),
			}),
		}),

		Icon({
			icon = skill.icon,
			size = ICON,
			Position = UDim2.fromOffset(-ICON / 3, 22 + BAR_HEIGHT / 2),
			AnchorPoint = Vector2.new(0, 0.5),
		}),
	})
end

-- Whether the competition rink has someone on it, as a source.
local function rinkInUse(): () -> boolean
	local rink = CollectionService:GetTagged(GameConfig.performance.rinkTag)[1]
	if not rink then
		return function()
			return false
		end
	end
	local inUse = source(rink:GetAttribute("InUse") == true)
	local connection = rink:GetAttributeChangedSignal("InUse"):Connect(function()
		inUse(rink:GetAttribute("InUse") == true)
	end)
	cleanup(function()
		connection:Disconnect()
	end)
	return inUse
end

-- One line of the desk window: a skill, how much of it the skater has against the target, and a
-- tick once it's reached.
local function Requirement(
	skill: typeof(SKILLS[1]),
	amount: () -> number,
	target: () -> number,
	LayoutOrder: number
)
	local done = function()
		return amount() >= target()
	end
	return CandyPanel({
		Name = skill.name,
		Size = UDim2.fromOffset(CONTENT_WIDTH, 54),
		LayoutOrder = LayoutOrder,
		Style = function()
			return if done() then Theme.candy.gold else Theme.candy.white
		end,
		CornerRadius = UDim.new(0, 18),
		Shadow = 4,
		children = {
			Icon({
				icon = skill.icon,
				size = 40,
				Position = UDim2.fromOffset(12, 27),
				AnchorPoint = Vector2.new(0, 0.5),
			}),
			Label({
				Text = skill.name,
				TextSize = 24,
				Color = function()
					return if done() then Theme.colors.white else Theme.colors.ink
				end,
				StrokeColor = function()
					return if done() then Theme.candy.gold.textStroke else nil
				end,
				Size = UDim2.fromScale(0.5, 1),
				Position = UDim2.fromOffset(62, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Label({
				Text = function()
					return if done() then "Ready!" else `{amount()} / {target()}`
				end,
				TextSize = 22,
				Color = function()
					return if done() then Theme.colors.white else Theme.colors.pinkText
				end,
				StrokeColor = function()
					return if done() then Theme.candy.gold.textStroke else nil
				end,
				Size = UDim2.new(0.5, -18, 1, 0),
				Position = UDim2.new(1, -18, 0, 0),
				AnchorPoint = Vector2.new(1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		},
	})
end

-- The judges' desk window: the three skill targets, what a competition is and the gold it pays,
-- and Compete once they're all reached (and the rink is free).
local function DeskPanel(
	amounts: { [Skill]: () -> number },
	targets: { [Skill]: () -> number },
	coach: () -> CoachCatalog.Coach,
	ready: () -> boolean
)
	local inUse = rinkInUse()
	local completed = fromProfile(Data.client.competitionsCompleted)

	local requirements = {}
	for index, skill in SKILLS do
		requirements[index] = Requirement(skill, amounts[skill.id], targets[skill.id], index)
	end

	return WardrobeWidgets.SidePanel({
		Name = "CompetitionDesk",
		title = "Competition",
		children = {
			requirements,
			Label({
				Text = function()
					return `Jumps and spins in a surprise order!\nSkate it to the end for {coach().reward} gold.`
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 18,
				Color = Theme.colors.ink,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 50),
				TextWrapped = true,
				LayoutOrder = 4,
			}),
			Label({
				Text = function()
					return `{coach().competition}  •  completed {completed()} times`
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 17,
				Color = Theme.colors.inkSoft,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 22),
				LayoutOrder = 5,
			}),
			WardrobeWidgets.Row({
				LayoutOrder = 6,
				center = true,
				children = {
					PillButton({
						text = "Compete!",
						icon = "trophy",
						style = Theme.candy.gold,
						width = 230,
						LayoutOrder = 1,
						Visible = function()
							return ready() and not inUse()
						end,
						onActivated = function()
							CompetitionServiceClient:compete()
						end,
					}),
					Label({
						Text = function()
							return if not ready() then "Train all three skills first!" else "Someone's competing..."
						end,
						Font = Theme.fonts.bodyBold,
						TextSize = 18,
						Color = Theme.colors.inkSoft,
						Size = UDim2.fromOffset(230, 52),
						TextWrapped = true,
						LayoutOrder = 1,
						Visible = function()
							return not ready() or inUse()
						end,
					}),
					PillButton({
						text = "Done",
						style = Theme.candy.ice,
						width = 150,
						LayoutOrder = 2,
						onActivated = function()
							CompetitionServiceClient:close()
						end,
					}),
				},
			}),
		},
	})
end

return function()
	local amounts = {
		jumps = fromProfile(Data.client.jumps),
		spins = fromProfile(Data.client.spins),
		strength = fromProfile(Data.client.strength),
	}
	-- the coach sets the targets
	local coachLevel = fromProfile(Data.client.coachLevel)
	local coach = function()
		return CoachCatalog.get(coachLevel())
	end
	local targets = {}
	for _, skill in SKILLS do
		targets[skill.id] = function()
			return coach().targets[skill.id]
		end
	end
	local ready = function()
		for _, skill in SKILLS do
			if amounts[skill.id]() < targets[skill.id]() then
				return false
			end
		end
		return true
	end

	local bars = {}
	for index, skill in SKILLS do
		bars[index] = SkillBar(skill, amounts[skill.id], targets[skill.id], index)
	end

	local deskPanel = show(function()
		return CompetitionServiceClient.desk() ~= nil and PerformanceServiceClient.current() == nil
	end, function()
		return DeskPanel(amounts, targets, coach, ready)
	end)

	return {
		deskPanel,
		AutoScaledFrame({
			Name = "CompetitionReady",
			Size = UDim2.fromOffset(WIDTH, 110),
			Position = UDim2.new(0.5, 0, 0, 14),
			AnchorPoint = Vector2.new(0.5, 0),
			-- rounds have their own HUD
			Visible = function()
				return not GameConfig.round.enabled and PerformanceServiceClient.current() == nil
			end,
			children = {
				CandyPanel({
					Size = UDim2.fromOffset(WIDTH, 110),
					Style = function()
						return if ready() then Theme.candy.gold else Theme.candy.white
					end,
					CornerRadius = UDim.new(0, 30),
					Shadow = 6,
					Stitch = true,
					children = {
						Label({
							Text = function()
								return if ready()
									then "READY! VISIT THE JUDGES' DESK"
									else `READY FOR THE {string.upper(coach().competition)}`
							end,
							TextSize = 20,
							Color = function()
								return if ready() then Theme.colors.white else Theme.colors.pinkText
							end,
							StrokeColor = function()
								return if ready() then Theme.candy.gold.textStroke else nil
							end,
							Size = UDim2.new(1, 0, 0, 24),
							Position = UDim2.fromOffset(0, 12),
						}),
						create("Frame")({
							Name = "Bars",
							BackgroundTransparency = 1,
							Size = UDim2.new(1, 0, 0, 22 + BAR_HEIGHT),
							Position = UDim2.fromOffset(0, 40),
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 26),
							}),
							bars,
						}),
					},
				}),
			},
		}),
	}
end
