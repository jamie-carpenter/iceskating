-- Round UI: a status pill with the phase and its timer (and who's up next), the theme vote, the
-- theme banner during dress-up, the 1-to-5 star card while a skater is being rated, and the results
-- reveal (a caption naming each place as it is announced, then the full table).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local CandyPanel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local PerformanceServiceClient = require(ReplicatedStorage.Source.Features.Performance.PerformanceServiceClient)
local RevealTimeline = require(ReplicatedStorage.Source.Features.Round.RevealTimeline)
local RoundServiceClient = require(ReplicatedStorage.Source.Features.Round.RoundServiceClient)
local SyncedClock = require(ReplicatedStorage.Source.Core.UI.SyncedClock)
local SmallButton = require(ReplicatedStorage.Source.Features.App.UI.Components.SmallButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create
local effect = Vide.effect
local show = Vide.show
local source = Vide.source
local spring = Vide.spring

local round = RoundServiceClient
local player = Players.LocalPlayer

local STAR_SIZE = 64
local PLACE_COLORS = { Color3.fromHex("FFC83D"), Color3.fromHex("C9D2DC"), Color3.fromHex("E0A070") }
local PLACE_NAMES = { "Winner!", "Second place", "Third place" }
local ROW_WIDTH = 500
local ROW_HEIGHT = 56

local function phase()
	return round.state().phase
end

-- Seconds left in the phase, rounded up.
local function secondsLeft(): number
	local endsAt = round.state().endsAt
	return if endsAt > 0 then math.max(0, math.ceil(endsAt - SyncedClock())) else 0
end

local function clockText(): string
	local s = secondsLeft()
	return string.format("%d:%02d", s // 60, s % 60)
end

-- A transparent button over its parent, for clickable panels.
local function Hitbox(onActivated: () -> ())
	return create("TextButton")({
		Name = "Hitbox",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Activated = onActivated,
	})
end

local function StatusPill()
	local title = function(): string
		local state = round.state()
		local p = state.phase
		if p == "Waiting" then
			return "Waiting for skaters"
		elseif p == "Intermission" then
			return `Next round in {clockText()}`
		elseif p == "ThemeVote" then
			return `Theme vote  {clockText()}`
		elseif p == "Prep" then
			return `Dress up!  {clockText()}`
		elseif p == "Performances" then
			return `Skater {math.max(state.currentIndex, 1)} of {#state.lineup}`
		end
		return "Results"
	end
	local subtitle = function(): string
		local state = round.state()
		if state.phase == "Performances" then
			local nextName = state.lineup[state.currentIndex + 1]
			if nextName == player.DisplayName then
				return "You're up next!"
			end
			return if nextName then `Up next: {nextName}` else "Last skater"
		elseif state.theme and (state.phase == "Prep" or state.phase == "Results") then
			return state.theme.name
		end
		return "Rounds"
	end
	return AutoScaledFrame({
		Name = "RoundStatus",
		Size = UDim2.fromOffset(300, 78),
		Position = UDim2.fromOffset(16, 70),
		children = {
			CandyPanel({
				Size = UDim2.fromScale(1, 1),
				Style = Theme.candy.white,
				CornerRadius = UDim.new(0, 24),
				Shadow = 5,
				Stitch = true,
				children = {
					Label({
						Text = title,
						TextSize = 26,
						Color = Theme.colors.pinkText,
						Size = UDim2.new(1, 0, 0, 32),
						Position = UDim2.fromOffset(0, 10),
					}),
					Label({
						Text = subtitle,
						Font = Theme.fonts.bodyBold,
						TextSize = 16,
						Color = Theme.colors.inkSoft,
						Size = UDim2.new(1, 0, 0, 22),
						Position = UDim2.fromOffset(0, 44),
					}),
				},
			}),
		},
	})
end

-- TESTING ONLY, take out before release (with round.testSkip): ends dress-up early, in Studio.
local function SkipButton()
	return AutoScaledFrame({
		Name = "TestSkip",
		Size = UDim2.fromOffset(300, 48),
		Position = UDim2.fromOffset(16, 156),
		children = {
			SmallButton({
				text = "Skip (testing)",
				width = 180,
				height = 42,
				textSize = 20,
				color = Theme.colors.sky,
				onActivated = function()
					round:skipPrep()
				end,
			}),
		},
	})
end

local function ThemeCard(index: number)
	local option = function()
		return round.state().themeOptions[index]
	end
	local chosen = function()
		return round.myTheme() == index
	end
	return CandyPanel({
		Name = `Theme{index}`,
		Size = UDim2.fromOffset(230, 150),
		LayoutOrder = index,
		Style = function()
			return if chosen() then Theme.candy.gold else Theme.candy.white
		end,
		CornerRadius = UDim.new(0, 26),
		Shadow = 6,
		Stitch = true,
		children = {
			Label({
				Text = function()
					local o = option()
					return if o then o.name else ""
				end,
				TextSize = 26,
				TextWrapped = true,
				Color = function()
					return if chosen() then Theme.colors.white else Theme.colors.pinkText
				end,
				StrokeColor = function()
					return if chosen() then Theme.candy.gold.textStroke else nil
				end,
				Size = UDim2.new(1, -20, 0, 64),
				Position = UDim2.fromOffset(10, 12),
			}),
			Label({
				Text = function()
					local o = option()
					return if o then o.cue else ""
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 15,
				TextWrapped = true,
				Color = Theme.colors.inkSoft,
				Size = UDim2.new(1, -20, 0, 36),
				Position = UDim2.fromOffset(10, 76),
			}),
			Label({
				Text = function()
					local o = option()
					local votes = if o then o.votes or 0 else 0
					return if votes == 1 then "1 vote" else `{votes} votes`
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 16,
				Color = Theme.colors.ink,
				Size = UDim2.new(1, 0, 0, 22),
				Position = UDim2.new(0, 0, 1, -32),
			}),
			Hitbox(function()
				round:voteTheme(index)
			end),
		},
	})
end

local function ThemeVote()
	local cards = {}
	for i = 1, 3 do
		cards[i] = ThemeCard(i)
	end
	return AutoScaledFrame({
		Name = "ThemeVote",
		Size = UDim2.fromOffset(760, 220),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		children = {
			Label({
				Text = "Vote for the theme!",
				TextSize = 44,
				Color = Theme.colors.white,
				StrokeColor = Theme.colors.ink,
				StrokeThickness = 5,
				Size = UDim2.new(1, 0, 0, 50),
			}),
			create("Frame")({
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 160),
				Position = UDim2.fromOffset(0, 60),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 20),
				}),
				cards,
			}),
		},
	})
end

local function PrepBanner()
	return AutoScaledFrame({
		Name = "ThemeBanner",
		-- a practice's own banner goes in the same place
		Visible = function()
			return PerformanceServiceClient.current() == nil
		end,
		Size = UDim2.fromOffset(640, 120),
		Position = UDim2.new(0.5, 0, 0, 16),
		AnchorPoint = Vector2.new(0.5, 0),
		children = {
			CandyPanel({
				Size = UDim2.fromScale(1, 1),
				Style = Theme.candy.pink,
				CornerRadius = UDim.new(0, 30),
				Shadow = 6,
				Stitch = true,
				children = {
					Label({
						Text = function()
							local theme = round.state().theme
							return if theme then `Theme: {theme.name}` else "Theme"
						end,
						TextSize = 38,
						Color = Theme.candy.pink.text,
						StrokeColor = Theme.candy.pink.textStroke,
						StrokeThickness = 4,
						Size = UDim2.new(1, 0, 0, 46),
						Position = UDim2.fromOffset(0, 12),
					}),
					Label({
						Text = function()
							local theme = round.state().theme
							local cue = if theme then `{theme.cue}. ` else ""
							return `{cue}Dress up and set your routine!`
						end,
						Font = Theme.fonts.bodyBold,
						TextSize = 18,
						Color = Theme.colors.white,
						Size = UDim2.new(1, -24, 0, 40),
						Position = UDim2.fromOffset(12, 64),
						TextWrapped = true,
					}),
				},
			}),
		},
	})
end

-- The star vote on the current skater, open for a few seconds around the end of their routine.
local function StarCard()
	local stars = {}
	local mine = function(): number
		local current = round.state().current
		return if current then round.myStars()[current.performanceId] or 0 else 0
	end
	for i = 1, 5 do
		stars[i] = create("Frame")({
			Name = `Star{i}`,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(STAR_SIZE, STAR_SIZE),
			LayoutOrder = i,
			Icon({
				icon = "star",
				size = STAR_SIZE,
				ImageTransparency = function()
					return if i <= mine() then 0 else 0.65
				end,
			}),
			Hitbox(function()
				round:rate(i)
			end),
		})
	end
	local closesIn = function(): number
		local current = round.state().current
		return if current then math.max(0, current.voteCloses - SyncedClock()) else 0
	end
	return AutoScaledFrame({
		Name = "StarVote",
		Size = UDim2.fromOffset(520, 150),
		Position = UDim2.new(0.5, 0, 1, -24),
		AnchorPoint = Vector2.new(0.5, 1),
		children = {
			CandyPanel({
				Size = UDim2.fromScale(1, 1),
				Style = Theme.candy.white,
				CornerRadius = UDim.new(0, 30),
				Shadow = 6,
				Stitch = true,
				children = {
					Label({
						Text = function()
							local current = round.state().current
							return if current then `Rate {current.name}!` else ""
						end,
						TextSize = 28,
						Color = Theme.colors.pinkText,
						Size = UDim2.new(1, 0, 0, 34),
						Position = UDim2.fromOffset(0, 10),
					}),
					create("Frame")({
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, STAR_SIZE),
						Position = UDim2.fromOffset(0, 48),
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 12),
						}),
						stars,
					}),
					-- time left to vote
					create("Frame")({
						Name = "Timer",
						BackgroundColor3 = Theme.colors.pink,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 1, -22),
						Size = function()
							local current = round.state().current
							local span = if current then current.voteCloses - current.voteOpens else 1
							return UDim2.new(0.8 * math.clamp(closesIn() / span, 0, 1), 0, 0, 8)
						end,
						create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
					}),
				},
			}),
		},
	})
end

-- How long the Results phase has run.
local function revealElapsed(): number
	return SyncedClock() - round.state().startedAt
end

-- The best place named so far: nil until the first of the top three is announced.
local function revealedPlace(): number?
	local results = round.state().results
	if not results then
		return nil
	end
	local elapsed = revealElapsed()
	local best = nil
	for place = math.min(#results, 3), 1, -1 do
		if elapsed >= RevealTimeline.reveal[place] then
			best = place
		end
	end
	return best
end

local function ResultRowView(index: number)
	local row = function()
		local results = round.state().results
		return if results then results[index] else nil
	end
	local isMe = function()
		local r = row()
		return r ~= nil and r.userId == player.UserId
	end
	local medal = function(): Color3
		local r = row()
		return if r and PLACE_COLORS[r.place] then PLACE_COLORS[r.place] else Theme.colors.inkSoft
	end
	return CandyPanel({
		Name = `Row{index}`,
		Size = UDim2.fromOffset(ROW_WIDTH, ROW_HEIGHT),
		LayoutOrder = index,
		Visible = function()
			return row() ~= nil
		end,
		Style = function()
			return if isMe() then Theme.candy.gold else Theme.candy.white
		end,
		CornerRadius = UDim.new(0, 20),
		Shadow = 3,
		children = {
			-- the place, on a medal-coloured badge
			create("Frame")({
				Name = "Badge",
				Size = UDim2.fromOffset(38, 38),
				Position = UDim2.new(0, 12, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = medal,
				create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				create("UIStroke")({ Color = Theme.colors.white, Thickness = 2 }),
				Label({
					Text = function()
						local r = row()
						return if r then tostring(r.place) else ""
					end,
					TextSize = 22,
					Color = Theme.colors.white,
					StrokeColor = Theme.colors.ink,
					StrokeThickness = 2,
					Size = UDim2.fromScale(1, 1),
				}),
			}),
			Label({
				Text = function()
					local r = row()
					return if r then r.name else ""
				end,
				TextSize = 22,
				Color = function()
					return if isMe() then Theme.colors.white else Theme.colors.ink
				end,
				StrokeColor = function()
					return if isMe() then Theme.candy.gold.textStroke else nil
				end,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, -200, 1, 0),
				Position = UDim2.fromOffset(62, 0),
			}),
			-- points, with the stars and technical score under them
			Label({
				Text = function()
					local r = row()
					return if r then `{r.total} pts` else ""
				end,
				TextSize = 22,
				Color = function()
					return if isMe() then Theme.colors.white else Theme.colors.pinkText
				end,
				StrokeColor = function()
					return if isMe() then Theme.candy.gold.textStroke else nil
				end,
				TextXAlignment = Enum.TextXAlignment.Right,
				Size = UDim2.fromOffset(130, 26),
				Position = UDim2.new(1, -16, 0, 6),
				AnchorPoint = Vector2.new(1, 0),
			}),
			Label({
				Text = function()
					local r = row()
					return if r then `{r.stars}★  •  Tech {r.technical}` else ""
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 14,
				Color = function()
					return if isMe() then Theme.candy.gold.textStroke :: Color3 else Theme.colors.inkSoft
				end,
				TextXAlignment = Enum.TextXAlignment.Right,
				Size = UDim2.fromOffset(130, 18),
				Position = UDim2.new(1, -16, 0, 32),
				AnchorPoint = Vector2.new(1, 0),
			}),
		},
	})
end

-- The final standings and my gold, in the middle of the screen once the winner's moment is over.
local function ResultsTable()
	local rows = {}
	for i = 1, 8 do
		rows[i] = ResultRowView(i)
	end
	local myGold = function(): number?
		for _, r in round.state().results or {} do
			if r.userId == player.UserId then
				return r.gold
			end
		end
		return nil
	end
	-- pops in
	local scaleGoal = source(0.85)
	task.defer(scaleGoal, 1)
	local scale = spring(scaleGoal, 0.3)
	return AutoScaledFrame({
		Name = "RoundResults",
		Size = UDim2.fromOffset(ROW_WIDTH + 48, 640),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		children = {
			CandyPanel({
				Size = UDim2.fromOffset(ROW_WIDTH + 48, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Style = Theme.candy.pink,
				CornerRadius = UDim.new(0, 32),
				Shadow = 6,
				Stitch = true,
				Padding = 20,
				children = {
					create("UIScale")({ Scale = scale }),
					create("UIListLayout")({
						SortOrder = Enum.SortOrder.LayoutOrder,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0, 8),
					}),
					Label({
						Text = "Final Standings",
						TextSize = 38,
						Color = Theme.candy.pink.text,
						StrokeColor = Theme.candy.pink.textStroke,
						StrokeThickness = 4,
						Size = UDim2.fromOffset(ROW_WIDTH, 44),
						LayoutOrder = -2,
					}),
					Label({
						Text = function()
							local theme = round.state().theme
							return if theme then theme.name else ""
						end,
						Font = Theme.fonts.bodyBold,
						TextSize = 17,
						Color = Theme.colors.white,
						Size = UDim2.fromOffset(ROW_WIDTH, 22),
						LayoutOrder = -1,
					}),
					rows,
					Label({
						Text = function()
							local gold = myGold()
							return if gold then `+{gold} gold` else ""
						end,
						TextSize = 34,
						Color = Theme.colors.gold,
						StrokeColor = Theme.colors.ink,
						StrokeThickness = 4,
						Size = UDim2.fromOffset(ROW_WIDTH, 44),
						LayoutOrder = 20,
						Visible = function()
							return myGold() ~= nil
						end,
					}),
				},
			}),
		},
	})
end

-- The broadcast caption along the bottom: who just took each place, popping in as they're named.
local function RevealCaption()
	local place = revealedPlace
	local row = function()
		local p = place()
		local results = round.state().results
		return if p and results then results[p] else nil
	end
	-- pops up a little each time a place is named, then settles
	local scaleGoal = source(1)
	effect(function()
		if place() then
			scaleGoal(1.18)
			task.delay(0.12, function()
				scaleGoal(1)
			end)
		end
	end)
	local scale = spring(scaleGoal, 0.25)
	local isWinner = function()
		return place() == 1
	end
	return AutoScaledFrame({
		Name = "RevealCaption",
		Size = UDim2.fromOffset(620, 124),
		Position = UDim2.new(0.5, 0, 1, -28),
		AnchorPoint = Vector2.new(0.5, 1),
		children = {
			CandyPanel({
				Size = UDim2.fromScale(1, 1),
				Style = function()
					return if isWinner() then Theme.candy.gold else Theme.candy.white
				end,
				CornerRadius = UDim.new(0, 30),
				Shadow = 6,
				Stitch = true,
				children = {
					create("UIScale")({ Scale = scale }),
					-- before anyone is named
					Label({
						Text = "And the results are in...",
						TextSize = 30,
						Color = Theme.colors.pinkText,
						Size = UDim2.fromScale(1, 1),
						Visible = function()
							return place() == nil
						end,
					}),
					Label({
						Text = function()
							local p = place()
							return if p then string.upper(PLACE_NAMES[p]) else ""
						end,
						TextSize = 22,
						Color = function()
							local p = place()
							return if p == 1 then Theme.colors.white elseif p then PLACE_COLORS[p] else Theme.colors.ink
						end,
						StrokeColor = function()
							return if isWinner() then Theme.candy.gold.textStroke else Theme.colors.ink
						end,
						StrokeThickness = 2,
						Size = UDim2.new(1, 0, 0, 28),
						Position = UDim2.fromOffset(0, 10),
						Visible = function()
							return row() ~= nil
						end,
					}),
					Label({
						Text = function()
							local r = row()
							return if r then r.name else ""
						end,
						TextSize = 36,
						Color = function()
							return if isWinner() then Theme.colors.white else Theme.colors.ink
						end,
						StrokeColor = function()
							return if isWinner() then Theme.candy.gold.textStroke else nil
						end,
						StrokeThickness = 3,
						Size = UDim2.new(1, -24, 0, 40),
						Position = UDim2.fromOffset(12, 34),
						Visible = function()
							return row() ~= nil
						end,
					}),
					Label({
						Text = function()
							local r = row()
							return if r then `{r.total} pts  •  {r.stars}★  •  Tech {r.technical}` else ""
						end,
						Font = Theme.fonts.bodyBold,
						TextSize = 17,
						Color = function()
							return if isWinner() then Theme.candy.gold.textStroke :: Color3 else Theme.colors.inkSoft
						end,
						Size = UDim2.new(1, 0, 0, 22),
						Position = UDim2.fromOffset(0, 76),
						Visible = function()
							return row() ~= nil
						end,
					}),
				},
			}),
		},
	})
end

return function()
	return {
		-- the results have their own title, and the screen is the podium's
		show(function()
			return phase() ~= "Results"
		end, StatusPill),
		show(function()
			return phase() == "ThemeVote"
		end, ThemeVote),
		show(function()
			return phase() == "Prep"
		end, PrepBanner),
		show(function()
			return round:canSkipPrep()
		end, SkipButton),
		show(function()
			local current = round.state().current
			if phase() ~= "Performances" or not current or round:isMyTurn() then
				return false
			end
			local t = SyncedClock()
			return t >= current.voteOpens and t <= current.voteCloses
		end, StarCard),
		-- the caption names each place until the standings take over
		show(function()
			return phase() == "Results" and round.state().results ~= nil and revealElapsed() < RevealTimeline.table
		end, RevealCaption),
		show(function()
			return phase() == "Results" and round.state().results ~= nil and revealElapsed() >= RevealTimeline.table
		end, ResultsTable),
	}
end
