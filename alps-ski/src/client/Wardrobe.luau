--!strict
-- What each player is wearing. Your own changes show at once and reach the server a
-- moment later, however fast you click.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearCatalog = require(Shared.GearCatalog)

local Wardrobe = {}

local SEND_EVERY = 0.4
local STARTER = GearCatalog.pack(GearCatalog.starter())

local mine: string? = nil -- set once you change something
local sending = false
local send: ((string) -> ())? = nil

function Wardrobe.start(sender: (string) -> ())
	send = sender
end

function Wardrobe.packed(player: Player): string
	if player == Players.LocalPlayer and mine then
		return mine
	end
	local shared = player:GetAttribute("Gear")
	return if typeof(shared) == "string" then shared else STARTER
end

function Wardrobe.mine(): GearCatalog.Loadout
	return GearCatalog.unpack(Wardrobe.packed(Players.LocalPlayer))
end

function Wardrobe.set(loadout: GearCatalog.Loadout)
	mine = GearCatalog.pack(loadout)
	if sending then
		return -- the one waiting to go will carry this too
	end
	sending = true
	task.delay(SEND_EVERY, function()
		sending = false
		if send and mine then
			send(mine)
		end
	end)
end

-- Puts an item on, or takes it off if you are already wearing it. Skis always stay on.
function Wardrobe.toggle(item: GearCatalog.Item)
	local loadout = Wardrobe.mine()
	local slots = loadout :: any
	if slots[item.slot] ~= item.id then
		slots[item.slot] = item.id
	elseif item.slot ~= "skis" then
		slots[item.slot] = nil
	end
	Wardrobe.set(loadout)
end

function Wardrobe.flipGoggles()
	local loadout = Wardrobe.mine()
	loadout.gogglesDown = not loadout.gogglesDown
	Wardrobe.set(loadout)
end

return Wardrobe
