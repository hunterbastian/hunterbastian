--!strict
-- Progress: the level badge and XP bar, +XP popups, level-up and rank-up moments,
-- discovery banners, rank-up announcements in chat, and regrowing forage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Levels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Levels"))
local UI = require(script.Parent:WaitForChild("UI"))

local player = Players.LocalPlayer
local CREAM, INK, PINE, GOLD = UI.CREAM, UI.INK, UI.PINE, UI.GOLD

while workspace:GetAttribute("WorldReady") ~= true do
	workspace:GetAttributeChangedSignal("WorldReady"):Wait()
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local progressEvent = remotes:WaitForChild("Progress") :: RemoteEvent
local levelUpEvent = remotes:WaitForChild("LevelUp") :: RemoteEvent
local announceEvent = remotes:WaitForChild("Announce") :: RemoteEvent
local discoveredEvent = remotes:WaitForChild("Discovered") :: RemoteEvent
local foragedEvent = remotes:WaitForChild("Foraged") :: RemoteEvent

local gui = UI.screen("EdelvaleProgress", 2)

local function stroke(label: TextLabel, transparency: number)
	label.TextStrokeColor3 = PINE
	label.TextStrokeTransparency = transparency
end

----------------------------------------------------------------------------
-- Level badge and XP bar
----------------------------------------------------------------------------

local dock = Instance.new("Frame")
dock.Name = "XPBar"
dock.AnchorPoint = Vector2.new(0.5, 1)
dock.Position = UDim2.new(0.5, 0, 1, -14)
dock.Size = UDim2.new(0.5, 0, 0, 46)
dock.BackgroundTransparency = 1
dock.Parent = gui
local limits = Instance.new("UISizeConstraint")
limits.MinSize = Vector2.new(260, 46)
limits.MaxSize = Vector2.new(420, 46)
limits.Parent = dock

local badge = Instance.new("Frame")
badge.Size = UDim2.fromOffset(46, 46)
badge.BackgroundColor3 = PINE
badge.BackgroundTransparency = 0.1
badge.Parent = dock
UI.corner(badge, 23)
local badgeRing = Instance.new("UIStroke")
badgeRing.Color = CREAM
badgeRing.Thickness = 2
badgeRing.Transparency = 0.2
badgeRing.Parent = badge
local lvKicker = UI.text(badge, "LV", Enum.Font.BuilderSansBold, 10, CREAM)
lvKicker.AutomaticSize = Enum.AutomaticSize.None
lvKicker.Size = UDim2.new(1, 0, 0, 12)
lvKicker.Position = UDim2.fromOffset(0, 6)
lvKicker.TextTransparency = 0.35
local levelLabel = UI.text(badge, "1", Enum.Font.BuilderSansExtraBold, 20, CREAM)
levelLabel.AutomaticSize = Enum.AutomaticSize.None
levelLabel.Size = UDim2.new(1, 0, 0, 22)
levelLabel.Position = UDim2.fromOffset(0, 17)

local info = Instance.new("Frame")
info.Position = UDim2.fromOffset(56, 0)
info.Size = UDim2.new(1, -56, 1, 0)
info.BackgroundTransparency = 1
info.Parent = dock

local rankLabel = UI.text(info, "Novice", Enum.Font.BuilderSansBold, 16, CREAM)
rankLabel.AutomaticSize = Enum.AutomaticSize.None
rankLabel.Size = UDim2.new(0.65, 0, 0, 20)
rankLabel.Position = UDim2.fromOffset(0, 4)
rankLabel.TextXAlignment = Enum.TextXAlignment.Left
rankLabel.RichText = true
stroke(rankLabel, 0.5)

local xpLabel = UI.text(info, "0 / 90 XP", Enum.Font.BuilderSansMedium, 13, CREAM)
xpLabel.AutomaticSize = Enum.AutomaticSize.None
xpLabel.AnchorPoint = Vector2.new(1, 0)
xpLabel.Size = UDim2.new(0.35, 0, 0, 20)
xpLabel.Position = UDim2.new(1, 0, 0, 6)
xpLabel.TextXAlignment = Enum.TextXAlignment.Right
stroke(xpLabel, 0.5)

local track = Instance.new("Frame")
track.Position = UDim2.fromOffset(0, 29)
track.Size = UDim2.new(1, 0, 0, 9)
track.BackgroundColor3 = PINE
track.BackgroundTransparency = 0.3
track.Parent = info
UI.corner(track, 5)
local trackEdge = Instance.new("UIStroke")
trackEdge.Color = CREAM
trackEdge.Transparency = 0.7
trackEdge.Parent = track
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.new(1, 1, 1)
fill.Parent = track
UI.corner(fill, 5)
local sheen = Instance.new("UIGradient")
sheen.Color = ColorSequence.new(CREAM, GOLD)
sheen.Parent = fill

local function render()
	local xpAttr = player:GetAttribute("XP")
	local xp = if type(xpAttr) == "number" then xpAttr else 0
	local level, into, needed = Levels.fromXp(xp)
	local rank = Levels.rankFor(level)
	local nextRank = Levels.nextRank(level)
	levelLabel.Text = tostring(level)
	local hint = if nextRank then string.format("  <font size=\"12\" transparency=\"0.35\">%s at Lv %d</font>", nextRank.title, nextRank.level) else ""
	rankLabel.Text = rank.title .. hint
	xpLabel.Text = if level >= Levels.MaxLevel then "Max level" else string.format("%d / %d XP", into, needed)
	local promoted = rank.index >= 2
	rankLabel.TextColor3 = if promoted then GOLD else CREAM
	badgeRing.Color = if promoted then GOLD else CREAM
	TweenService:Create(fill, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(math.clamp(into / needed, 0, 1), 1),
	}):Play()
end
player:GetAttributeChangedSignal("XP"):Connect(render)
render()

----------------------------------------------------------------------------
-- +XP popups
----------------------------------------------------------------------------

local inFlight = 0
progressEvent.OnClientEvent:Connect(function(amount: number, reason: string)
	inFlight += 1
	local lift = (inFlight - 1) * 22
	local pop = UI.text(gui, string.format("+%d XP  <font size=\"13\" transparency=\"0.25\">%s</font>", amount, reason), Enum.Font.BuilderSansBold, 17, GOLD)
	pop.RichText = true
	pop.AnchorPoint = Vector2.new(0.5, 1)
	pop.Position = UDim2.new(0.5, 0, 1, -66 - lift)
	stroke(pop, 0.35)
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(pop, info, { Position = UDim2.new(0.5, 0, 1, -110 - lift), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.7, function()
		pop:Destroy()
		inFlight -= 1
	end)
end)

----------------------------------------------------------------------------
-- Level up and rank up
----------------------------------------------------------------------------

local function popIn(frame: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Scale = 0.7
	scale.Parent = frame
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return scale
end

local function rankCeremony(title: string)
	local rank = Levels.Ranks[1]
	for _, r in Levels.Ranks do
		if r.title == title then
			rank = r
		end
	end
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.42)
	card.Size = UDim2.fromOffset(340, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = CREAM
	card.Parent = gui
	UI.corner(card, 18)
	local edge = Instance.new("UIStroke")
	edge.Color = GOLD
	edge.Thickness = 2
	edge.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 22)
	pad.PaddingBottom = UDim.new(0, 22)
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.Parent = card
	local stack = Instance.new("UIListLayout")
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.Padding = UDim.new(0, 8)
	stack.Parent = card
	UI.flowerIcon(card, 44, GOLD)
	local kicker = UI.text(card, UI.spaced("New rank"), Enum.Font.BuilderSansBold, 12, INK)
	kicker.TextTransparency = 0.4
	UI.text(card, string.format("You are now %s %s", rank.article, rank.title), Enum.Font.Merriweather, 26, INK)
	local body = UI.text(card, "Your nameplate shines gold, and you run a little faster.", Enum.Font.BuilderSans, 16, INK)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.Size = UDim2.new(1, 0, 0, 0)
	body.TextWrapped = true
	body.TextTransparency = 0.2
	local scale = popIn(card)
	task.delay(6, function()
		TweenService:Create(scale, TweenInfo.new(0.3), { Scale = 0 }):Play()
		task.wait(0.3)
		card:Destroy()
	end)
end

levelUpEvent.OnClientEvent:Connect(function(level: number, title: string, rankedUp: boolean)
	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.AutomaticSize = Enum.AutomaticSize.XY
	banner.BackgroundTransparency = 1
	banner.Parent = gui
	local stack = Instance.new("UIListLayout")
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.Padding = UDim.new(0, 2)
	stack.Parent = banner
	local kicker = UI.text(banner, UI.spaced("Level up"), Enum.Font.BuilderSansBold, 13, GOLD)
	stroke(kicker, 0.4)
	local big = UI.text(banner, "Level " .. level, Enum.Font.Merriweather, 46, CREAM)
	stroke(big, 0.3)
	local sub = UI.text(banner, title, Enum.Font.BuilderSansMedium, 16, CREAM)
	sub.TextTransparency = 0.15
	stroke(sub, 0.5)
	popIn(banner)
	task.delay(2.2, function()
		local fade = TweenInfo.new(0.5)
		for _, l in { kicker, big, sub } do
			TweenService:Create(l, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
		task.wait(0.55)
		banner:Destroy()
	end)
	if rankedUp then
		task.delay(2.4, rankCeremony, title)
	end
end)

----------------------------------------------------------------------------
-- Discoveries
----------------------------------------------------------------------------

local discoveryQueue: { { name: string, found: number, total: number } } = {}
local showingDiscovery = false

local function showDiscoveries()
	if showingDiscovery then
		return
	end
	showingDiscovery = true
	while #discoveryQueue > 0 do
		local item = table.remove(discoveryQueue, 1) :: { name: string, found: number, total: number }
		local banner = Instance.new("Frame")
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Position = UDim2.new(0.5, 0, 0, 62)
		banner.AutomaticSize = Enum.AutomaticSize.XY
		banner.BackgroundTransparency = 1
		banner.Parent = gui
		local stack = Instance.new("UIListLayout")
		stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
		stack.Padding = UDim.new(0, 2)
		stack.Parent = banner
		local kicker = UI.text(banner, UI.spaced(string.format("Discovered  %d of %d", item.found, item.total)), Enum.Font.BuilderSansBold, 12, CREAM)
		local name = UI.text(banner, item.name, Enum.Font.Merriweather, 32, CREAM)
		stroke(kicker, 0.5)
		stroke(name, 0.35)
		kicker.TextTransparency, name.TextTransparency = 1, 1
		kicker.TextStrokeTransparency, name.TextStrokeTransparency = 1, 1
		local fadeIn = TweenInfo.new(0.6)
		TweenService:Create(kicker, fadeIn, { TextTransparency = 0.2, TextStrokeTransparency = 0.5 }):Play()
		TweenService:Create(name, fadeIn, { TextTransparency = 0, TextStrokeTransparency = 0.35 }):Play()
		task.wait(3.4)
		local fadeOut = TweenInfo.new(0.8)
		TweenService:Create(kicker, fadeOut, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(name, fadeOut, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.85)
		banner:Destroy()
	end
	showingDiscovery = false
end

discoveredEvent.OnClientEvent:Connect(function(name: string, _xp: number, found: number, total: number)
	table.insert(discoveryQueue, { name = name, found = found, total = total })
	task.spawn(showDiscoveries)
end)

----------------------------------------------------------------------------
-- Rank-up announcements, posted to chat for everyone
----------------------------------------------------------------------------

announceEvent.OnClientEvent:Connect(function(message: string)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		general:DisplaySystemMessage(string.format("<font color=\"#FFD682\">%s</font>", message))
	end
end)

----------------------------------------------------------------------------
-- Forage you've gathered disappears for you until it regrows
----------------------------------------------------------------------------

local forageFolder = workspace:WaitForChild("Forage")
local hiddenUntil: { [Model]: number } = {}

local function setVisible(model: Model, visible: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Core" then
			d.Transparency = if visible then 0 else 1
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = visible
		end
	end
end

foragedEvent.OnClientEvent:Connect(function(id: number, respawn: number)
	local model = forageFolder:FindFirstChild(string.format("Forage_%02d", id))
	if not (model and model:IsA("Model")) then
		return
	end
	local untilTime = os.clock() + respawn
	hiddenUntil[model] = untilTime
	setVisible(model, false)
	task.delay(respawn, function()
		if hiddenUntil[model] == untilTime then
			hiddenUntil[model] = nil
			setVisible(model, true)
		end
	end)
end)
