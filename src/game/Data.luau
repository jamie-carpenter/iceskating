local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataServiceTyped = require(ReplicatedStorage.Packages.DataServiceTyped)

-- Saved per player (ProfileStore). In Studio without DataStore access ProfileStore runs on mock
-- data, so everything works but nothing persists between sessions.
local template = {
	currency = 0,
	settings = {
		music = true,
		sfx = true,
	},
}

export type Profile = typeof(template)

return DataServiceTyped({
	template = template,
})
