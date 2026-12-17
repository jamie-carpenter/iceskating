-- Choreo station window: the skater's routine (its jumps, then its spins) and every trick, each
-- either taught by their coaches (and so addable) or locked until they hire the coach who teaches
-- it. Taking a trick out of the routine leaves a gap to fill; once every slot is full the routine
-- is saved.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CandyPanel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local ChoreoServiceClient = require(ReplicatedStorage.Source.Features.Choreo.ChoreoServiceClient)
local CoachCatalog = require(ReplicatedStorage.Source.Features.Coach.CoachCatalog)
local Icon = require(ReplicatedStorage.Source.Features.App.UI.Components.Icon)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local SmallButton = require(ReplicatedStorage.Source.Features.App.UI.Components.SmallButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)
local Vide = require(ReplicatedStorage.Packages.Vide)
local WardrobeWidgets = require(ReplicatedStorage.Source.Features.Wardrobe.UI.WardrobeWidgets)

local create = Vide.create
local effect = Vide.effect
local show = Vide.show
local source = Vide.source
local untrack = Vide.untrack

local Chip = WardrobeWidgets.Chip
local Row = WardrobeWidgets.Row
local Section = WardrobeWidgets.Section

local LENGTH = TrickCatalog.routineLength()
local LIST_HEIGHT = 220
local ROW_HEIGHT = 60
local SCROLLBAR = 8
local DISABLED_TEXT = Theme.colors.inkSoft

local choreo = ChoreoServiceClient

-- A routine being edited: a trick id per slot, or false for a gap.
type Draft = { string | false }

-- Difficulty as a star and a number.
local function Difficulty(props: {
	difficulty: () -> number,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Visible: (() -> boolean)?,
})
	return create("Frame")({
		Name = "Difficulty",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		Visible = props.Visible or true,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 3),
		}),
		Icon({ icon = "star", size = 16, LayoutOrder = 1 }),
		Label({
			Text = function()
				return tostring(props.difficulty())
			end,
			Font = Theme.fonts.bodyBold,
			TextSize = 15,
			Color = Theme.colors.inkSoft,
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = 2,
		}),
	})
end

local function TrickRow(trick: TrickCatalog.Trick, draft: () -> Draft, add: (string) -> ())
	local unlocked = function()
		return trick.coach <= choreo.coachLevel()
	end
	local inRoutine = function()
		return table.find(draft(), trick.id) ~= nil
	end
	-- an empty slot of this trick's kind to put it in
	local hasRoom = function()
		for index, id in draft() do
			if id == false and TrickCatalog.slotKind(index) == trick.kind then
				return true
			end
		end
		return false
	end

	return CandyPanel({
		Name = trick.id,
		Size = UDim2.new(1, -SCROLLBAR - 4, 0, ROW_HEIGHT),
		Style = Theme.candy.white,
		CornerRadius = UDim.new(0, 20),
		Shadow = 4,
		Gloss = false,
		children = {
			Label({
				Text = trick.name,
				TextSize = 22,
				Color = function()
					return if unlocked() then Theme.colors.ink else DISABLED_TEXT
				end,
				Position = UDim2.fromOffset(14, 8),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Label({
				Text = trick.kind,
				Font = Theme.fonts.bodyBold,
				TextSize = 16,
				Color = Theme.colors.inkSoft,
				Position = UDim2.fromOffset(14, 34),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Difficulty({
				difficulty = function()
					return trick.difficulty
				end,
				Position = UDim2.fromOffset(62, 33),
			}),

			SmallButton({
				text = function()
					if not unlocked() then
						return CoachCatalog.get(trick.coach).title
					end
					return if inRoutine() then "Added" else "Add"
				end,
				-- locked until the coach who teaches it is hired
				icon = function()
					return if unlocked() then nil else "lock"
				end,
				color = Theme.colors.sky,
				width = 150,
				height = 38,
				textSize = 17,
				Position = UDim2.new(1, -10, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				enabled = function()
					return unlocked() and not inRoutine() and hasRoom()
				end,
				onActivated = function()
					add(trick.id)
				end,
			}),
		},
	})
end

-- A routine slot: its trick, or a gap to fill. Tapping a filled slot takes the trick out.
local function Slot(index: number, draft: () -> Draft, remove: (number) -> (), width: number)
	local kind = TrickCatalog.slotKind(index)
	local trick = function(): TrickCatalog.Trick?
		local id = draft()[index]
		return if id then TrickCatalog.get(id) else nil
	end
	return Chip({
		size = Vector2.new(width, 84),
		LayoutOrder = index,
		selected = function()
			return trick() ~= nil
		end,
		onActivated = function()
			if trick() then
				remove(index)
			end
		end,
		children = {
			create("UIPadding")({ PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
			Label({
				Text = function()
					local t = trick()
					return if t then t.name else kind
				end,
				Color = function()
					return if trick() then Theme.candy.pink.text else DISABLED_TEXT
				end,
				StrokeColor = function()
					return if trick() then Theme.candy.pink.textStroke else nil
				end,
				StrokeThickness = 3,
				TextSize = 19,
				TextWrapped = true,
				Size = UDim2.new(1, 0, 0, 48),
				Position = UDim2.fromOffset(0, 6),
			}),
			Difficulty({
				difficulty = function()
					local t = trick()
					return if t then t.difficulty else 0
				end,
				Position = UDim2.new(0.5, 0, 1, -26),
				AnchorPoint = Vector2.new(0.5, 0),
				Visible = function()
					return trick() ~= nil
				end,
			}),
			Label({
				Text = "Empty",
				Font = Theme.fonts.bodyBold,
				TextSize = 15,
				Color = Theme.colors.inkSoft,
				Size = UDim2.new(1, 0, 0, 20),
				Position = UDim2.new(0, 0, 1, -26),
				Visible = function()
					return trick() == nil
				end,
			}),
		},
	})
end

local function Panel()
	-- the routine being edited; follows the saved routine whenever that changes
	local draft = source({} :: Draft)
	effect(function()
		local saved = choreo.routine()
		local level = choreo.coachLevel()
		draft(untrack(function()
			return TrickCatalog.resolveRoutine(saved, level) :: Draft
		end))
	end)

	local function filled(routine: Draft): boolean
		for index = 1, LENGTH do
			if not routine[index] then
				return false
			end
		end
		return true
	end

	local function add(id: string)
		local trick = TrickCatalog.get(id)
		local current = draft()
		if not trick or table.find(current, id) then
			return
		end
		local nextRoutine = table.clone(current)
		for index = 1, LENGTH do
			if not nextRoutine[index] and TrickCatalog.slotKind(index) == trick.kind then
				nextRoutine[index] = id
				break
			end
		end
		draft(nextRoutine)
		if filled(nextRoutine) then
			choreo:setRoutine(nextRoutine :: { any })
		end
	end

	local function remove(index: number)
		local nextRoutine = table.clone(draft())
		nextRoutine[index] = false
		draft(nextRoutine)
	end

	local gap = WardrobeWidgets.ROW_GAP
	local jumpWidth = (WardrobeWidgets.CONTENT_WIDTH - gap * (TrickCatalog.ROUTINE_JUMPS - 1)) / TrickCatalog.ROUTINE_JUMPS
	local spinWidth = (WardrobeWidgets.CONTENT_WIDTH - gap * (TrickCatalog.ROUTINE_SPINS - 1)) / TrickCatalog.ROUTINE_SPINS
	local jumpSlots, spinSlots = {}, {}
	for index = 1, LENGTH do
		if TrickCatalog.slotKind(index) == "Jump" then
			table.insert(jumpSlots, Slot(index, draft, remove, jumpWidth))
		else
			table.insert(spinSlots, Slot(index, draft, remove, spinWidth))
		end
	end

	local rows = {}
	for index, trick in TrickCatalog.tricks do
		local row = TrickRow(trick, draft, add)
		row.LayoutOrder = index
		rows[index] = row
	end

	return WardrobeWidgets.SidePanel({
		Name = "Choreo",
		title = "Choreography",
		children = {
			Section({ title = "Your Jumps", LayoutOrder = 1, children = jumpSlots }),
			Section({ title = "Your Spins", LayoutOrder = 2, children = spinSlots }),
			Label({
				Text = function()
					return if filled(draft())
						then "Tap a trick in your routine to swap it out"
						else "Fill every slot to save your routine"
				end,
				Font = Theme.fonts.bodyBold,
				TextSize = 17,
				Color = Theme.colors.inkSoft,
				LayoutOrder = 3,
			}),

			Section({
				title = "Tricks",
				LayoutOrder = 4,
				children = {
					create("ScrollingFrame")({
						Name = "List",
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Size = UDim2.new(1, 0, 0, LIST_HEIGHT),
						CanvasSize = UDim2.new(),
						AutomaticCanvasSize = Enum.AutomaticSize.Y,
						ScrollBarThickness = SCROLLBAR,
						ScrollBarImageColor3 = Theme.colors.ink,
						ScrollingDirection = Enum.ScrollingDirection.Y,

						create("UIListLayout")({
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 8),
						}),
						create("UIPadding")({ PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) }),
						rows,
					}),
				},
			}),

			Row({
				LayoutOrder = 100,
				center = true,
				children = {
					PillButton({
						text = "Done",
						style = Theme.candy.ice,
						onActivated = function()
							choreo:close()
						end,
					}),
				},
			}),
		},
	})
end

return function()
	return show(choreo.station, Panel)
end
