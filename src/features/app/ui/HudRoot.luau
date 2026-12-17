-- Always-on HUD (Figma "HUD – Dressing Phase"): the coin counter in the top-right corner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoScaledFrame = require(ReplicatedStorage.Source.Core.UI.AutoScaledFrame)
local CurrencyPill = require(ReplicatedStorage.Source.Features.App.UI.Components.CurrencyPill)
local Data = require(ReplicatedStorage.Source.Game.Data)
local Vide = require(ReplicatedStorage.Packages.Vide)

local cleanup = Vide.cleanup
local source = Vide.source

return function()
	local coins = source(Data.client.currency())
	local disconnect = Data.client.currency.Changed(function(value)
		coins(value)
	end)
	cleanup(disconnect)

	return AutoScaledFrame({
		Name = "Hud",
		Size = UDim2.fromOffset(220, 60),
		Position = UDim2.new(1, -24, 0, 18),
		AnchorPoint = Vector2.new(1, 0),
		children = {
			CurrencyPill({
				icon = "coin",
				amount = function()
					return tostring(coins())
				end,
				width = 200,
				Position = UDim2.fromScale(1, 0),
				AnchorPoint = Vector2.new(1, 0),
			}),
		},
	})
end
