local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Data = require(ReplicatedStorage.Source.Game.Data)
local SkatingServiceServer = require(ServerScriptService.Features.Skating.SkatingServiceServer)

Data.server.Service:init()
SkatingServiceServer:init()
