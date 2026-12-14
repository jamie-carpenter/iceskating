local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountUI = require(script.Parent.MountUI)
local SkatingServiceClient = require(ReplicatedStorage.Source.Features.Skating.SkatingServiceClient)
local SoundPlayer = require(ReplicatedStorage.Source.Core.Platform.SoundPlayer)
local Sounds = require(ReplicatedStorage.Source.Game.Assets.Sounds)

task.spawn(SoundPlayer.preload, Sounds)

-- Requiring Data starts the DataServiceTyped client mirror (yields until the profile arrives)
require(ReplicatedStorage.Source.Game.Data)

SkatingServiceClient:init()
MountUI()
