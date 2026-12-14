-- Renders every feature UI root: any ModuleScript under Features whose name ends in "Root"
-- returns a component, which is mounted here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local roots: { () -> any } = {}
for _, module in ReplicatedStorage.Source.Features:GetDescendants() do
	if module:IsA("ModuleScript") and module.Name:match("Root$") and module ~= script then
		table.insert(roots, (require :: any)(module))
	end
end

return function()
	local children = {}
	for _, root in roots do
		local result = root()
		if result ~= nil then
			table.insert(children, result)
		end
	end
	return children
end
