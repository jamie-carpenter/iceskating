-- First-join screen: pick a skater body. Covers the screen until the pick is saved; players who
-- picked before never see it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local AvatarCatalog = require(ReplicatedStorage.Source.Features.Avatar.AvatarCatalog)
local AvatarServiceClient = require(ReplicatedStorage.Source.Features.Avatar.AvatarServiceClient)
local Label = require(ReplicatedStorage.Source.Features.App.UI.Components.Label)
local Panel = require(ReplicatedStorage.Source.Features.App.UI.Components.Panel)
local PillButton = require(ReplicatedStorage.Source.Features.App.UI.Components.PillButton)
local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create
local show = Vide.show

local CARD_SIZE = Vector2.new(300, 440)
local PREVIEW_HEIGHT = 320

local avatar = AvatarServiceClient

-- A live 3D preview of a body's rig.
local function Preview(body: AvatarCatalog.BodyType)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local viewport = create("ViewportFrame")({
		Name = "Preview",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, PREVIEW_HEIGHT),
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1),
		LayoutOrder = 1,
	})
	camera.Parent = viewport

	task.spawn(function()
		local rigs = ReplicatedStorage:WaitForChild(AvatarCatalog.RIGS_FOLDER)
		local source = rigs:WaitForChild(body.rig) :: Model
		local model = source:Clone()
		-- facing the camera, turned a little for depth
		model:PivotTo(CFrame.Angles(0, math.rad(20), 0))
		model.Parent = viewport
		local cframe, size = model:GetBoundingBox()
		local distance = size.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2) * 1.15
		camera.CFrame = CFrame.lookAt(cframe.Position + Vector3.new(0, 0, -distance), cframe.Position)
	end)

	return viewport
end

local function Card(body: AvatarCatalog.BodyType, order: number)
	local isPending = function()
		return avatar.pending() == body.id
	end
	return Panel({
		Name = body.name,
		Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y),
		LayoutOrder = order,
		Padding = 16,
		Color = function()
			return if isPending() then Theme.colors.ice else Theme.colors.cream
		end,
		children = {
			create("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 10),
			}),
			Preview(body),
			PillButton({
				text = function()
					return if isPending() then "..." else body.name
				end,
				width = CARD_SIZE.X - 64,
				style = Theme.candy.pink,
				LayoutOrder = 2,
				onActivated = function()
					avatar:choose(body.id)
				end,
			}),
		},
	})
end

local function Picker()
	local cards = {}
	for index, body in AvatarCatalog.bodyTypes do
		cards[index] = Card(body, index)
	end

	return create("Frame")({
		Name = "AvatarPicker",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.sky,
		ZIndex = 100,

		create("UIGradient")({
			Color = ColorSequence.new(Theme.colors.sky, Theme.colors.ice),
			Rotation = 90,
		}),

		-- laid out at the reference screen size and scaled to fit, centered
		AutoScaledFrame({
			Size = UDim2.fromOffset(1500, 803),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			children = {
				create("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 28),
				}),
				Label({
					Text = "Choose your skater",
					TextSize = 64,
					Color = Theme.colors.white,
					StrokeColor = Theme.colors.ink,
					StrokeThickness = 4,
					LayoutOrder = 1,
				}),
				create("Frame")({
					Name = "Cards",
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(0, CARD_SIZE.Y),
					AutomaticSize = Enum.AutomaticSize.X,
					LayoutOrder = 2,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 40),
					}),
					cards,
				}),
				Label({
					Text = "Your pick is saved for next time",
					Font = Theme.fonts.bodyBold,
					TextSize = 24,
					Color = Theme.colors.ink,
					LayoutOrder = 3,
				}),
			},
		}),
	})
end

return function()
	return show(function()
		return avatar.bodyType() == ""
	end, Picker)
end
