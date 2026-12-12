--!strict
-- Bake: build Edelvale into the place file itself, so you can sculpt and paint it by hand.
--
-- In Studio (not playing), paste this into the Command Bar:
--     require(game.ServerScriptService.Edelvale.Bake).run()
-- then save. The live game will use your baked terrain and props instead of generating them.
--
-- To go back to procedural generation:
--     require(game.ServerScriptService.Edelvale.Bake).clear()

local Environment = require(script.Parent.Environment)
local TerrainBuilder = require(script.Parent.TerrainBuilder)
local Props = require(script.Parent.Props)

local Bake = {}

function Bake.run()
	local started = os.clock()
	Environment.apply()
	TerrainBuilder.applyPalette()
	TerrainBuilder.generate(nil, false)
	Props.build(nil, false)
	workspace:SetAttribute("EdelvaleBaked", true)
	print(string.format("[Edelvale] Baked terrain and props in %.1fs. Save the place to keep them.", os.clock() - started))
end

function Bake.clear()
	workspace.Terrain:Clear()
	local world = workspace:FindFirstChild("EdelvaleWorld")
	if world then
		world:Destroy()
	end
	workspace:SetAttribute("EdelvaleBaked", nil)
	print("[Edelvale] Cleared. The valley will be generated fresh each time the game starts.")
end

return Bake
