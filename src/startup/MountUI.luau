local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RootUI = require(ReplicatedStorage.Source.Features.App.UI.RootUI)
local Vide = require(ReplicatedStorage.Packages.Vide)
local create = Vide.create

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

return function()
	Vide.mount(function()
		return create("ScreenGui")({
			Name = "Vide",
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			ClipToDeviceSafeArea = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,

			RootUI(),
		})
	end, playerGui)
end
