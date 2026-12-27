--!strict
-- Everything you can wear. All of it is open to everyone from the start, and none of it
-- changes how you ski: Bronze, Silver and Gold are three levels of finish.
--
-- To add an item, add a line to ITEMS. Items that share a name are meant to match.

local GearCatalog = {}

export type Slot = "skis" | "poles" | "goggles" | "helmet" | "pack"
export type Tier = "Bronze" | "Silver" | "Gold"
export type Look = { main: Color3, second: Color3, deep: Color3, pattern: string }
export type Item = {
	slot: Slot,
	id: string,
	name: string,
	tier: Tier,
	look: Look,
	metal: Color3,
}
export type Loadout = {
	skis: string,
	poles: string?,
	goggles: string?,
	helmet: string?,
	pack: string?,
	gogglesDown: boolean,
}

GearCatalog.Slots = {
	{ id = "skis", name = "Skis" },
	{ id = "poles", name = "Poles" },
	{ id = "goggles", name = "Goggles" },
	{ id = "helmet", name = "Helmet" },
	{ id = "pack", name = "Pack" },
} :: { { id: Slot, name: string } }
GearCatalog.Tiers = { "Bronze", "Silver", "Gold" } :: { Tier }

GearCatalog.Metal = {
	Bronze = Color3.fromRGB(172, 108, 68),
	Silver = Color3.fromRGB(200, 208, 216),
	Gold = Color3.fromRGB(234, 186, 82),
} :: { [Tier]: Color3 }

local rgb = Color3.fromRGB
local LOOKS: { [string]: Look } = {
	-- Bronze: plain colour, honest hardware.
	Larch = { main = rgb(202, 88, 46), second = rgb(240, 234, 222), deep = rgb(74, 38, 30), pattern = "band" },
	Slate = {
		main = rgb(82, 98, 114),
		second = rgb(226, 230, 232),
		deep = rgb(36, 44, 54),
		pattern = "stripe",
	},
	Meadow = {
		main = rgb(92, 126, 98),
		second = rgb(236, 228, 200),
		deep = rgb(36, 54, 44),
		pattern = "split",
	},
	-- Silver: a picture on the top sheet.
	Glacier = {
		main = rgb(150, 200, 222),
		second = rgb(240, 247, 250),
		deep = rgb(34, 78, 108),
		pattern = "ice",
	},
	Dusk = { main = rgb(34, 44, 78), second = rgb(255, 128, 66), deep = rgb(18, 22, 40), pattern = "ridge" },
	Contour = {
		main = rgb(240, 238, 230),
		second = rgb(198, 74, 52),
		deep = rgb(40, 48, 58),
		pattern = "map",
	},
	-- Gold: gold worked into the picture.
	Firn = { main = rgb(20, 27, 36), second = rgb(234, 186, 82), deep = rgb(12, 16, 22), pattern = "map" },
	Alpenglow = {
		main = rgb(236, 128, 104),
		second = rgb(252, 208, 128),
		deep = rgb(84, 52, 98),
		pattern = "ridge",
	},
	Summit = {
		main = rgb(244, 242, 236),
		second = rgb(234, 186, 82),
		deep = rgb(52, 60, 70),
		pattern = "facet",
	},
}

local ITEMS: { { any } } = {
	{ "skis", "Bronze", "Larch", "Slate", "Meadow" },
	{ "skis", "Silver", "Glacier", "Dusk", "Contour" },
	{ "skis", "Gold", "Firn", "Alpenglow", "Summit" },
}
for _, slot in { "poles", "goggles", "helmet", "pack" } do
	table.insert(ITEMS, { slot, "Bronze", "Larch", "Slate" })
	table.insert(ITEMS, { slot, "Silver", "Glacier", "Dusk" })
	table.insert(ITEMS, { slot, "Gold", "Firn", "Alpenglow" })
end

local all: { Item } = {}
local index: { [string]: Item } = {}
for _, line in ITEMS do
	for at = 3, #line do
		local name, tier = line[at], line[2] :: Tier
		local item: Item = {
			slot = line[1],
			id = string.lower(name),
			name = name,
			tier = tier,
			look = LOOKS[name],
			metal = GearCatalog.Metal[tier],
		}
		table.insert(all, item)
		index[`{item.slot}/{item.id}`] = item
	end
end
GearCatalog.Items = all

function GearCatalog.find(slot: Slot, id: string?): Item?
	return if id then index[`{slot}/{id}`] else nil
end

function GearCatalog.list(slot: Slot, tier: Tier): { Item }
	local found = {}
	for _, item in all do
		if item.slot == slot and item.tier == tier then
			table.insert(found, item)
		end
	end
	return found
end

function GearCatalog.starter(): Loadout
	return { skis = "larch", poles = "larch", goggles = "larch", gogglesDown = false }
end

-- A loadout as one short string: how it is shared between players, and saved.
function GearCatalog.pack(loadout: Loadout): string
	local ids = {}
	for at, slot in GearCatalog.Slots do
		ids[at] = (loadout :: any)[slot.id] or ""
	end
	table.insert(ids, if loadout.gogglesDown then "down" else "up")
	return table.concat(ids, ",")
end

-- Reads one back, trusting nothing: strange input gives the starter set, and an item
-- that no longer exists leaves its slot empty.
function GearCatalog.unpack(packed: unknown): Loadout
	local loadout = GearCatalog.starter()
	if typeof(packed) ~= "string" or #packed > 200 then
		return loadout
	end
	local ids = string.split(packed, ",")
	if #ids ~= #GearCatalog.Slots + 1 then
		return loadout
	end
	for at, slot in GearCatalog.Slots do
		local item = GearCatalog.find(slot.id, ids[at])
		if item or slot.id ~= "skis" then
			(loadout :: any)[slot.id] = if item then item.id else nil
		end
	end
	loadout.gogglesDown = ids[#ids] == "down"
	return loadout
end

return GearCatalog
