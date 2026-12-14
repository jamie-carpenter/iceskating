-- Fetched and run in Studio (edit mode) by tools/devServer.js. Mirrors the project's
-- scripts into the open place and removes scripts that no longer exist on disk.
local HttpService = game:GetService("HttpService")

local entries = HttpService:JSONDecode(HttpService:GetAsync("http://localhost:34873/tree__QUERY__"))
local wanted: { [Instance]: boolean } = {}
local managedFolders: { Instance } = {}
local created, updated, removed = 0, 0, 0

local function resolve(path: { string }, className: string): Instance
	local current: Instance = game:GetService(path[1])
	for i = 2, #path do
		local child = current:FindFirstChild(path[i])
		local isLeaf = i == #path
		if child and isLeaf and child.ClassName ~= className then
			-- keep descendants when a folder becomes a script (or the reverse)
			local replacement = Instance.new(className)
			replacement.Name = child.Name
			for _, grandChild in child:GetChildren() do
				grandChild.Parent = replacement
			end
			child:Destroy()
			replacement.Parent = current
			child = replacement
			created += 1
		elseif not child then
			child = Instance.new(if isLeaf then className else "Folder")
			child.Name = path[i]
			child.Parent = current
			created += 1
		end
		current = child
	end
	return current
end

for _, entry in entries do
	local instance = resolve(entry.path, entry.className)
	wanted[instance] = true
	if entry.source then
		local script = instance :: any
		if script.Source ~= entry.source then
			script.Source = entry.source
			updated += 1
		end
		if entry.runContext and script.RunContext ~= Enum.RunContext[entry.runContext] then
			script.RunContext = Enum.RunContext[entry.runContext]
			updated += 1
		end
	elseif entry.className == "Folder" then
		table.insert(managedFolders, instance)
	end
end

for _, folder in managedFolders do
	for _, child in folder:GetChildren() do
		if not wanted[child] and child:IsA("LuaSourceContainer") then
			child:Destroy()
			removed += 1
		end
	end
end
for instance in wanted do
	for _, child in instance:GetChildren() do
		if not wanted[child] and child:IsA("LuaSourceContainer") then
			child:Destroy()
			removed += 1
		end
	end
end

return `synced {#entries} entries: {created} created, {updated} updated, {removed} removed`
