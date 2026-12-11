--[[
	Every feel value for the walk, in one place.

	These are the Roblox version of Godot's @export vars: the server copies
	them onto ReplicatedStorage.Tuning as attributes, and the client reads
	them every frame. Select Tuning in the Explorer while playing and edit
	them in the Properties panel to see the walk change live.
]]

return {
	-- legs
	StepHeight = 0.16, -- how high a foot lifts, as a share of leg length
	StepTrigger = 0.95, -- how far a foot lags before it steps (1 = one full stride)
	LeadTime = 1.0, -- how far ahead a foot lands, in step durations
	StepSpeed = 1.0, -- multiplies step speed; above 1 is snappier
	SettleDistance = 0.22, -- a resting foot re-plants when off by this share of leg length

	-- body
	BobAmount = 0.05, -- how much the body dips while feet are in the air
	SwayAmount = 1.0, -- side-to-side spine wave while walking
	TurnLean = 0.35, -- how far the tail swings out on turns
	TurnBank = 0.08, -- how much the body leans into turns

	-- secondary motion (follow-through)
	TailStiffness = 55,
	TailDamping = 7,
	NeckStiffness = 120,
	NeckDamping = 11,

	-- build
	BeadSpacing = 0.55, -- body bead spacing as a share of body radius (smaller = smoother)
	WalkSpeedScale = 1.0, -- multiplies the walk speed derived from leg length
}
