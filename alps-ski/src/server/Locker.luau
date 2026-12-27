--!strict
-- Remembers what each player wears and shares it with everyone, as one short string in
-- the player's "Gear" attribute. Every item is open to everyone, so all there is to
-- check is that the string names real items.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearCatalog = require(Shared.GearCatalog)

local Locker = {}

local STORE = "Gear_v1"
local changed: { [Player]: boolean } = {}
local lastSet: { [Player]: number } = {}
local saving = 0

-- Fails in an unpublished place or without API access; gear then lasts for the visit.
local okStore, store = pcall(function()
	return DataStoreService:GetDataStore(STORE)
end)

function Locker.load(player: Player)
	player:SetAttribute("Gear", GearCatalog.pack(GearCatalog.starter()))
	if not okStore then
		return
	end
	local ok, saved = pcall(store.GetAsync, store, tostring(player.UserId))
	-- Whatever they have picked while this was loading is newer.
	if ok and saved ~= nil and player.Parent and not changed[player] then
		player:SetAttribute("Gear", GearCatalog.pack(GearCatalog.unpack(saved)))
	end
end

-- From the client. Returns whether it was accepted.
function Locker.set(player: Player, packed: unknown, now: number): boolean
	if typeof(packed) ~= "string" or now - (lastSet[player] or -math.huge) < 0.15 then
		return false
	end
	-- Must read back as itself, which only a loadout of real items does.
	if GearCatalog.pack(GearCatalog.unpack(packed)) ~= packed then
		return false
	end
	lastSet[player] = now
	changed[player] = true
	player:SetAttribute("Gear", packed)
	return true
end

-- Saves only if the player changed something, so a failed load can never wipe a save.
function Locker.save(player: Player)
	if not changed[player] then
		return
	end
	changed[player] = nil
	if not okStore then
		return
	end
	local packed = player:GetAttribute("Gear")
	saving += 1
	local ok = pcall(store.SetAsync, store, tostring(player.UserId), packed)
	saving -= 1
	if not ok and player.Parent then
		changed[player] = true -- try again later
	end
end

function Locker.leave(player: Player)
	Locker.save(player)
	changed[player] = nil
	lastSet[player] = nil
end

-- For shutdown: saves everyone, and waits for saves already on their way.
function Locker.finish(players: { Player })
	for _, player in players do
		task.spawn(Locker.save, player)
	end
	while saving > 0 do
		task.wait()
	end
end

return Locker
