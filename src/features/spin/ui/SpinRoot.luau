-- Spin studio UI: the clicked pad's window (the skater's spins skill, how to play, how the last
-- spin went, Start Spin), and during a spin the strip of ice to ride along (SpinTrack), with a
-- practice spin's countdown and result in the middle of the screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local CandyPanel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local PerformanceServiceClient = require(ReplicatedStorage.Source.Features.Performance.PerformanceServiceClient)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local SmallButton = require(ReplicatedStorage.Source.Features.App.UI.Components.SmallButton)
local SpinGauge = require(ReplicatedStorage.Source.Features.Spin.SpinGauge)
local SpinInput = require(ReplicatedStorage.Source.Features.Spin.SpinInput)
local SpinServiceClient = require(ReplicatedStorage.Source.Features.Spin.SpinServiceClient)
local SpinTrack = require(ReplicatedStorage.Source.Features.Spin.UI.SpinTrack)
local SyncedClock = require(ReplicatedStorage.Source.Core.UI.SyncedClock)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeWidgets = require(ReplicatedStorage.Source.Features.Wardrobe.UI.WardrobeWidgets)

local cleanup = Vide.cleanup
local create = Vide.create
local show = Vide.show

local Row = WardrobeWidgets.Row

local CONTENT_WIDTH = WardrobeWidgets.CONTENT_WIDTH

local spin = SpinServiceClient

local OUTCOME_TEXT: { [SpinGauge.Outcome]: string } = {
	Clean = "Clean spin!",
	Fall = "You fell!",
	Stall = "Spin stalled!",
}

local function gainText(result: SpinServiceClient.Result): string
	return if result.gain then `+{result.gain} spins` else `{result.rotations} rotations`
end

-- Which spin to practise: arrows through the spins the skater's coaches have taught, with how hard
-- it is (harder spins have a trickier gold zone and train faster).
local function SpinPicker()
	local spinTrick = function()
		return spin:practiceSpin()
	end
	local canCycle = function()
		return #spin:unlockedSpins() > 1
	end
	return CandyPanel({
		Name = "SpinPicker",
		Size = UDim2.fromOffset(CONTENT_WIDTH, 70),
		LayoutOrder = 2,
		Style = Theme.candy.white,
		CornerRadius = UDim.new(0, 22),
		Shadow = 4,
		children = {
			SmallButton({
				text = "<",
				width = 50,
				height = 44,
				textSize = 26,
				color = Theme.colors.sky,
				Position = UDim2.new(0, 10, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				enabled = canCycle,
				onActivated = function()
					spin:cycleSpin(-1)
				end,
			}),
			Label({
				Text = function()
					return spinTrick().name
				end,
				TextSize = 24,
				Size = UDim2.new(1, -140, 0, 30),
				Position = UDim2.new(0.5, 0, 0, 8),
				AnchorPoint = Vector2.new(0.5, 0),
			}),
			Label({
				Text = function()
					return `Difficulty {spinTrick().difficulty}  •  x{spinTrick().difficulty} spins`
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 16,
				Color = Theme.colors.inkSoft,
				Size = UDim2.new(1, -140, 0, 20),
				Position = UDim2.new(0.5, 0, 0, 40),
				AnchorPoint = Vector2.new(0.5, 0),
			}),
			SmallButton({
				text = ">",
				width = 50,
				height = 44,
				textSize = 26,
				color = Theme.colors.sky,
				Position = UDim2.new(1, -10, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				enabled = canCycle,
				onActivated = function()
					spin:cycleSpin(1)
				end,
			}),
		},
	})
end

local function SpinPanel()
	return WardrobeWidgets.SidePanel({
		Name = "SpinStudio",
		title = "Spin Studio",
		children = {
			CandyPanel({
				Name = "SpinsCard",
				Size = UDim2.fromOffset(CONTENT_WIDTH, 118),
				LayoutOrder = 1,
				Style = Theme.candy.white,
				CornerRadius = UDim.new(0, 26),
				Shadow = 5,
				Stitch = true,
				children = {
					Label({
						Text = "SPINS",
						Font = Theme.fonts.body,
						TextSize = 17,
						Color = Theme.colors.inkSoft,
						Size = UDim2.new(1, 0, 0, 22),
						Position = UDim2.fromOffset(0, 14),
					}),
					Label({
						Text = function()
							return tostring(spin.spins())
						end,
						TextSize = 60,
						Color = Theme.colors.pinkText,
						Size = UDim2.new(1, 0, 0, 64),
						Position = UDim2.fromOffset(0, 38),
					}),
				},
			}),

			SpinPicker(),

			Label({
				Text = "Hold to spin faster, let go to slow down.\nKeep the needle in the gold zone to count rotations!",
				Font = Theme.fonts.bodyBold,
				TextSize = 18,
				Color = Theme.colors.ink,
				Size = UDim2.fromOffset(CONTENT_WIDTH, 50),
				TextWrapped = true,
				LayoutOrder = 3,
			}),

			-- how the last spin went
			Label({
				Text = function()
					local result = spin.result()
					return if result then `{OUTCOME_TEXT[result.outcome]}  {gainText(result)}` else ""
				end,
				TextSize = 24,
				Color = Theme.colors.pinkText,
				LayoutOrder = 4,
				Visible = function()
					return spin.result() ~= nil
				end,
			}),

			Row({
				LayoutOrder = 5,
				center = true,
				children = {
					PillButton({
						text = "Start Spin",
						icon = "snowflake",
						style = Theme.candy.pink,
						width = 230,
						LayoutOrder = 1,
						onActivated = function()
							spin:start()
						end,
					}),
					PillButton({
						text = "Done",
						style = Theme.candy.ice,
						width = 150,
						LayoutOrder = 2,
						onActivated = function()
							spin:close()
						end,
					}),
				},
			}),
		},
	})
end

local function SpinHud()
	local untilStart = function()
		return spin.startsAt() - SyncedClock()
	end

	-- holding a finger anywhere on the screen holds the button, for touch
	local holdArea = create("TextButton")({
		Name = "HoldArea",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	})
	cleanup(SpinInput.bindButton(holdArea))

	return create("Frame")({
		Name = "SpinHud",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),

		holdArea,

		SpinTrack(),

		-- "3, 2, 1" and then the result, in the middle of the screen
		AutoScaledFrame({
			Name = "Middle",
			Size = UDim2.fromOffset(560, 200),
			Position = UDim2.fromScale(0.5, 0.4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Visible = function()
				-- a competition's score takes over the middle of the screen
				if PerformanceServiceClient.results() ~= nil then
					return false
				end
				return spin.phase() == "result" or untilStart() > 0
			end,
			children = {
				Label({
					Text = function()
						local result = spin.result()
						if spin.phase() == "result" and result then
							return OUTCOME_TEXT[result.outcome]
						end
						return tostring(math.ceil(math.max(untilStart(), 0)))
					end,
					TextSize = 100,
					Color = Theme.colors.white,
					StrokeColor = Theme.candy.pink.textStroke,
					StrokeThickness = 6,
					Size = UDim2.new(1, 0, 0, 120),
				}),
				Label({
					Text = function()
						local result = spin.result()
						return if spin.phase() == "result" and result then gainText(result) else ""
					end,
					TextSize = 40,
					Color = Theme.colors.white,
					StrokeColor = Theme.candy.gold.textStroke,
					StrokeThickness = 4,
					Size = UDim2.new(1, 0, 0, 50),
					Position = UDim2.fromOffset(0, 124),
				}),
			},
		}),
	})
end

return function()
	return {
		show(function()
			return spin.pad() ~= nil and spin.phase() == "idle"
		end, SpinPanel),
		show(function()
			return spin.phase() ~= "idle"
		end, SpinHud),
	}
end
