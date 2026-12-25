--!strict
-- Best times. Saved with OrderedDataStores when they are available; otherwise
-- (an unpublished place, or Studio without API access) they last for the session.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local Records = {}

local ROWS = 5
local REFRESH = 90

local session: { [string]: { [number]: number } } = {} -- runId -> userId -> milliseconds
local stores: { [string]: OrderedDataStore } = {}
local names: { [number]: string } = {}
local boards: { [string]: TextLabel } = {}

for _, run in Config.Runs do
	session[run.id] = {}
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore("BestTimes_v1_" .. run.id)
	end)
	if ok then
		stores[run.id] = store
	end
end

local function nameOf(userId: number): string
	if not names[userId] then
		local player = Players:GetPlayerByUserId(userId)
		if player then
			names[userId] = player.DisplayName
		else
			local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
			if not ok then
				return "Skier"
			end
			names[userId] = name
		end
	end
	return names[userId]
end

local function refresh(runId: string)
	local best: { [number]: number } = {}
	local store = stores[runId]
	if store then
		local ok, page = pcall(function()
			return store:GetSortedAsync(true, ROWS):GetCurrentPage()
		end)
		if ok then
			for _, entry in page do
				local userId = tonumber(entry.key)
				if userId then
					best[userId] = entry.value
				end
			end
		end
	end
	for userId, time in session[runId] do
		best[userId] = math.min(time, best[userId] or math.huge)
	end

	local rows = {}
	for userId, time in best do
		table.insert(rows, { userId = userId, time = time })
	end
	table.sort(rows, function(a, b)
		return a.time < b.time
	end)

	local lines = {}
	for place = 1, math.min(ROWS, #rows) do
		local row = rows[place]
		table.insert(
			lines,
			string.format("%d   %s   %s", place, Format.time(row.time / 1000), nameOf(row.userId))
		)
	end
	local label = boards[runId]
	if label then
		label.Text = if #lines > 0 then table.concat(lines, "\n") else "No times yet"
	end
end

function Records.start(world: Instance)
	local folder = world:FindFirstChild("Leaderboards", true)
	for _, run in Config.Runs do
		local list = folder and folder:FindFirstChild(run.id)
		local label = list and list:FindFirstChild("List", true)
		if label and label:IsA("TextLabel") then
			boards[run.id] = label
		end
	end
	task.spawn(function()
		while true do
			for _, run in Config.Runs do
				refresh(run.id)
			end
			task.wait(REFRESH)
		end
	end)
end

function Records.load(player: Player)
	for _, run in Config.Runs do
		local store = stores[run.id]
		if store then
			local ok, value = pcall(store.GetAsync, store, tostring(player.UserId))
			if ok and typeof(value) == "number" then
				local current = session[run.id][player.UserId]
				session[run.id][player.UserId] = math.min(value, current or math.huge)
			end
		end
	end
end

function Records.best(player: Player, runId: string): number?
	local value = session[runId][player.UserId]
	return if value then value / 1000 else nil
end

-- Returns true when this is a new personal best.
function Records.submit(player: Player, runId: string, time: number): boolean
	local value = math.floor(time * 1000)
	local previous = session[runId][player.UserId]
	if previous and previous <= value then
		return false
	end
	session[runId][player.UserId] = value
	task.spawn(function()
		local store = stores[runId]
		if store then
			pcall(store.UpdateAsync, store, tostring(player.UserId), function(old)
				return if typeof(old) == "number" and old <= value then nil else value
			end)
		end
		refresh(runId)
	end)
	return true
end

return Records
