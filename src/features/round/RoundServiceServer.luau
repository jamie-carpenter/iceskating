-- Runs the rounds, over and over: a short break, a vote between three themes, dress-up (everyone is
-- sent to the dressing room in a fresh outfit, and it locks when time is up), then each skater's
-- turn on the competition rink to the round's song with everyone lined up watching, then results.
-- Anyone mid-practice is called off it when they're gathered or their turn comes. During the last seconds of each routine and a
-- moment after, everyone but the skater rates it 1 to 5 stars. A skater's final score blends the
-- technical score (how their jumps landed and how much they spun) with the lobby's stars; placings
-- earn gold (a share of their coach's reward). Bot skaters join every round, for testing judging.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local AvatarCatalog = require(ReplicatedStorage.Source.Features.Avatar.AvatarCatalog)
local CharacterMakeupServer = require(ServerScriptService.Features.Wardrobe.CharacterMakeupServer)
local CharacterOutfitServer = require(ServerScriptService.Features.Wardrobe.CharacterOutfitServer)
local CharacterUtils = require(ReplicatedStorage.Source.Core.Util.CharacterUtils)
local CoachCatalog = require(ReplicatedStorage.Source.Features.Coach.CoachCatalog)
local Data = require(ReplicatedStorage.Source.Game.Data)
local GameConfig = require(ReplicatedStorage.Source.Game.GameConfig)
local MakeupCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.MakeupCatalog)
local Networker = require(ReplicatedStorage.Packages.Networker)
local OutfitCatalog = require(ReplicatedStorage.Source.Features.Wardrobe.OutfitCatalog)
local PerformanceServiceServer = require(ServerScriptService.Features.Performance.PerformanceServiceServer)
local RevealTimeline = require(ReplicatedStorage.Source.Features.Round.RevealTimeline)
local RoundThemes = require(ReplicatedStorage.Source.Features.Round.RoundThemes)
local SongCatalog = require(ReplicatedStorage.Source.Game.Assets.SongCatalog)
local SpinServiceServer = require(ServerScriptService.Features.Spin.SpinServiceServer)
local TrickCatalog = require(ReplicatedStorage.Source.Features.Choreo.TrickCatalog)
local WardrobeServiceServer = require(ServerScriptService.Features.Wardrobe.WardrobeServiceServer)

local CONFIG = GameConfig.round
local OUTCOME_MULTIPLIER = GameConfig.performance.outcomeMultiplier

local THEME_OPTIONS = 3
-- stars a skater gets when nobody voted
local NEUTRAL_STARS = 3
local BOT_NAMES = { "Skater Bot", "Bot Bella", "Bot Blade" }
-- Roblox's stock R15 idle
local BOT_IDLE_ANIMATION = "rbxassetid://507766388"
-- watchers stand in rows this many across along the near side of the rink, this far apart
local STAND_COLUMNS = 8
local STAND_SPACING = 3.5
-- chance a bot leaves off the theme's headwear
local BOT_BARE_HEAD = 0.4
-- seconds to wait for a skater to come off a practice rink
local FREE_UP_TIMEOUT = 6
-- the podium on the ice for the results, by place: how far along the rink from its centre (2nd on
-- the watchers' left), how tall, and its colour
local PODIUM_STEPS = {
	{ x = 0, height = 3, color = Color3.fromHex("FFC83D") },
	{ x = 5, height = 2, color = Color3.fromHex("C9D2DC") },
	{ x = -5, height = 1.2, color = Color3.fromHex("E0A070") },
}
local PODIUM_WIDTH = 4.6
local PODIUM_NAME = "RoundPodium"

export type Phase = "Waiting" | "Intermission" | "ThemeVote" | "Prep" | "Performances" | "Results"

-- A skater in this round's line-up.
type Entry = {
	name: string,
	player: Player?,
	bot: Model?,
	-- once skated
	performed: boolean,
	technical: number,
	stars: number,
	votes: number,
	total: number,
}

export type ResultRow = {
	name: string,
	userId: number?,
	place: number,
	technical: number,
	stars: number,
	total: number,
	gold: number?,
}

local RoundServiceServer = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- 0 to 100: how well the jumps landed and how much the spins turned, weighted by difficulty.
local function technicalScore(performance: PerformanceServiceServer.Performance): number
	local earned, possible = 0, 0
	for index, segment in performance.chart.segments do
		local difficulty = if segment.trick then segment.trick.difficulty else 1
		if segment.kind == "Jump" then
			possible += difficulty
			earned += difficulty * (OUTCOME_MULTIPLIER[performance.outcomes[index] or "Fall"] or 0)
		elseif segment.kind == "Spin" then
			possible += difficulty
			earned += difficulty * math.min((performance.rotations[index] or 0) / CONFIG.fullSpin, 1)
		end
	end
	return if possible > 0 then math.round(100 * earned / possible) else 0
end

function RoundServiceServer.init(self: RoundServiceServer): ()
	self.networker =
		Networker.server.new("RoundService", self, { self.getRoundState, self.voteTheme, self.vote, self.skipPrep })
	self.phase = "Waiting" :: Phase
	self.endsAt = 0
	self.startedAt = 0
	self.themeOptions = {}
	self.themeVotes = {}
	self.theme = nil
	self.songId = nil
	self.roster = {}
	self.currentIndex = 0
	self.current = nil
	self.votes = {}
	self.results = nil
	self.joinedAt = {}
	-- players who were left out of the last round's line-up go first in the next
	self.waiting = {}
	self.bots = {}
	self.botHomes = {}

	for _, player in Players:GetPlayers() do
		self.joinedAt[player] = now()
	end
	Players.PlayerAdded:Connect(function(player)
		self.joinedAt[player] = now()
		self:_broadcast()
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.joinedAt[player] = nil
		self.themeVotes[player] = nil
		self.waiting[player] = nil
	end)

	if not CONFIG.enabled then
		return
	end
	task.spawn(function()
		for i = 1, CONFIG.bots do
			local bot = self:_makeBot(i)
			if bot then
				table.insert(self.bots, bot)
			end
		end
		while true do
			local ok, err = pcall(function()
				self:_runRound()
			end)
			if not ok then
				warn(`Round failed: {err}`)
				task.wait(2)
			end
		end
	end)
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- A spot by the dressing-room spawn, spread out from the others.
local function dressingSpot(index: number): CFrame
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true) :: SpawnLocation?
	local centre = if spawn then spawn.Position + Vector3.new(0, spawn.Size.Y / 2, 0) else Vector3.zero
	-- a spiral, so any number of skaters fit
	local angle = index * 2.4
	local radius = 4 + 1.5 * math.sqrt(index)
	local at = centre + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	return CFrame.lookAt(at, Vector3.new(centre.X, at.Y, centre.Z))
end

-- A spot in the rows along the near side of the competition rink, facing the ice.
local function standSpot(index: number): CFrame
	local rink = PerformanceServiceServer.getCompetitionRink()
	if not rink then
		return dressingSpot(index)
	end
	local column = (index - 1) % STAND_COLUMNS
	local row = (index - 1) // STAND_COLUMNS
	local x = (column - (STAND_COLUMNS - 1) / 2) * STAND_SPACING
	local at = rink.CFrame * CFrame.new(x, rink.Size.Y / 2, -rink.Size.Z / 2 - 4 - row * 3)
	return CFrame.lookAt(at.Position, at.Position + rink.CFrame.LookVector * -1)
end

-- Where to pivot `character` so it stands on `spot`.
local function standingAt(character: Model, spot: CFrame): CFrame?
	local humanoid = character:FindFirstChildWhichIsA("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return CharacterUtils.standingPivot(character, spot)
end

-- An outfit in the theme's colours: a random top, bottom, skates and hairstyle, and often the
-- theme's headwear.
local function themedOutfit(rng: Random, style: RoundThemes.ThemeStyle): OutfitCatalog.Outfit
	local outfit = {}
	for _, slot in OutfitCatalog.slots do
		local items = OutfitCatalog.itemsForSlot(slot)
		if slot == "Headwear" then
			if #style.headwear == 0 or rng:NextNumber() < BOT_BARE_HEAD then
				continue
			end
			items = { OutfitCatalog.getItem(pick(rng, style.headwear)) :: OutfitCatalog.Item }
		end
		local item = pick(rng, items)
		if item.palette == "hair" then
			local textures = OutfitCatalog.getPalette(item).textures
			outfit[slot] = { item = item.id, color = pick(rng, style.hairColors), texture = pick(rng, textures).id }
		else
			outfit[slot] = { item = item.id, color = pick(rng, style.colors), texture = pick(rng, style.textures) }
		end
	end
	return outfit
end

-- A bot skater standing by the competition rink: one of the skater bodies players pick from
-- (AvatarCatalog), taking turns between them.
function RoundServiceServer._makeBot(self: RoundServiceServer, index: number): Model?
	local body = AvatarCatalog.bodyTypes[(index - 1) % #AvatarCatalog.bodyTypes + 1]
	local rigs = ReplicatedStorage:FindFirstChild(AvatarCatalog.RIGS_FOLDER)
	local rig = rigs and rigs:FindFirstChild(body.rig)
	if not rig or not rig:IsA("Model") then
		warn(`No rig named {body.rig} in ReplicatedStorage.{AvatarCatalog.RIGS_FOLDER} for the bots`)
		return nil
	end
	local bot = rig:Clone()
	bot.Name = BOT_NAMES[(index - 1) % #BOT_NAMES + 1]
	for _, part in bot:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	local humanoid = bot:FindFirstChildWhichIsA("Humanoid")
	if humanoid then
		humanoid.DisplayName = bot.Name
	end
	local rink = PerformanceServiceServer.getCompetitionRink()
	local stand = if rink
		then rink.CFrame * CFrame.new(26 + index * 4, rink.Size.Y / 2, -rink.Size.Z / 2 - 7)
		else CFrame.identity
	local spot = CFrame.lookAt(stand.Position, stand.Position + Vector3.new(0, 0, 1))
	bot:PivotTo(CharacterUtils.standingPivot(bot, spot) or spot)
	bot.Parent = workspace
	self.botHomes[bot] = bot:GetPivot()

	-- breathing on the spot rather than a T-pose (players get this from their Animate script)
	if humanoid then
		local animator = humanoid:FindFirstChildWhichIsA("Animator") or Instance.new("Animator")
		animator.Parent = humanoid
		local idle = Instance.new("Animation")
		idle.AnimationId = BOT_IDLE_ANIMATION
		local track = animator:LoadAnimation(idle)
		track.Looped = true
		track:Play()
	end
	return bot
end

-- Everything clients need about the round right now.
function RoundServiceServer.getRoundState(self: RoundServiceServer, _player: Player?)
	local tally = {}
	for _, choice in self.themeVotes do
		tally[choice] = (tally[choice] or 0) + 1
	end
	local options = {}
	for i, theme in self.themeOptions do
		options[i] = { id = theme.id, name = theme.name, cue = theme.cue, votes = tally[i] or 0 }
	end
	local lineup = {}
	for i, entry in self.roster do
		lineup[i] = entry.name
	end
	return {
		phase = self.phase,
		endsAt = self.endsAt,
		startedAt = self.startedAt,
		themeOptions = options,
		theme = self.theme and { id = self.theme.id, name = self.theme.name, cue = self.theme.cue },
		lineup = lineup,
		currentIndex = self.currentIndex,
		current = self.current,
		results = self.results,
	}
end

function RoundServiceServer._broadcast(self: RoundServiceServer): ()
	self.networker:fireAll("onRoundState", self:getRoundState(nil))
end

function RoundServiceServer._setPhase(self: RoundServiceServer, phase: Phase, duration: number?): ()
	self.phase = phase
	self.startedAt = now()
	self.endsAt = if duration then self.startedAt + duration else 0
	self:_broadcast()
end

-- Waits until the phase's time is up.
function RoundServiceServer._waitPhase(self: RoundServiceServer): ()
	while now() < self.endsAt do
		task.wait(0.2)
	end
end

-- Calls off whatever practice `player` is in the middle of (a jump practice or a spin), and waits
-- until they're off the practice rink.
function RoundServiceServer._freeUp(_self: RoundServiceServer, player: Player): ()
	SpinServiceServer:cancel(player)
	PerformanceServiceServer:stopPractice(player)
	local waited = 0
	while PerformanceServiceServer:isPerforming(player) and waited < FREE_UP_TIMEOUT do
		waited += task.wait(0.2)
	end
end

-- Calls everyone off what they're doing and stands each at `spotFor(their index)`. Waits until
-- they're all there, so nothing after this starts while someone is still practising.
function RoundServiceServer._gather(self: RoundServiceServer, spotFor: (number) -> CFrame): ()
	local moving = 0
	for index, player in Players:GetPlayers() do
		moving += 1
		task.spawn(function()
			self:_freeUp(player)
			local character = player.Character
			local pivot = if character then standingAt(character, spotFor(index)) else nil
			if character and pivot then
				character:PivotTo(pivot)
			end
			moving -= 1
		end)
	end
	local waited = 0
	while moving > 0 and waited < FREE_UP_TIMEOUT do
		waited += task.wait()
	end
end

-- Opens or closes jump and spin practice to everyone.
local function setPracticeOpen(open: boolean)
	PerformanceServiceServer.practiceOpen = open
	SpinServiceServer.practiceOpen = open
end

-- Client: end dress-up now. For testing only: it does nothing outside Studio.
function RoundServiceServer.skipPrep(self: RoundServiceServer, _player: Player): ()
	if CONFIG.testSkip and RunService:IsStudio() and self.phase == "Prep" then
		self.endsAt = now()
		self:_broadcast()
	end
end

-- Dresses the bots for the theme (or, without one, takes it all off).
function RoundServiceServer._dressBots(self: RoundServiceServer, rng: Random, theme: RoundThemes.RoundTheme?): ()
	for _, bot in self.bots do
		local outfit = if theme then themedOutfit(rng, theme.style) else {}
		local look = if theme then MakeupCatalog.getLook(theme.style.makeup) else nil
		CharacterOutfitServer.apply(bot, outfit)
		CharacterMakeupServer.apply(bot, if look then look.makeup else {})
	end
end

-- Client: vote for theme option `choice` (1 to 3).
function RoundServiceServer.voteTheme(self: RoundServiceServer, player: Player, choice: unknown): ()
	if self.phase ~= "ThemeVote" or type(choice) ~= "number" or not self.themeOptions[choice] then
		return
	end
	self.themeVotes[player] = choice
	self:_broadcast()
end

-- Client: rate the current skater `stars` (1 to 5) while the vote is open.
function RoundServiceServer.vote(self: RoundServiceServer, player: Player, performanceId: unknown, stars: unknown): ()
	local current = self.current
	if self.phase ~= "Performances" or not current or current.performanceId ~= performanceId then
		return
	end
	if current.userId == player.UserId or type(stars) ~= "number" then
		return
	end
	local t = now()
	if t < current.voteOpens or t > current.voteCloses then
		return
	end
	self.votes[player] = math.clamp(math.round(stars), 1, 5)
end

function RoundServiceServer._runRound(self: RoundServiceServer): ()
	self.results = nil
	self.roster = {}
	self.currentIndex = 0
	self.current = nil
	setPracticeOpen(true)

	while #Players:GetPlayers() == 0 do
		self:_setPhase("Waiting")
		task.wait(1)
	end

	self:_setPhase("Intermission", CONFIG.intermission)
	self:_waitPhase()

	-- theme vote
	local rng = Random.new()
	self.themeOptions = RoundThemes.pick(rng, THEME_OPTIONS)
	self.themeVotes = {}
	self:_setPhase("ThemeVote", CONFIG.themeVote)
	self:_waitPhase()
	local tally = {}
	for _, choice in self.themeVotes do
		tally[choice] = (tally[choice] or 0) + 1
	end
	local best, winners = -1, {}
	for i = 1, #self.themeOptions do
		local count = tally[i] or 0
		if count > best then
			best, winners = count, { i }
		elseif count == best then
			table.insert(winners, i)
		end
	end
	self.theme = self.themeOptions[winners[rng:NextInteger(1, #winners)]]
	self.songId = SongCatalog.pick(rng, self.theme.id).id

	-- dress-up: everyone starts over in the dressing room
	WardrobeServiceServer:openSession()
	self:_dressBots(rng, nil)
	self:_gather(dressingSpot)
	self:_setPhase("Prep", CONFIG.prep)
	-- when it should end, even if a tester skips it
	local prepEnds = self.endsAt
	self:_waitPhase()
	-- locked in; the bots get dressed too
	setPracticeOpen(false)
	WardrobeServiceServer:closeSession()
	self:_dressBots(rng, self.theme)

	-- the line-up: players who were here in time (those left out last round first), then bots
	local eligible = {}
	for _, player in Players:GetPlayers() do
		local joined = self.joinedAt[player] or now()
		if joined <= prepEnds - CONFIG.lateJoin then
			table.insert(eligible, player)
		end
	end
	for i = #eligible, 2, -1 do
		local j = rng:NextInteger(1, i)
		eligible[i], eligible[j] = eligible[j], eligible[i]
	end
	table.sort(eligible, function(a, b)
		return (self.waiting[a] and 1 or 0) > (self.waiting[b] and 1 or 0)
	end)
	local roster = {}
	for i, player in eligible do
		if i <= CONFIG.maxPerformers then
			table.insert(roster, { name = player.DisplayName, player = player, performed = false, technical = 0, stars = 0, votes = 0, total = 0 })
			self.waiting[player] = nil
		else
			self.waiting[player] = true
		end
	end
	for _, bot in self.bots do
		local at = rng:NextInteger(1, #roster + 1)
		table.insert(roster, at, { name = bot.Name, bot = bot, performed = false, technical = 0, stars = 0, votes = 0, total = 0 })
	end
	self.roster = roster

	-- performances: everyone lines up by the rink to watch
	self:_gather(standSpot)
	self:_setPhase("Performances")
	for index, entry in roster do
		self.currentIndex = index
		self:_perform(entry)
	end
	self.current = nil

	-- results: the podium goes up and the top three step onto it as they're announced
	local ranked = self:_finishRound()
	self:_setPhase("Results", CONFIG.results)
	local endShow = self:_podiumShow(ranked)
	self:_waitPhase()
	endShow()
end

-- One skater's turn: their routine, the star vote, and their scores.
function RoundServiceServer._perform(self: RoundServiceServer, entry: Entry): ()
	-- the rink frees up a moment after the last skater leaves it
	local waitedFree = 0
	while PerformanceServiceServer:getShow() and waitedFree < 10 do
		waitedFree += task.wait(0.2)
	end
	local player = entry.player
	if player and not player.Parent then
		return
	end
	-- off the practice rink or spin pad if they wandered off to one; afterwards, back to the rows
	local returnTo: CFrame? = nil
	if player then
		self:_freeUp(player)
		local index = table.find(Players:GetPlayers(), player) or 1
		returnTo = if player.Character then standingAt(player.Character, standSpot(index)) else nil
	end

	local finished, completed = false, false
	local function onFinished(_performance, done)
		finished, completed = true, done
	end
	local performance
	if entry.bot then
		local routine = TrickCatalog.defaultRoutine()
		performance =
			PerformanceServiceServer:startBotRound(entry.bot, entry.name, routine, self.songId :: string, onFinished)
	elseif player then
		performance = PerformanceServiceServer:startRound(player, self.songId :: string, onFinished, returnTo)
	end
	if not performance then
		-- gone, or their character is: they miss their turn
		return
	end

	local ends = performance.startTime + performance.chart.length
	self.votes = {}
	self.current = {
		performanceId = performance.id,
		name = entry.name,
		userId = if player then player.UserId else nil,
		voteOpens = ends - CONFIG.voteBefore,
		voteCloses = ends + CONFIG.voteAfter,
	}
	self:_broadcast()

	-- until the vote closes and the skater is off the ice (sent back to their spot), so nothing
	-- after this (the next skater, the podium) is undone by that move
	local key = entry.bot or player
	while not finished or now() < self.current.voteCloses or PerformanceServiceServer:isPerforming(key :: any) do
		task.wait(0.2)
	end

	entry.performed = completed
	entry.technical = technicalScore(performance)
	local sum, count = 0, 0
	for _, stars in self.votes do
		sum += stars
		count += 1
	end
	entry.votes = count
	entry.stars = if count > 0 then sum / count else NEUTRAL_STARS
	local creative = (entry.stars - 1) / 4 * 100
	entry.total = math.round(CONFIG.technicalWeight * entry.technical + (1 - CONFIG.technicalWeight) * creative)
	self.current = nil
	self:_broadcast()
end

-- Places everyone who skated, and pays the players their gold.
function RoundServiceServer._finishRound(self: RoundServiceServer): { Entry }
	local ranked = {}
	for _, entry in self.roster do
		if entry.performed then
			table.insert(ranked, entry)
		end
	end
	table.sort(ranked, function(a, b)
		if a.total ~= b.total then
			return a.total > b.total
		end
		return a.technical > b.technical
	end)
	local rows = {}
	for place, entry in ranked do
		local gold: number? = nil
		local player = entry.player
		local data = if player then Data.server[player] else nil
		if data then
			local share = CONFIG.placeShare[math.min(place, #CONFIG.placeShare)]
			local reward = math.round(CoachCatalog.get(data.coachLevel()).reward * share)
			gold = reward
			data.currency(function(amount)
				return amount + reward
			end)
			data.competitionsCompleted(function(count)
				return count + 1
			end)
		end
		table.insert(rows, {
			name = entry.name,
			userId = if player then player.UserId else nil,
			place = place,
			technical = entry.technical,
			stars = math.round(entry.stars * 10) / 10,
			total = entry.total,
			gold = gold,
		})
	end
	self.results = rows
	return ranked
end

-- Builds the podium in the middle of the competition rink, facing the watchers. Returns it and the
-- spot on top of each step, by place.
local function buildPodium(rink: BasePart): (Model, { CFrame })
	local podium = Instance.new("Model")
	podium.Name = PODIUM_NAME
	local facing = rink.CFrame.LookVector
	local tops = {}
	for place, step in PODIUM_STEPS do
		local block = Instance.new("Part")
		block.Name = `Step{place}`
		block.Anchored = true
		block.Size = Vector3.new(PODIUM_WIDTH, step.height, PODIUM_WIDTH)
		block.CFrame = rink.CFrame * CFrame.new(step.x, rink.Size.Y / 2 + step.height / 2, 0)
		block.Color = step.color
		block.Material = Enum.Material.SmoothPlastic
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth

		-- the place on the front, toward the watchers
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Front
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = 50
		local number = Instance.new("TextLabel")
		number.BackgroundTransparency = 1
		number.Size = UDim2.fromScale(1, 1)
		number.Text = tostring(place)
		number.TextScaled = true
		number.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		number.TextColor3 = Color3.new(1, 1, 1)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = step.color:Lerp(Color3.new(0, 0, 0), 0.45)
		stroke.Parent = number
		number.Parent = face
		face.Parent = block

		block.Parent = podium
		local top = block.Position + Vector3.new(0, step.height / 2, 0)
		tops[place] = CFrame.lookAt(top, top + facing)
	end
	podium.Parent = workspace
	return podium, tops
end

-- The results show on the ice: the podium, and each of the top three stepping onto their step
-- (held there) as they're announced. Returns a function that takes it down and sends them back.
function RoundServiceServer._podiumShow(self: RoundServiceServer, ranked: { Entry }): () -> ()
	local rink = PerformanceServiceServer.getCompetitionRink()
	if not rink then
		return function() end
	end
	local podium, tops = buildPodium(rink)
	local ended = false
	-- who is up there, and whether their root was anchored before
	local onPodium: { [Model]: boolean } = {}
	for place = 1, math.min(#ranked, #PODIUM_STEPS) do
		local entry = ranked[place]
		task.delay(RevealTimeline.reveal[place], function()
			local character = if entry.player then entry.player.Character else entry.bot
			local pivot = if character then standingAt(character, tops[place]) else nil
			if ended or not character or not pivot then
				return
			end
			local root = character.PrimaryPart :: BasePart
			onPodium[character] = root.Anchored
			root.Anchored = true
			character:PivotTo(pivot)
		end)
	end
	return function()
		ended = true
		podium:Destroy()
		for character, wasAnchored in onPodium do
			local root = character.PrimaryPart
			if root then
				root.Anchored = wasAnchored
			end
			local home = self.botHomes[character]
			if home then
				character:PivotTo(home)
			end
		end
		-- the players back to the rows
		self:_gather(standSpot)
	end
end

type RoundServiceServer = typeof(RoundServiceServer) & {
	networker: Networker.Server,
	phase: Phase,
	endsAt: number,
	themeOptions: { RoundThemes.RoundTheme },
	themeVotes: { [Player]: number },
	theme: RoundThemes.RoundTheme?,
	songId: string?,
	roster: { Entry },
	currentIndex: number,
	current: {
		performanceId: string,
		name: string,
		userId: number?,
		voteOpens: number,
		voteCloses: number,
	}?,
	votes: { [Player]: number },
	results: { ResultRow }?,
	joinedAt: { [Player]: number },
	waiting: { [Player]: boolean },
	bots: { Model },
	botHomes: { [Model]: CFrame },
	startedAt: number,
}

return RoundServiceServer :: RoundServiceServer
