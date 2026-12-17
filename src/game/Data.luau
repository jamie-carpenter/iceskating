local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DataServiceTyped = require(ReplicatedStorage.Packages.DataServiceTyped)

-- Saved per player (ProfileStore). In Studio without DataStore access ProfileStore runs on mock
-- data, so everything works but nothing persists between sessions.
local template = {
	-- gold: earned by completing competitions, spent hiring coaches
	currency = 0,
	-- the skater body picked on first join (an AvatarCatalog id); "" until they pick
	bodyType = "",
	-- the skater's coach (a CoachCatalog level): which tricks they know and which competition is next
	coachLevel = 1,
	-- the trick ids the player performs, their jumps then their spins (TrickCatalog); empty until
	-- they set one (the starters are used)
	routine = {} :: { string },
	-- the three skills a skater trains to get competition ready (targets set by their coach):
	-- jumps from routines at jump practice, spins from the spin minigame, strength at the gym
	jumps = 0,
	spins = 0,
	strength = 0,
	-- competitions skated to the end
	competitionsCompleted = 0,
	settings = {
		music = true,
		sfx = true,
	},
}

export type Profile = typeof(template)

return DataServiceTyped({
	template = template,
	-- In Studio, give Workspace a "DontSaveData" attribute set to true to playtest on your real
	-- profile without saving anything back to it
	dontSave = RunService:IsStudio() and workspace:GetAttribute("DontSaveData") == true,
})
