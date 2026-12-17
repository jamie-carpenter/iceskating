-- Close-up of the local skater's head for the hair and makeup windows. The head is centered in the
-- part of the screen the side panel leaves free, whatever the window size. start() eases the camera
-- in and returns a function that puts the camera back where it was.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BIND_NAME = "WardrobeFaceCamera"
local EASE_SPEED = 8
-- below this share of the screen left free, the panel covers too much to frame beside it, so the
-- head is simply centered
local MIN_FREE_SHARE = 0.35

export type Framing = {
	-- camera distance as a multiple of the head's largest dimension
	distance: number?,
	-- raises the camera and its aim by this fraction of head height (to take in hair)
	lift: number?,
}

local player = Players.LocalPlayer

local function getRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local FaceCamera = {}

-- `panelLeft` returns the screen x (in pixels) where the side panel starts.
function FaceCamera.start(framing: Framing?, panelLeft: (() -> number)?): () -> ()
	local distanceScale = framing and framing.distance or 1.4
	local lift = framing and framing.lift or 0

	local camera = workspace.CurrentCamera
	local previousType = camera.CameraType

	-- the default camera script resumes from wherever the camera is left, picking its angle and zoom
	-- from the camera and its focus, so remember both relative to the skater to put them back
	local root = getRoot()
	local origin = if root then root.Position else Vector3.zero
	local savedCFrame = camera.CFrame - origin
	local savedFocus = camera.Focus - origin

	camera.CameraType = Enum.CameraType.Scriptable

	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			return
		end
		local attachment = head:FindFirstChild("FaceFrontAttachment")
		local face = head.CFrame
			* (if attachment and attachment:IsA("Attachment") then attachment.CFrame else CFrame.new(0, 0, -head.Size.Z / 2))
		local distance = math.max(head.Size.X, head.Size.Y) * distanceScale
		local raise = head.Size.Y * lift
		local subject = (face * CFrame.new(0, raise, 0)).Position
		local position = (face * CFrame.new(0, raise, -distance)).Position

		-- aim off to the side so the head lands in the middle of the free area left of the panel
		local viewport = camera.ViewportSize
		local free = if panelLeft then math.clamp(panelLeft(), 0, viewport.X) else viewport.X
		local targetX = if free >= viewport.X * MIN_FREE_SHARE then free / 2 else viewport.X / 2
		local screenOffset = (targetX - viewport.X / 2) / (viewport.X / 2)
		local halfWidth = math.tan(math.rad(camera.FieldOfView) / 2) * viewport.X / viewport.Y
		local right = CFrame.lookAt(position, subject).RightVector
		local goal = CFrame.lookAt(position, subject - right * screenOffset * halfWidth * distance)

		camera.CFrame = camera.CFrame:Lerp(goal, 1 - math.exp(-EASE_SPEED * dt))
	end)

	return function()
		RunService:UnbindFromRenderStep(BIND_NAME)
		local currentRoot = getRoot()
		if currentRoot then
			camera.CFrame = savedCFrame + currentRoot.Position
			camera.Focus = savedFocus + currentRoot.Position
		end
		camera.CameraType = previousType
	end
end

return FaceCamera
