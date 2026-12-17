-- Client half of rounds: mirrors the round's state for the UI (phase, timer, theme vote, line-up,
-- the skater being rated, results) and sends this player's theme vote and star ratings.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BroadcastCamera = require(ReplicatedStorage.Source.Features.Performance.BroadcastCamera)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local Networker = require(ReplicatedStorage.Packages.Networker)
local ResultsShow = require(ReplicatedStorage.Source.Features.Round.ResultsShow)
local WatchCamera = require(ReplicatedStorage.Source.Features.Performance.WatchCamera)
local Vide = require(ReplicatedStorage.Packages.Vide)

local player = Players.LocalPlayer

export type Phase = "Waiting" | "Intermission" | "ThemeVote" | "Prep" | "Performances" | "Results"

export type ThemeOption = { id: string, name: string, cue: string, votes: number? }

export type ResultRow = {
	name: string,
	userId: number?,
	place: number,
	technical: number,
	stars: number,
	total: number,
	gold: number?,
}

export type State = {
	phase: Phase,
	-- server time the phase started, and ends (0 when it has no timer)
	startedAt: number,
	endsAt: number,
	themeOptions: { ThemeOption },
	theme: ThemeOption?,
	lineup: { string },
	currentIndex: number,
	-- the skater being rated, and when their star vote is open
	current: {
		performanceId: string,
		name: string,
		userId: number?,
		voteOpens: number,
		voteCloses: number,
	}?,
	results: { ResultRow }?,
}

local RoundServiceClient = {}

RoundServiceClient.state = Vide.source({
	phase = "Waiting",
	startedAt = 0,
	endsAt = 0,
	themeOptions = {},
	lineup = {},
	currentIndex = 0,
} :: State)
-- which theme option I voted for, this vote
RoundServiceClient.myTheme = Vide.source(nil :: number?)
-- my star rating of each performance, by its id
RoundServiceClient.myStars = Vide.source({} :: { [string]: number })

function RoundServiceClient.init(self: RoundServiceClient): ()
	self.networker = Networker.client.new("RoundService", self)
	local state = self.networker:fetch("getRoundState")
	if state then
		self:onRoundState(state)
	end
end

-- Server: the round changed.
function RoundServiceClient.onRoundState(self: RoundServiceClient, state: State): ()
	if state.phase ~= "ThemeVote" then
		self.myTheme(nil)
	end
	-- from the first routine to the end of the results the camera stays on the broadcast: a wide
	-- shot of the rink between routines, which glides into each skater and on to the podium
	local broadcasting = state.phase == "Performances" or state.phase == "Results"
	local rink = CollectionService:GetTagged(GameConfig.performance.rinkTag)[1]
	if broadcasting and not self.broadcasting and rink and rink:IsA("BasePart") then
		self.broadcasting = true
		BroadcastCamera.setStandby(WatchCamera.wideShot(rink))
	end

	-- the results reveal runs once per Results phase
	local showing = self.stopResultsShow ~= nil
	if state.phase == "Results" and state.results and not showing then
		self.stopResultsShow = ResultsShow.start(state.startedAt, #state.results)
	elseif state.phase ~= "Results" and showing then
		(self.stopResultsShow :: () -> ())()
		self.stopResultsShow = nil
	end

	-- after the results, the camera goes back to the player
	if not broadcasting and self.broadcasting then
		self.broadcasting = false
		BroadcastCamera.setStandby(nil)
	end
	self.state(state)
end

function RoundServiceClient.voteTheme(self: RoundServiceClient, choice: number): ()
	self.myTheme(choice)
	self.networker:fire("voteTheme", choice)
end

-- Whether to offer testers a way past dress-up (never outside Studio).
function RoundServiceClient.canSkipPrep(self: RoundServiceClient): boolean
	return GameConfig.round.testSkip and RunService:IsStudio() and self.state().phase == "Prep"
end

function RoundServiceClient.skipPrep(self: RoundServiceClient): ()
	self.networker:fire("skipPrep")
end

-- Rates the current skater.
function RoundServiceClient.rate(self: RoundServiceClient, stars: number): ()
	local current = self.state().current
	if not current then
		return
	end
	local mine = table.clone(self.myStars())
	mine[current.performanceId] = stars
	self.myStars(mine)
	self.networker:fire("vote", current.performanceId, stars)
end

-- Whether I'm the skater being rated (so I can't vote).
function RoundServiceClient.isMyTurn(self: RoundServiceClient): boolean
	local current = self.state().current
	return current ~= nil and current.userId == player.UserId
end

type RoundServiceClient = typeof(RoundServiceClient) & {
	networker: Networker.Client,
	stopResultsShow: (() -> ())?,
	broadcasting: boolean?,
}

return RoundServiceClient :: RoundServiceClient
