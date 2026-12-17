-- The dashed "stitched" edge just inside candy surfaces (Figma UI kit). Roblox strokes can't be
-- dashed, so it is drawn from three uploaded images: a dash strip tiled along each straight edge
-- and a dashed quarter-arc in each corner. The corner radius follows the element's real size, so
-- pills get fully round stitched ends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Source.Features.App.UI.Theme)
local Vide = require(ReplicatedStorage.Packages.Vide)

local cleanup = Vide.cleanup
local create = Vide.create
local source = Vide.source

-- the dash images: one 12px repeat (7px dash, 5px gap), 2px thick, centred in a 4px strip
local DASH_TILE = 12
local STRIP = 4

export type Props = {
	-- distance from the parent's edge to the stitch line
	inset: number?,
	-- the parent's corner radius (UDim.new(1, 0) for pills)
	corner: UDim,
	transparency: number?,
	ZIndex: number?,
}

return function(props: Props)
	local images = Theme.stitch
	if images.dashH == "" then
		-- not uploaded yet
		return nil
	end
	local inset = props.inset or 6
	local size = source(Vector2.zero)
	local transparency = props.transparency or 0.15

	local radius = function()
		local s = size()
		local half = math.min(s.X, s.Y) / 2
		local wanted = props.corner.Scale * math.min(s.X, s.Y) + props.corner.Offset - inset
		return math.max(math.min(wanted, half), 0)
	end

	local function image(name: string, extra: { [string]: any })
		local p = {
			Name = name,
			BackgroundTransparency = 1,
			ImageColor3 = Theme.colors.white,
			ImageTransparency = transparency,
			ZIndex = props.ZIndex or 0,
		}
		for k, v in extra do
			p[k] = v
		end
		return create("ImageLabel")(p)
	end
	local function edge(name: string, horizontal: boolean, position: () -> UDim2, length: () -> UDim2)
		return image(name, {
			Image = if horizontal then images.dashH else images.dashV,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = if horizontal then UDim2.fromOffset(DASH_TILE, STRIP) else UDim2.fromOffset(STRIP, DASH_TILE),
			Position = position,
			Size = length,
		})
	end
	local function corner(name: string, rotation: number, position: () -> UDim2)
		return image(name, {
			Image = images.corner,
			Rotation = rotation,
			Position = position,
			Size = function()
				return UDim2.fromOffset(radius(), radius())
			end,
		})
	end

	local frame = create("Frame")({
		Name = "Stitch",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(inset, inset),
		Size = UDim2.new(1, -2 * inset, 1, -2 * inset),
		ZIndex = props.ZIndex or 0,

		-- straight edges: the 2px line sits on the frame's edge, centred in its 4px strip
		edge("Top", true, function()
			return UDim2.fromOffset(radius(), -1)
		end, function()
			return UDim2.new(1, -2 * radius(), 0, STRIP)
		end),
		edge("Bottom", true, function()
			return UDim2.new(0, radius(), 1, -STRIP + 1)
		end, function()
			return UDim2.new(1, -2 * radius(), 0, STRIP)
		end),
		edge("Left", false, function()
			return UDim2.fromOffset(-1, radius())
		end, function()
			return UDim2.new(0, STRIP, 1, -2 * radius())
		end),
		edge("Right", false, function()
			return UDim2.new(1, -STRIP + 1, 0, radius())
		end, function()
			return UDim2.new(0, STRIP, 1, -2 * radius())
		end),

		-- corners: the arc image is the top-left corner, turned for the others
		corner("TopLeft", 0, function()
			return UDim2.fromOffset(0, 0)
		end),
		corner("TopRight", 90, function()
			return UDim2.new(1, -radius(), 0, 0)
		end),
		corner("BottomRight", 180, function()
			return UDim2.new(1, -radius(), 1, -radius())
		end),
		corner("BottomLeft", 270, function()
			return UDim2.new(0, 0, 1, -radius())
		end),
	})

	-- AbsoluteSize is in screen pixels, after any UIScale above; offsets are before it
	local function measure()
		local scale = 1
		local node: Instance? = frame.Parent
		while node do
			local uiScale = node:FindFirstChildOfClass("UIScale")
			if uiScale then
				scale *= uiScale.Scale
			end
			node = node.Parent
		end
		size(frame.AbsoluteSize / math.max(scale, 0.01))
	end
	measure()
	local connection = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
	cleanup(function()
		connection:Disconnect()
	end)
	return frame
end
