-- The skater bodies a player can pick from on first join. Everyone plays as one of these instead of
-- their own Roblox avatar, so outfits, hair and makeup always fit. Each body is a rigged R15 model
-- in ReplicatedStorage.AvatarRigs (kept in the place, not in code), so swapping in new body art
-- means replacing that model under the same name.
export type BodyType = {
	id: string,
	name: string,
	-- model name under ReplicatedStorage.AvatarRigs
	rig: string,
}

local AvatarCatalog = {}

AvatarCatalog.RIGS_FOLDER = "AvatarRigs"

AvatarCatalog.bodyTypes = {
	{ id = "female", name = "Female", rig = "Female" },
	{ id = "male", name = "Male", rig = "Male" },
} :: { BodyType }

function AvatarCatalog.get(id: string): BodyType?
	for _, body in AvatarCatalog.bodyTypes do
		if body.id == id then
			return body
		end
	end
	return nil
end

return AvatarCatalog
