-- Moves a skater's joints into the positions in SkatePoses, over whatever their usual animations are
-- doing, and blends back to those when the pose is let go. The body is lowered or raised so its
-- lowest point rests where the feet do when standing: bending the knees brings the hips down rather
-- than lifting the skates off the ice. The root part never moves, so whoever drives it (and the
-- camera following it) can ignore all this.
-- Joints only move on this client; SkatingServiceClient tells the others which pose to show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SkatePoses = require(ReplicatedStorage.Source.Features.Skating.SkatePoses)

-- how fast posing takes over from the usual animations, and hands back
local WEIGHT_RATE = 9
-- how fast the body settles onto a spin's axis
local SETTLE_RATE = 8
local DOWN = -Vector3.yAxis

type Joint = {
	name: string,
	constraint: AnimationConstraint,
	parent: string,
	part: BasePart,
	offset0: CFrame,
	inverse1: CFrame,
	-- turns an arm from how this rig was built (some hang, some stick out) to hanging straight
	-- down, for this joint's part and for the one it hangs from
	straighten: CFrame,
	unstraightenParent: CFrame,
	-- where it is now
	current: CFrame,
}

type Poser = {
	character: Model,
	-- in order from the root out
	joints: { Joint },
	-- how far below the root the feet are, standing straight
	standing: number,
	pose: string?,
	-- the position it last moved towards, kept while letting go
	lastPose: SkatePoses.Pose,
	clock: number,
	weight: number,
	-- how much the feet are held to the ice (0 in the air)
	planted: number,
	-- sideways shift that puts the balancing foot under the root
	shift: Vector3,
}

local SkaterPoser = {}

local posers: { [Model]: Poser } = {}

-- The turn that takes direction `from` to straight down.
local function toDown(from: Vector3): CFrame
	local unit = from.Unit
	local axis = unit:Cross(DOWN)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(unit:Dot(DOWN), -1, 1)))
end

-- Every part's place relative to the root, with the joints as they are now.
local function layout(joints: { Joint }, rest: boolean?): { [string]: CFrame }
	local places = { HumanoidRootPart = CFrame.identity }
	for _, joint in joints do
		local turn = if rest then CFrame.identity else joint.current
		places[joint.part.Name] = places[joint.parent] * joint.offset0 * turn * joint.inverse1
	end
	return places
end

-- The height of the lowest point of the body.
local function lowest(joints: { Joint }, places: { [string]: CFrame }): number
	local low = math.huge
	for _, joint in joints do
		local place, size = places[joint.part.Name], joint.part.Size
		local reach = math.abs(place.RightVector.Y) * size.X
			+ math.abs(place.UpVector.Y) * size.Y
			+ math.abs(place.LookVector.Y) * size.Z
		low = math.min(low, place.Position.Y - reach / 2)
	end
	return low
end

local function build(character: Model): Poser?
	local byParent: { [string]: { AnimationConstraint } } = {}
	for _, constraint in character:GetDescendants() do
		if constraint:IsA("AnimationConstraint") and constraint.Attachment0 and constraint.Attachment1 then
			local parent = (constraint.Attachment0.Parent :: Instance).Name
			byParent[parent] = byParent[parent] or {}
			table.insert(byParent[parent], constraint)
		end
	end

	local joints: { Joint } = {}
	local straightened: { [string]: CFrame } = {}
	local function walk(parent: string)
		for _, constraint in byParent[parent] or {} do
			local attachment0 = constraint.Attachment0 :: Attachment
			local attachment1 = constraint.Attachment1 :: Attachment
			local part = attachment1.Parent :: BasePart
			local straighten = straightened[parent] or CFrame.identity
			-- an arm bone runs from its own joint to the next one out
			local isArm = string.find(part.Name, "UpperArm") or string.find(part.Name, "LowerArm")
			local nextOut = (byParent[part.Name] or {})[1]
			if isArm and nextOut then
				straighten = toDown((nextOut.Attachment0 :: Attachment).Position - attachment1.Position)
			end
			straightened[part.Name] = straighten
			table.insert(joints, {
				name = constraint.Name,
				constraint = constraint,
				parent = parent,
				part = part,
				offset0 = attachment0.CFrame,
				inverse1 = attachment1.CFrame:Inverse(),
				straighten = straighten,
				unstraightenParent = (straightened[parent] or CFrame.identity):Inverse(),
				current = constraint.Transform,
			})
			walk(part.Name)
		end
	end
	walk("HumanoidRootPart")
	if #joints == 0 then
		return nil
	end
	return {
		character = character,
		joints = joints,
		standing = lowest(joints, layout(joints, true)),
		pose = nil,
		lastPose = { joints = {} },
		clock = 0,
		weight = 0,
		planted = 1,
		shift = Vector3.zero,
	}
end

local function anglesOf(pose: SkatePoses.Pose, name: string): (number, number, number)
	local angles = pose.joints[name]
	if angles then
		return angles[1], angles[2], angles[3]
	end
	-- the ankle of a leg that keeps its blade flat undoes the bends above it
	for _, side in pose.level or {} do
		if name == side .. "Ankle" then
			local total = 0
			for _, above in { "Root", side .. "Hip", side .. "Knee" } do
				local bend = pose.joints[above]
				total += if bend then bend[1] else 0
			end
			return -total, 0, 0
		end
	end
	return 0, 0, 0
end

-- Where the joints should be for `poser`'s pose, moved `blend` of the way there.
local function moveJoints(poser: Poser, pose: SkatePoses.Pose, blend: number)
	for _, joint in poser.joints do
		local x, y, z = anglesOf(pose, joint.name)
		local turn = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
		local goal = joint.unstraightenParent * turn * joint.straighten
		joint.current = joint.current:Lerp(goal, blend)
	end
end

-- How far to move the hips so the body rests on the ice, over its balancing foot.
local function settle(poser: Poser, pose: SkatePoses.Pose, dt: number): Vector3
	local places = layout(poser.joints)
	local goal = Vector3.zero
	if pose.over then
		local foot = places[pose.over .. "Foot"]
		if foot then
			goal = Vector3.new(-foot.X, 0, -foot.Z)
		end
	end
	poser.shift = poser.shift:Lerp(goal, 1 - math.exp(-SETTLE_RATE * dt))
	poser.planted += ((if pose.airborne then 0 else 1) - poser.planted) * (1 - math.exp(-16 * dt))
	local drop = (poser.standing - lowest(poser.joints, places)) * poser.planted
	return poser.shift + Vector3.new(0, drop, 0)
end

local function step(poser: Poser, dt: number)
	poser.clock += dt
	local goalWeight = if poser.pose then 1 else 0
	poser.weight += (goalWeight - poser.weight) * (1 - math.exp(-WEIGHT_RATE * dt))
	if not poser.pose and poser.weight < 0.01 then
		posers[poser.character] = nil
		return
	end
	if poser.pose then
		local pose = SkatePoses.get(poser.pose, poser.clock)
		moveJoints(poser, pose, 1 - math.exp(-(pose.rate or SkatePoses.DEFAULT_RATE) * dt))
		poser.lastPose = pose
	end
	local hips = settle(poser, poser.lastPose, dt)
	for _, joint in poser.joints do
		local goal = if joint.name == "Root" then CFrame.new(hips) * joint.current else joint.current
		joint.constraint.Transform = joint.constraint.Transform:Lerp(goal, poser.weight)
	end
end

-- Holds `character` in the pose called `name` (SkatePoses) until told otherwise; nil lets go.
function SkaterPoser.set(character: Model, name: string?): ()
	local poser = posers[character]
	if not poser then
		if not name then
			return
		end
		poser = build(character) :: Poser
		if not poser then
			return
		end
		posers[character] = poser
	end
	if poser.pose ~= name then
		poser.pose = name
		poser.clock = 0
	end
end

-- The pose `character` is being held in.
function SkaterPoser.get(character: Model): string?
	local poser = posers[character]
	return if poser then poser.pose else nil
end

-- Puts a still `character` straight into a pose by placing its parts, for looking at poses in Studio
-- outside a playtest (joints don't move there).
function SkaterPoser.preview(character: Model, name: string, clock: number?): ()
	local poser = build(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not poser or not root then
		return
	end
	local pose = SkatePoses.get(name, clock or 0)
	moveJoints(poser, pose, 1)
	local hips = CFrame.new(settle(poser, pose, 100))
	for partName, place in layout(poser.joints) do
		local part = character:FindFirstChild(partName) :: BasePart?
		if part and part ~= root then
			part.Anchored = true
			part.CFrame = root.CFrame * hips * place
		end
	end
end

if RunService:IsClient() and RunService:IsRunning() then
	-- after the usual animations have moved the joints, before physics places the parts
	RunService.PreSimulation:Connect(function(dt)
		for character, poser in posers do
			if character:IsDescendantOf(workspace) then
				step(poser, dt)
			else
				posers[character] = nil
			end
		end
	end)
end

return SkaterPoser
