-- Coach station window: the skater's gold, their coach and what they teach, and the next coach up
-- the ladder: the jumps and spins they teach, the competition they ready the skater for (and its
-- skill targets), and Hire for their price in gold.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CandyPanel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local CoachCatalog = require(ReplicatedStorage.Source.Features.Coach.CoachCatalog)
local CoachServiceClient = require(ReplicatedStorage.Source.Features.Coach.CoachServiceClient)
local CurrencyPill = require(ReplicatedStorage.Source.Features.App.UI.Components.CurrencyPill)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local SmallButton = require(ReplicatedStorage.Source.Features.App.UI.Components.SmallButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeWidgets = require(ReplicatedStorage.Source.Features.Wardrobe.UI.WardrobeWidgets)

local create = Vide.create
local show = Vide.show

local CONTENT_WIDTH = WardrobeWidgets.CONTENT_WIDTH

local coaches = CoachServiceClient

-- The names of the tricks of `kind` a coach teaches, joined for a label.
local function teaches(coach: CoachCatalog.Coach, kind: TrickCatalog.Kind): string
	local names = {}
	for _, trick in TrickCatalog.tricks do
		if trick.coach == coach.level and trick.kind == kind then
			table.insert(names, trick.name)
		end
	end
	return if #names > 0 then table.concat(names, ", ") else "-"
end

-- A line of small text in a coach card, `height` tall (two lines' worth for lists that can wrap).
local function Line(text: () -> string, y: number, height: number, color: Color3?)
	return Label({
		Text = text,
		Font = Theme.fonts.bodyBold,
		TextSize = 16,
		Color = color or Theme.colors.ink,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -32, 0, height),
		Position = UDim2.fromOffset(16, y),
	})
end

-- A coach's card: their name and title, and the jumps and spins they teach.
local function CoachCard(props: {
	Name: string,
	heading: string,
	coach: () -> CoachCatalog.Coach,
	height: number,
	style: Theme.CandyStyle,
	LayoutOrder: number,
	children: { any }?,
})
	local coach = props.coach
	return CandyPanel({
		Name = props.Name,
		Size = UDim2.fromOffset(CONTENT_WIDTH, props.height),
		LayoutOrder = props.LayoutOrder,
		Style = props.style,
		CornerRadius = UDim.new(0, 24),
		Shadow = 5,
		Stitch = true,
		children = {
			Label({
				Text = props.heading,
				Font = Theme.fonts.body,
				TextSize = 15,
				Color = Theme.colors.inkSoft,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, -32, 0, 18),
				Position = UDim2.fromOffset(16, 12),
			}),
			Label({
				Text = function()
					return `{coach().name}  •  {coach().title}`
				end,
				TextSize = 24,
				Color = Theme.colors.pinkText,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, -32, 0, 30),
				Position = UDim2.fromOffset(16, 30),
			}),
			Line(function()
				return `Jumps: {teaches(coach(), "Jump")}`
			end, 62, 40),
			Line(function()
				return `Spins: {teaches(coach(), "Spin")}`
			end, 104, 22),
			props.children or {},
		},
	})
end

local function Panel()
	local current = function()
		return CoachCatalog.get(coaches.coachLevel())
	end
	local nextCoach = function()
		return CoachCatalog.nextCoach(coaches.coachLevel())
	end
	local affordable = function()
		local coach = nextCoach()
		return coach ~= nil and coaches.gold() >= coach.price
	end

	return WardrobeWidgets.SidePanel({
		Name = "Coaches",
		title = "Coaches",
		children = {
			create("Frame")({
				Name = "Wallet",
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 56),
				LayoutOrder = 1,
				CurrencyPill({
					icon = "coin",
					amount = function()
						return tostring(coaches.gold())
					end,
					width = 180,
					Position = UDim2.fromOffset(20, 0),
				}),
				Label({
					Text = function()
						return `Coach {coaches.coachLevel()} of {#CoachCatalog.coaches}`
					end,
					Font = Theme.fonts.bodyBold,
					TextSize = 18,
					Color = Theme.colors.inkSoft,
					TextXAlignment = Enum.TextXAlignment.Right,
					Size = UDim2.new(0, 200, 1, 0),
					Position = UDim2.fromScale(1, 0),
					AnchorPoint = Vector2.new(1, 0),
				}),
			}),

			CoachCard({
				Name = "YourCoach",
				heading = "YOUR COACH",
				coach = current,
				height = 136,
				style = Theme.candy.white,
				LayoutOrder = 2,
			}),

			show(nextCoach, function()
				-- (falls back while the card is on its way out after hiring the last coach)
				local coach = function()
					return nextCoach() or current()
				end
				return CoachCard({
					Name = "NextCoach",
					heading = "NEXT COACH",
					coach = coach,
					height = 236,
					style = Theme.candy.white,
					LayoutOrder = 3,
					children = {
						Line(function()
							return `Readies you for the {coach().competition} ({coach().reward} gold)`
						end, 130, 22, Theme.colors.inkSoft),
						Line(function()
							local targets = coach().targets
							return `Needs: {targets.jumps} jumps, {targets.spins} spins, {targets.strength} strength`
						end, 152, 22, Theme.colors.inkSoft),
						SmallButton({
							text = function()
								return if affordable() then `Hire for {coach().price}` else `{coach().price} gold`
							end,
							icon = "coin",
							color = function()
								return if affordable() then Theme.colors.pink else Theme.colors.sky
							end,
							width = 220,
							height = 42,
							textSize = 20,
							Position = UDim2.new(0.5, 0, 1, -14),
							AnchorPoint = Vector2.new(0.5, 1),
							enabled = affordable,
							onActivated = function()
								coaches:hire()
							end,
						}),
					},
				})
			end),
			Label({
				Text = function()
					local coach = nextCoach()
					if not coach then
						return "You've reached the top of the ladder!"
					end
					return if affordable()
						then "Hire them to learn harder tricks!"
						else "Skate in rounds to earn gold for the next coach"
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 17,
				Color = Theme.colors.inkSoft,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 24),
				TextWrapped = true,
				LayoutOrder = 4,
			}),

			WardrobeWidgets.Row({
				LayoutOrder = 5,
				center = true,
				children = {
					PillButton({
						text = "Done",
						style = Theme.candy.ice,
						onActivated = function()
							coaches:close()
						end,
					}),
				},
			}),
		},
	})
end

return function()
	return show(coaches.station, Panel)
end
