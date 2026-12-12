--!strict
-- Profiles: one saved record per player — XP, discovered places, edelweiss and foraging.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type Profile = {
	xp: number,
	edelweiss: { [number]: boolean },
	discovered: { [string]: boolean },
	foraged: { [string]: number },
}

local STORE_NAME = "EdelvaleProfiles_v1"
local AUTOSAVE_SECONDS = 120

local Profiles = {}

local profiles: { [Player]: Profile } = {}
local dirty: { [Player]: boolean } = {}
local store: DataStore? = nil
local loaded = Instance.new("BindableEvent")

-- Fires (player, profile) once a player's saved data is ready.
Profiles.Loaded = loaded.Event

local function blank(): Profile
	return { xp = 0, edelweiss = {}, discovered = {}, foraged = {} }
end

local function decode(data: any): Profile
	local profile = blank()
	if type(data) ~= "table" then
		return profile
	end
	if type(data.xp) == "number" then
		profile.xp = math.max(0, math.floor(data.xp))
	end
	if type(data.edelweiss) == "table" then
		for _, id in data.edelweiss do
			if type(id) == "number" then
				profile.edelweiss[id] = true
			end
		end
	end
	if type(data.discovered) == "table" then
		for _, zone in data.discovered do
			if type(zone) == "string" then
				profile.discovered[zone] = true
			end
		end
	end
	if type(data.foraged) == "table" then
		for kind, count in data.foraged do
			if type(kind) == "string" and type(count) == "number" then
				profile.foraged[kind] = count
			end
		end
	end
	return profile
end

local function encode(profile: Profile): { [string]: any }
	local edelweiss, discovered = {}, {}
	for id in profile.edelweiss do
		table.insert(edelweiss, id)
	end
	for zone in profile.discovered do
		table.insert(discovered, zone)
	end
	table.sort(edelweiss)
	table.sort(discovered)
	return { v = 1, xp = profile.xp, edelweiss = edelweiss, discovered = discovered, foraged = profile.foraged }
end

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

local function load(player: Player)
	local data = nil
	local activeStore = store
	if activeStore then
		local ok, result = pcall(function()
			return activeStore:GetAsync(keyFor(player))
		end)
		if ok then
			data = result
		else
			warn("[Edelvale] Couldn't load", player.Name, "- this visit won't be saved.", result)
		end
	end
	if player.Parent then
		local profile = decode(data)
		profiles[player] = profile
		loaded:Fire(player, profile)
	end
end

local function save(player: Player)
	local activeStore, profile = store, profiles[player]
	if not (activeStore and profile) then
		return
	end
	local payload = encode(profile)
	local ok, err = pcall(function()
		activeStore:SetAsync(keyFor(player), payload)
	end)
	if ok then
		dirty[player] = nil
	else
		warn("[Edelvale] Save failed for", player.Name, err)
	end
end

function Profiles.get(player: Player): Profile?
	return profiles[player]
end

-- Yields until the player's profile has loaded (or the timeout passes).
function Profiles.waitFor(player: Player, timeout: number?): Profile?
	local deadline = os.clock() + (timeout or 20)
	while not profiles[player] and player.Parent and os.clock() < deadline do
		task.wait(0.2)
	end
	return profiles[player]
end

function Profiles.markDirty(player: Player)
	dirty[player] = true
end

function Profiles.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Edelvale] Saving is off (publish the place and enable Studio API access to turn it on).")
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		if dirty[player] then
			save(player)
		end
		profiles[player] = nil
		dirty[player] = nil
	end)

	game:BindToClose(function()
		local pending = 0
		for player in dirty do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in dirty do
				save(player)
			end
		end
	end)
end

return Profiles
