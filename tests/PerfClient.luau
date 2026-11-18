--!strict
-- The client side of the performance pass (tests/PerfStress.luau): paste into MCP execute_luau on the Client while
-- the stress run is going. The Studio window must be in front (in the background it draws about 15 fps and every
-- number is off). Studio caps at 60 fps and Stats' frame times read 0 from scripts, so it measures:
-- - headroom: the most milliseconds of extra work a frame takes while the frame rate stays at 57+ (16.7 minus it is
--   about what the frame costs; this PC: 12.5 empty, 7.0 with about 75 enemies on screen before 0.10.35.0);
-- - the script profiler (ScriptProfilerService): milliseconds a second per script, engine calls counted to the script
--   that made them.
-- Set the LocalPlayer attribute LowDetail (true/false) first to compare the looks. CAMERA (a point, or nil) aims a
-- Scriptable camera at it from above and behind, e.g. the crowd, else the player's own camera stays.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ScriptProfilerService = game:GetService("ScriptProfilerService")

local SECONDS = 8
local CAMERA: Vector3? = nil

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
pcall(function()
	RunService:UnbindFromRenderStep("PerfCam")
end)
if CAMERA then
	RunService:BindToRenderStep("PerfCam", Enum.RenderPriority.Last.Value, function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(CAMERA + Vector3.new(0, 28, 36), CAMERA)
	end)
	task.wait(1)
end

local function fpsWith(burn: number): number
	local frames = 0
	local connection = RunService.RenderStepped:Connect(function()
		frames += 1
		local t = os.clock()
		while os.clock() - t < burn / 1000 do
		end
	end)
	task.wait(0.5)
	frames = 0
	local started = os.clock()
	task.wait(2)
	connection:Disconnect()
	return frames / (os.clock() - started)
end
local low, high = 0, 16
for _ = 1, 5 do
	local middle = (low + high) / 2
	if fpsWith(middle) >= 57 then
		low = middle
	else
		high = middle
	end
end
local headroom = low

local json: string? = nil
local connection = ScriptProfilerService.OnNewData:Connect(function(_, data)
	json = data
end)
ScriptProfilerService:ClientStart(player, 1000)
task.wait(SECONDS)
ScriptProfilerService:ClientStop(player)
ScriptProfilerService:ClientRequestData(player)
local waited = os.clock()
while not json and os.clock() - waited < 10 do
	task.wait(0.2)
end
connection:Disconnect()
assert(json, "no profile")
local data = ScriptProfilerService:DeserializeJSON(json) :: any
local bySource: { [string]: number } = {}
local total = 0
local function walk(nodeId: number, functionId: number?, parent: string)
	local node = data.Nodes[nodeId]
	local info = functionId and data.Functions[functionId]
	local key = parent
	if info and info.Source and info.Source ~= "[C]" then
		key = string.gsub(
			string.gsub(tostring(info.Source), "^Players%.[^%.]+%.PlayerScripts%.", ""),
			"^ReplicatedStorage%.Shared%.",
			""
		)
	end
	bySource[key] = (bySource[key] or 0) + (node.Duration or 0)
	total += node.Duration or 0
	for child, childNode in node.Children or {} do
		walk(childNode, tonumber(child), key)
	end
end
for _, category in data.Categories do
	walk(category.NodeId, nil, category.Name)
end
local list = {}
for source, duration in bySource do
	table.insert(list, { source = source, duration = duration })
end
table.sort(list, function(a, b)
	return a.duration > b.duration
end)
local lines = {
	string.format(
		"low=%s headroom %.1f ms; %d enemies; scripts %.0f ms/s:",
		tostring(player:GetAttribute("LowDetail")),
		headroom,
		#(workspace:FindFirstChild("EnemyVisuals") or workspace):GetChildren(),
		total / SECONDS * 1000
	),
}
for i = 1, 15 do
	if list[i] then
		table.insert(lines, string.format("%.1f %s", list[i].duration / SECONDS * 1000, list[i].source))
	end
end
return table.concat(lines, "\n")
