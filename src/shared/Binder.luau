--!strict
-- Binds component modules to CollectionService tags. Tag name = module name.
local CollectionService = game:GetService("CollectionService")

local Types = require(script.Parent.Types)

local Binder = {}

-- Spawned so a failing cleanup prints its own error without stopping the others.
local function runCleanup(cleanup: Types.Cleanup)
	task.spawn(cleanup)
end

-- Binds one component to a tag. Returns a function that unbinds it and cleans up every instance.
function Binder.bind(tag: string, component: Types.Component): () -> ()
	-- One entry per bound instance. A fresh entry per add lets a yielding component notice it was removed.
	local active: { [Instance]: { cleanup: Types.Cleanup? } } = {}

	local function add(instance: Instance)
		if active[instance] then
			return
		end
		local entry: { cleanup: Types.Cleanup? } = {}
		active[instance] = entry
		local label = `{tag} on {instance:GetFullName()}`
		local ok, result = xpcall(component, debug.traceback, instance)
		if not ok then
			warn(`[Binder] {label} failed: {result}`)
			return
		end
		if typeof(result) ~= "function" then
			warn(`[Binder] {label} did not return a cleanup function`)
			return
		end
		if active[instance] == entry then
			entry.cleanup = result
		else
			runCleanup(result)
		end
	end

	local function remove(instance: Instance)
		local entry = active[instance]
		if not entry then
			return
		end
		active[instance] = nil
		if entry.cleanup then
			runCleanup(entry.cleanup)
		end
	end

	local addedConnection = CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	local removedConnection = CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(add, instance)
	end

	return function()
		addedConnection:Disconnect()
		removedConnection:Disconnect()
		for instance in active do
			remove(instance)
		end
	end
end

-- Binds every ModuleScript in `folder`, each to the tag of the same name.
function Binder.bindFolder(folder: Instance)
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			-- Dynamic require is untyped; narrowed just below.
			local component: unknown = (require :: any)(child)
			if typeof(component) == "function" then
				Binder.bind(child.Name, component :: Types.Component)
			else
				warn(`[Binder] {child:GetFullName()} must return a function`)
			end
		end
	end
end

return Binder
