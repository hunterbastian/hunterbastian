--!strict
-- Levels: XP curve and ranks. You start as a Novice; level 10 makes you an Adept.
-- Add a rank here (e.g. { level = 20, title = "Expert", ... }) and the rest of the
-- game picks it up: nameplates, the XP bar, the player list and the rank-up ceremony.

export type Rank = { index: number, level: number, title: string, article: string, runSpeed: number }

local Levels = {}

Levels.MaxLevel = 30

Levels.Ranks = {
	{ index = 1, level = 1, title = "Novice", article = "a", runSpeed = 26 },
	{ index = 2, level = 10, title = "Adept", article = "an", runSpeed = 30 },
} :: { Rank }

-- XP needed to go from `level` to `level + 1`. Level 10 takes 2,430 XP in total.
function Levels.xpToNext(level: number): number
	return 90 + 45 * (level - 1)
end

-- Total XP at which `level` begins.
function Levels.totalFor(level: number): number
	local total = 0
	for l = 1, level - 1 do
		total += Levels.xpToNext(l)
	end
	return total
end

-- Level for a total XP, plus progress into that level and the size of the level.
function Levels.fromXp(xp: number): (number, number, number)
	local level, remaining = 1, xp
	while level < Levels.MaxLevel and remaining >= Levels.xpToNext(level) do
		remaining -= Levels.xpToNext(level)
		level += 1
	end
	local needed = Levels.xpToNext(level)
	if level >= Levels.MaxLevel then
		remaining = needed -- a full bar at the cap
	end
	return level, remaining, needed
end

function Levels.rankFor(level: number): Rank
	local current = Levels.Ranks[1]
	for _, rank in Levels.Ranks do
		if level >= rank.level then
			current = rank
		end
	end
	return current
end

-- The next rank up, if there is one.
function Levels.nextRank(level: number): Rank?
	for _, rank in Levels.Ranks do
		if rank.level > level then
			return rank
		end
	end
	return nil
end

return Levels
