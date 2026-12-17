-- Everything on screen for performances: a practice rink's window, and while a routine runs, its
-- program along the top (coloured in as each trick goes well or badly), the countdown, the result at
-- the end and, for the performer only, the notes to press (NoteField) and their combo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local ChoreoServiceClient = require(ReplicatedStorage.Source.Features.Choreo.ChoreoServiceClient)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local NoteField = require(ReplicatedStorage.Source.Features.Performance.UI.NoteField)
local Panel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local PerformanceServiceClient = require(ReplicatedStorage.Source.Features.Performance.PerformanceServiceClient)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local RhythmInput = require(ReplicatedStorage.Source.Features.Performance.RhythmInput)
local RoutineChart = require(ReplicatedStorage.Source.Features.Performance.RoutineChart)
local Spring = require(ReplicatedStorage.Source.Core.UI.Spring)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeWidgets = require(ReplicatedStorage.Source.Features.Wardrobe.UI.WardrobeWidgets)

local cleanup = Vide.cleanup
local create = Vide.create
local show = Vide.show
local source = Vide.source

local COMPETITION = GameConfig.competition

local CONTENT_WIDTH = WardrobeWidgets.CONTENT_WIDTH

-- a trick's pill on the program once it's done
local OUTCOME_STYLES = {
	Clean = Theme.candyFrom(Color3.fromHex("3FBF6A")),
	Bobble = Theme.candyFrom(Color3.fromHex("F0A030")),
	Fall = Theme.candyFrom(Color3.fromHex("E5484D")),
}
-- a spin with this many rotations went well
local GOOD_SPIN = 4
-- how long a landing's word shows, after waiting for the landing's bubble to burst out of its way
local STAMP_TIME = 1.1
local STAMP_DELAY = 0.2

local performance = PerformanceServiceClient

-- Seconds into the current routine, updated every frame while mounted.
local function useClock(): () -> number
	local clock = source(performance:elapsed())
	local connection = RunService.RenderStepped:Connect(function()
		clock(performance:elapsed())
	end)
	cleanup(function()
		connection:Disconnect()
	end)
	return clock
end

-- The jumps of the routine the skater will practise, joined for a label.
local function routineText(): string
	local names = {}
	local routine =
		TrickCatalog.resolveRoutine(ChoreoServiceClient.routine(), ChoreoServiceClient.coachLevel())
	for _, id in routine do
		local trick = TrickCatalog.get(id)
		if trick and trick.kind == "Jump" then
			table.insert(names, trick.name)
		end
	end
	return if #names > 0 then table.concat(names, "  •  ") else "Waltz Jump"
end

-- A practice rink's window: the skater's jumps skill, their routine, how the last practice went,
-- and Start Practice (or that someone else is on this rink).
local function PracticePanel()
	local rink = performance.practiceRink() :: BasePart
	local inUse = source(rink:GetAttribute("InUse") == true)
	local connection = rink:GetAttributeChangedSignal("InUse"):Connect(function()
		inUse(rink:GetAttribute("InUse") == true)
	end)
	cleanup(function()
		connection:Disconnect()
	end)

	return WardrobeWidgets.SidePanel({
		Name = "JumpPractice",
		title = "Jump Practice",
		children = {
			Panel({
				Name = "JumpsCard",
				Size = UDim2.fromOffset(CONTENT_WIDTH, 118),
				LayoutOrder = 1,
				Style = Theme.candy.white,
				CornerRadius = UDim.new(0, 26),
				Shadow = 5,
				Stitch = true,
				children = {
					Label({
						Text = "JUMPS",
						Font = Theme.fonts.body,
						TextSize = 17,
						Color = Theme.colors.inkSoft,
						Size = UDim2.new(1, 0, 0, 22),
						Position = UDim2.fromOffset(0, 14),
					}),
					Label({
						Text = function()
							return tostring(performance.jumps())
						end,
						TextSize = 60,
						Color = Theme.colors.pinkText,
						Size = UDim2.new(1, 0, 0, 64),
						Position = UDim2.fromOffset(0, 38),
					}),
				},
			}),

			Label({
				Text = "Pop each bubble as it closes in.\nHold the gold one to jump!",
				Font = Theme.fonts.bodyBold,
				TextSize = 18,
				Color = Theme.colors.ink,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 50),
				TextWrapped = true,
				LayoutOrder = 2,
			}),
			Label({
				Text = routineText,
				Font = Theme.fonts.bodyBold,
				TextSize = 17,
				Color = Theme.colors.inkSoft,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 24),
				TextWrapped = true,
				LayoutOrder = 3,
			}),

			-- how the last practice went
			Label({
				Text = function()
					local last = performance.lastPractice()
					return if last then `Last practice: +{last} jumps` else ""
				end,
				TextSize = 24,
				Color = Theme.colors.pinkText,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 30),
				LayoutOrder = 4,
				Visible = function()
					return performance.lastPractice() ~= nil
				end,
			}),

			WardrobeWidgets.Row({
				LayoutOrder = 5,
				center = true,
				children = {
					PillButton({
						text = "Start Practice",
						icon = "skate",
						style = Theme.candy.pink,
						width = 230,
						LayoutOrder = 1,
						Visible = function()
							return not inUse()
						end,
						onActivated = function()
							performance:startPractice()
						end,
					}),
					Label({
						Text = "Someone's skating here",
						Font = Theme.fonts.bodyBold,
						TextSize = 18,
						Color = Theme.colors.inkSoft,
						Size = UDim2.fromOffset(230, 52),
						LayoutOrder = 1,
						Visible = inUse,
					}),
					PillButton({
						text = "Done",
						style = Theme.candy.ice,
						width = 150,
						LayoutOrder = 2,
						onActivated = function()
							performance:closePractice()
						end,
					}),
				},
			}),
		},
	})
end

-- A size that bounces: it springs towards `target()`, and is kicked whenever `watch()` changes.
local function bouncy(target: () -> number, watch: (() -> any)?): () -> number
	local spring = Spring.new(target(), 3.2, 0.3)
	local size = source(spring.value)
	local seen = if watch then Vide.untrack(watch) else nil
	local connection = RunService.RenderStepped:Connect(function(dt)
		spring.target = target()
		local now = if watch then watch() else nil
		if now ~= seen then
			seen = now
			spring:kick(6)
		end
		size(spring:step(dt))
	end)
	cleanup(function()
		connection:Disconnect()
	end)
	return size
end

-- One trick of the program: its picture and name, bouncing up when it's next, and coloured by how it
-- went.
local function SegmentPill(segment: RoutineChart.Segment, index: number, clock: () -> number)
	local isSpin = segment.kind == "Spin"
	local done = function(): Theme.CandyStyle?
		if isSpin then
			local rotations = performance.rotations()[index]
			if not rotations then
				return nil
			end
			return if rotations >= GOOD_SPIN then OUTCOME_STYLES.Clean else OUTCOME_STYLES.Bobble
		end
		local outcome = performance.outcomes()[index]
		return if outcome then OUTCOME_STYLES[outcome] else nil
	end
	local now = function()
		local t = clock()
		return done() == nil and t >= segment.start - COMPETITION.warnTime and t < segment.finish
	end
	local style = function(): Theme.CandyStyle
		return done() or (if now() then Theme.candy.gold else Theme.candy.white)
	end
	local pill = Panel({
		Size = UDim2.fromOffset(190, 62),
		LayoutOrder = index,
		Shadow = 5,
		CornerRadius = UDim.new(0, 24),
		Style = style,
		children = {
			Icon({
				icon = if isSpin then "snowflake" else "skate",
				size = 40,
				Position = UDim2.new(0, 10, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
			}),
			Label({
				Text = RoutineChart.segmentName(segment),
				TextSize = 20,
				Color = function()
					return style().text
				end,
				StrokeColor = function()
					return style().textStroke
				end,
				StrokeThickness = 3,
				Size = UDim2.new(1, -58, 1, 0),
				Position = UDim2.fromOffset(52, 0),
				TextWrapped = true,
			}),
		},
	})
	create("UIScale")({
		Parent = pill,
		Scale = bouncy(function()
			return if now() then 1.12 else 1
		end, done),
	})
	return pill
end

local function Banner(current: () -> any, clock: () -> number)
	local chart = current().chart :: RoutineChart.Chart
	local cards = {}
	for index, segment in chart.segments do
		-- edge work between them is automatic, so it gets no card
		if segment.kind ~= "Edge" then
			table.insert(cards, SegmentPill(segment, index, clock))
		end
	end

	return AutoScaledFrame({
		Name = "Banner",
		Size = UDim2.fromOffset(840, 150),
		Position = UDim2.new(0.5, 0, 0, 16),
		AnchorPoint = Vector2.new(0.5, 0),
		children = {
			create("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 8),
			}),
			-- who it is, when it's someone else
			Label({
				Text = function()
					return `{current().name} is skating`
				end,
				Visible = function()
					return not performance:isPerformer()
				end,
				TextSize = 34,
				Color = Theme.colors.white,
				StrokeColor = Theme.colors.ink,
				LayoutOrder = 0,
			}),
			create("Frame")({
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(820, 90),
				LayoutOrder = 1,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 10),
				}),
				cards,
			}),
		},
	})
end

-- Big centred text, `y` (default 0.42) of the way down the screen.
local function BigText(text: () -> string, color: () -> Color3, visible: () -> boolean, y: number?)
	return AutoScaledFrame({
		Name = "BigText",
		Size = UDim2.fromOffset(900, 140),
		Position = UDim2.fromScale(0.5, y or 0.42),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = visible,
		children = {
			Label({
				Text = text,
				TextSize = 96,
				Color = color,
				StrokeColor = Theme.colors.ink,
				StrokeThickness = 6,
				Size = UDim2.fromScale(1, 1),
			}),
		},
	})
end

-- The big word of the moment (how a jump landed), springing in and wobbling before it fades.
local function Stamp(clock: () -> number)
	local age = function(): number?
		clock()
		local stamp = performance.stamp()
		local a = if stamp then (os.clock() - stamp.at - STAMP_DELAY) / STAMP_TIME else 1
		return if a >= 0 and a < 1 then a else nil
	end
	local size, turn = Spring.new(1, 3.4, 0.28), Spring.new(0, 2.6, 0.2)
	local look = source({ size = 1, turn = 0 })
	local seen = performance.stamp()
	local connection = RunService.RenderStepped:Connect(function(dt)
		local stamp = performance.stamp()
		if stamp ~= seen and (not stamp or os.clock() - stamp.at >= STAMP_DELAY) then
			seen = stamp
			size:snap(0.15)
			size.target = 1
			turn:kick(150)
		end
		look({ size = math.max(size:step(dt), 0), turn = turn:step(dt) })
	end)
	cleanup(function()
		connection:Disconnect()
	end)
	return AutoScaledFrame({
		Name = "Stamp",
		Size = UDim2.fromOffset(900, 120),
		Position = UDim2.fromScale(0.5, 0.84),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = function()
			return age() ~= nil and performance.results() == nil
		end,
		children = {
			create("Frame")({
				Name = "Word",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Rotation = function()
					return look().turn
				end,
				create("UIScale")({
					Scale = function()
						return look().size
					end,
				}),
				Label({
					Text = function()
						local stamp = performance.stamp()
						return if stamp then stamp.text else ""
					end,
					TextSize = 92,
					Color = function()
						local stamp = performance.stamp()
						return if stamp then stamp.color else Theme.colors.white
					end,
					StrokeColor = Theme.colors.ink,
					StrokeThickness = 8,
					TextTransparency = function()
						local a = age() or 1
						return math.clamp((a - 0.75) / 0.25, 0, 1)
					end,
					Size = UDim2.fromScale(1, 1),
				}),
			}),
		},
	})
end

-- The hits in a row, bottom left, jumping up with each one.
local function Combo()
	return Panel({
		Name = "Combo",
		Size = UDim2.fromOffset(116, 100),
		Position = UDim2.fromScale(0.04, 0.96),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Style = function()
			return if performance.combo() >= 10 then Theme.candy.gold else Theme.candy.pink
		end,
		CornerRadius = UDim.new(0, 32),
		Shadow = 8,
		Visible = function()
			return performance.combo() >= 2
		end,
		children = {
			Label({
				Text = function()
					return `x{performance.combo()}`
				end,
				TextSize = 54,
				Color = Theme.colors.white,
				StrokeColor = Theme.colors.ink,
				StrokeThickness = 4,
				Size = UDim2.fromScale(1, 1),
			}),
		},
	})
end

local function PlayField(current: () -> any, clock: () -> number)
	local chart = current().chart :: RoutineChart.Chart

	local combo = Combo()
	create("UIScale")({
		Parent = combo,
		Scale = bouncy(function()
			return 1
		end, performance.combo),
	})

	-- an invisible area over most of the screen, below the program; notes pop up anywhere in it
	local area = create("TextButton")({
		Name = "PlayArea",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.06, 0.22),
		Size = UDim2.fromScale(0.88, 0.68),
		-- hidden during spins, which have their own strip of ice instead
		Visible = function()
			local t = clock()
			local segment = RoutineChart.segmentAt(chart, t)
			return t < chart.length and not (segment and segment.kind == "Spin")
		end,
		combo,
	})

	performance:setPlayArea(area)
	local unbind = RhythmInput.bindButton(area)
	local unmount = NoteField.mount(area, chart)
	cleanup(function()
		unmount()
		performance:setPlayArea(nil)
		unbind()
	end)

	return area
end

local function Show(current: () -> any)
	local clock = useClock()
	return {
		Banner(current, clock),
		Stamp(clock),
		BigText(function()
			return tostring(math.ceil(math.max(-clock(), 0)))
		end, function()
			return Theme.colors.white
		end, function()
			return clock() < 0 and performance.results() == nil
		end),
		BigText(function()
			local results = performance.results()
			if not results then
				return ""
			elseif results.kind == "Practice" then
				return `+{results.jumps or 0} jumps`
			end
			return if results.performer == Players.LocalPlayer
				then (if results.kind == "Round" then "Routine complete!" else "Competition complete!")
				else `{results.name} completed it!`
		end, function()
			return Theme.colors.gold
		end, function()
			-- a round's turn ends with the star vote instead, for everyone but the skater
			local results = performance.results()
			return results ~= nil and (results.kind ~= "Round" or results.performer == Players.LocalPlayer)
		end),
		-- the gold a competition earned, under it
		BigText(function()
			local results = performance.results()
			return if results and results.gold then `+{results.gold} gold` else ""
		end, function()
			return Theme.colors.white
		end, function()
			local results = performance.results()
			return results ~= nil
				and results.kind == "Competition"
				and results.performer == Players.LocalPlayer
				and (results.gold or 0) > 0
		end, 0.56),
		show(function()
			return performance:isPerformer()
		end, function()
			return PlayField(current, clock)
		end),
	}
end

return function()
	return {
		show(function()
			return performance.practiceRink() ~= nil and performance.current() == nil
		end, PracticePanel),
		show(performance.current, Show),
	}
end
