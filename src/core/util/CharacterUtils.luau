-- Measurements of a character's body. Our skater rigs are custom, so their Humanoid.HipHeight can't
-- be trusted to say where the feet are; these measure the parts instead.
local CharacterUtils = {}

-- How far `part` reaches below its centre, whatever way it's turned.
local function reachBelow(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	return (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z)
		/ 2
end

-- How far above the soles of its feet (or skate blades) the character's root is, as it stands now.
-- Measure while it's standing upright, not mid-jump or fallen over.
function CharacterUtils.rootHeight(character: Model): number?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local lowest = math.huge
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part ~= root and part.Transparency < 1 then
			lowest = math.min(lowest, part.Position.Y - reachBelow(part))
		end
	end
	if lowest == math.huge then
		local humanoid = character:FindFirstChildWhichIsA("Humanoid")
		return if humanoid then humanoid.HipHeight + root.Size.Y / 2 else root.Size.Y / 2
	end
	return root.Position.Y - lowest
end

-- The pivot that stands `character` with its feet on `spot` (and facing the way it does). A model's
-- pivot isn't always its root (our rigs pivot at the feet), so this goes by the root.
function CharacterUtils.standingPivot(character: Model, spot: CFrame): CFrame?
	local root = character:FindFirstChild("HumanoidRootPart")
	local height = CharacterUtils.rootHeight(character)
	if not root or not root:IsA("BasePart") or not height then
		return nil
	end
	local rootGoal = spot + Vector3.new(0, height, 0)
	return rootGoal * root.CFrame:ToObjectSpace(character:GetPivot())
end

return CharacterUtils
