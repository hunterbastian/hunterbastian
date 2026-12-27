-- Builds the HUD from real instance types and walks it through a run.
local roblox = require("@lune/roblox")
local Harness = require("./harness")
local E = Harness.environment

return function(check)
	local pressed = {}
	roblox.implementProperty("GuiButton", "Activated", function()
		return {
			Connect = function(_, f)
				table.insert(pressed, f)
			end,
		}
	end, function() end)
	Harness.services.TweenService = {}
	Harness.services.UserInputService = { KeyboardEnabled = false, TouchEnabled = true }
	Harness.services.Workspace = {
		CurrentCamera = {
			ViewportSize = E.Vector2.new(844, 390),
			GetPropertyChangedSignal = function()
				return { Connect = function() end }
			end,
		},
	}
	local Config = Harness.load("shared/Config")
	local Hud = Harness.load("client/Hud")
	local picked, rides, restarts = {}, 0, 0
	local screen = E.Instance.new("Folder")
	Hud.create(screen, {
		pickRun = function(id)
			table.insert(picked, id)
		end,
		rideLift = function()
			rides += 1
		end,
		restart = function()
			restarts += 1
		end,
	})
	for _, press in pressed do
		press()
	end
	check(
		"every HUD button is wired up",
		table.concat(picked, " ") == "blue red black" and rides == 1 and restarts == 1
	)

	Hud.showDash(true)
	Hud.showPicker(true, true)
	Hud.update(96.4, 2489, 21, 0.5)
	Hud.clock(Config.getRun("red"), 23.482, 8, 15, 1)
	Hud.toast("Wipeout")
	Hud.hideHints()
	Hud.result({
		runId = "red",
		time = 49.3,
		missed = 1,
		medal = "Gold",
		isBest = true,
		best = 49.3,
		previous = 52.1,
	})
	Hud.result({
		runId = "blue",
		time = 99,
		missed = 0,
		medal = nil,
		isBest = false,
		best = 60,
		previous = 60,
	})
	local texts = {}
	for _, item in screen:GetDescendants() do
		if item:IsA("TextLabel") then
			texts[item.Text] = true
		end
	end
	check(
		"the HUD shows what it is told",
		texts["96"]
			and texts["2,489 m"]
			and texts["0:23.48"]
			and texts["Your best is 1:00.00"]
			and texts["Ride up"]
	)
end
