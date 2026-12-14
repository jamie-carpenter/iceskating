-- Fire-and-forget sound playback from a property table (see Game.Assets.Sounds).
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

export type SoundDef = { [string]: any }

local SoundPlayer = {}

-- Plays `def` in 2D, or positionally when `position` is given.
function SoundPlayer.play(def: SoundDef, position: Vector3?, overrides: { [string]: any }?): Sound
	local sound = Instance.new("Sound")
	for key, value in def do
		(sound :: any)[key] = value
	end
	if overrides then
		for key, value in overrides do
			(sound :: any)[key] = value
		end
	end

	if position then
		local holder = Instance.new("Attachment")
		holder.WorldPosition = position
		holder.Parent = workspace.Terrain
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 120
		sound.Parent = holder
		sound.Ended:Once(function()
			holder:Destroy()
		end)
	else
		sound.Parent = SoundService
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end

	sound:Play()
	return sound
end

-- Downloads every SoundId in a (nested) table of defs up front, so first plays start on time.
-- Yields until done.
function SoundPlayer.preload(defs: { [string]: any }): ()
	local ids = {}
	local function collect(node: { [string]: any })
		for key, value in node do
			if key == "SoundId" then
				table.insert(ids, value)
			elseif type(value) == "table" then
				collect(value)
			end
		end
	end
	collect(defs)
	ContentProvider:PreloadAsync(ids)
end

return SoundPlayer
