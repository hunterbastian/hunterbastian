-- lune run tools/pistes <out.json>
-- Hands the piste lines to sculpt.py, so the mountain is carved to fit them.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Harness = require("../tests/harness")
local Mountain = Harness.load("shared/Mountain")

local rows = {}
for _, id in { "blue", "red", "black" } do
	local row = {}
	for z = -640, 4992, 8 do
		table.insert(row, { z, Mountain.center(id, z), Mountain.pisteProfile(id, z) })
	end
	rows[id] = row
end
fs.writeFile(process.args[1], serde.encode("json", rows))
