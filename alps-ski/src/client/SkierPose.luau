--!strict
-- Poses skiers in code, no uploaded animations needed. Every client runs this for every
-- skier it can see. `advance` and `compute` are pure so the tests can check them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)

local SkierPose = {}

export type Look = {
	crouch: number, -- 0 standing tall, 1 full tuck
	tuck: number, -- 0..1, how much the arms and back fold in
	lean: number, -- radians the body is rolled into the turn, right positive
	air: number, -- 0..1
	speed: number?, -- studs a second; poles are only planted on the move
}

-- Small moves laid over the look.
export type Extras = {
	plant: number, -- pole plant: -1..0 with the left pole, 0..1 with the right
	wobble: number, -- -1..1, rocking after a big landing
	cheer: number, -- 0..1, arms up
	pump: number, -- -1..1, arms bouncing during a cheer
	sway: number, -- -1..1, slow breath when standing still
}

export type Moves = {
	side: number,
	plantAt: number,
	plantSide: number,
	airTime: number,
	wobbleAt: number,
	wobbleSize: number,
}

local PLANT_TIME = 0.42
local WOBBLE_TIME = 1.1
local CHEER_TIME = 2.6
SkierPose.CheerTime = CHEER_TIME

local NONE: Extras = { plant = 0, wobble = 0, cheer = 0, pump = 0, sway = 0 }

function SkierPose.moves(): Moves
	return { side = 0, plantAt = -10, plantSide = 1, airTime = 0, wobbleAt = -10, wobbleSize = 0 }
end

-- Works out the small moves from how the skier is moving. `now` is in seconds and
-- `cheeredFor` is how long ago they won a medal.
function SkierPose.advance(moves: Moves, target: Look, now: number, dt: number, cheeredFor: number): Extras
	local speed = target.speed or 0
	-- A pole goes in as each new turn starts, on the inside of it.
	local side = if math.abs(target.lean) > 0.1 then math.sign(target.lean) else moves.side
	if side ~= moves.side then
		if target.tuck < 0.5 and target.air < 0.5 and speed > 15 and now - moves.plantAt > 0.5 then
			moves.plantAt = now
			moves.plantSide = side
		end
		moves.side = side
	end
	if target.air > 0.5 then
		moves.airTime += dt
	else
		if moves.airTime > 0.7 then
			moves.wobbleAt = now
			moves.wobbleSize = math.clamp(moves.airTime / 1.8, 0.35, 1)
		end
		moves.airTime = 0
	end

	local plant = (now - moves.plantAt) / PLANT_TIME
	local wobble = (now - moves.wobbleAt) / WOBBLE_TIME
	local cheer = if cheeredFor >= 0 and cheeredFor < CHEER_TIME
		then math.clamp(cheeredFor / 0.3, 0, 1) * math.clamp((CHEER_TIME - cheeredFor) / 0.5, 0, 1)
		else 0
	return {
		plant = if plant < 1 then math.sin(plant * math.pi) * moves.plantSide else 0,
		wobble = if wobble < 1
			then math.sin(wobble * math.pi * 5) * (1 - wobble) ^ 1.5 * moves.wobbleSize
			else 0,
		cheer = cheer,
		pump = math.sin(cheeredFor * 11) * cheer,
		sway = math.sin(now * 1.5) * math.clamp(1 - speed / 4, 0, 1),
	}
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

type Arm = { raise: number, spread: number, elbow: number, wrist: number }
local function arm(look: Look, extras: Extras, side: number): Arm
	local plant = math.max(extras.plant * side, 0)
	local rock = extras.wobble * side
	local raise = 0.55 + 0.4 * look.tuck + 0.35 * look.air + 0.7 * plant + 0.6 * rock + 0.02 * extras.sway
	local spread = 0.32 * (1 - look.tuck) + 0.75 * look.air + 0.7 * math.abs(extras.wobble)
	local elbow = 0.85 + 0.75 * look.tuck - 0.45 * look.air - 0.3 * plant
	-- Poles trail behind, and tuck up under the arms at speed.
	local wrist = -0.45 - 0.75 * look.tuck + 0.45 * plant
	local cheer = extras.cheer
	return {
		raise = mix(raise, 2.75 + 0.18 * extras.pump, cheer),
		spread = mix(spread, 0.42, cheer),
		elbow = mix(elbow, 0.3 - 0.25 * extras.pump, cheer),
		wrist = mix(wrist, 0.95, cheer),
	}
end

-- Joint turns for a modern body.
function SkierPose.compute(look: Look, legLength: number, given: Extras?): { [string]: CFrame }
	local extras: Extras = given or NONE
	local crouch = mix(look.crouch, 0.1, extras.cheer) + 0.02 * extras.sway + 0.12 * math.abs(extras.wobble)
	local bend = 0.2 + 0.72 * crouch
	local drop = legLength * (1 - math.cos(bend))
	local back = -mix(0.3 + 0.75 * look.tuck, 0.02, extras.cheer) + 0.012 * extras.sway
	-- Skiers tip the legs in and keep the shoulders level over the skis.
	local level = CFrame.Angles(0, 0, look.lean * 0.55 + extras.wobble * 0.3)
	-- Eyes go where the turn is going.
	local gaze = CFrame.Angles(0, -look.lean * 0.6, 0)

	local leg = CFrame.Angles(bend, 0, 0)
	local knee = CFrame.Angles(-2 * bend, 0, 0)
	local left, right = arm(look, extras, -1), arm(look, extras, 1)
	return {
		Root = CFrame.new(0, -drop, 0),
		LeftHip = leg,
		RightHip = leg,
		LeftKnee = knee,
		RightKnee = knee,
		LeftAnkle = leg,
		RightAnkle = leg,
		Waist = level * CFrame.Angles(back, 0, 0),
		Neck = CFrame.Angles(-back * 0.8 + 0.12 * extras.cheer, 0, 0) * gaze,
		LeftShoulder = CFrame.Angles(left.raise, 0, -left.spread),
		RightShoulder = CFrame.Angles(right.raise, 0, right.spread),
		LeftElbow = CFrame.Angles(left.elbow, 0, 0),
		RightElbow = CFrame.Angles(right.elbow, 0, 0),
		LeftWrist = CFrame.Angles(left.wrist, 0, 0),
		RightWrist = CFrame.Angles(right.wrist, 0, 0),
	}
end

-- The same for a classic blocky body, which has no knees or elbows: it bows from the hips
-- while the legs stay planted on the skis. `hip` is from the middle of the torso down.
-- These turns are in the body's own axes; `apply` changes them into each joint's.
function SkierPose.computeClassic(look: Look, hip: number, given: Extras?): { [string]: CFrame }
	local extras: Extras = given or NONE
	local bow = mix(0.12 + 0.4 * look.crouch + 0.45 * look.tuck, 0, extras.cheer) + 0.012 * extras.sway
	local turn = CFrame.Angles(-bow, 0, 0) * CFrame.Angles(0, 0, look.lean * 0.22 + extras.wobble * 0.15)
	local hips = Vector3.new(0, -hip, 0)
	local body = CFrame.new(hips - turn * hips) * turn
	-- Undoes everything the torso does, seen from that hip, so the leg does not move at all.
	local function planted(side: number): CFrame
		local socket = CFrame.new(side * hip, -hip, 0)
		return socket:Inverse() * body:Inverse() * socket
	end
	local left, right = arm(look, extras, -1), arm(look, extras, 1)
	-- One straight arm does the work of upper arm, elbow and wrist.
	local function whole(a: Arm, side: number): CFrame
		return CFrame.Angles(a.raise + a.elbow * 0.35 + bow * 0.4, 0, side * a.spread * 0.6)
	end
	return {
		RootJoint = body,
		["Left Hip"] = planted(-1),
		["Right Hip"] = planted(1),
		Neck = CFrame.Angles(bow * 0.8, 0, 0) * CFrame.Angles(0, -look.lean * 0.6, 0),
		["Left Shoulder"] = whole(left, -1),
		["Right Shoulder"] = whole(right, 1),
	}
end

type Rig = {
	joints: { [string]: any },
	classic: boolean,
	reach: number, -- leg length, or torso to hip on a classic body
	look: Look,
	moves: Moves,
}
local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any

local function rigFor(character: Model): Rig?
	local rig = rigs[character]
	if rig then
		return rig
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local classic = Body.isClassic(humanoid)
	local reach
	if classic then
		local torso = character:FindFirstChild("Torso") :: BasePart?
		if not torso or not character:FindFirstChild("Right Leg") then
			return nil -- still loading
		end
		reach = torso.Size.Y / 2
	else
		local upper = character:FindFirstChild("LeftUpperLeg") :: BasePart?
		local lower = character:FindFirstChild("LeftLowerLeg") :: BasePart?
		if not upper or not lower then
			return nil
		end
		reach = (upper.Size.Y + lower.Size.Y) * 0.725 -- hip joint to ankle joint
	end
	local joints = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			joints[descendant.Name] = descendant
		end
	end
	local made: Rig = {
		joints = joints,
		classic = classic,
		reach = reach,
		look = { crouch = 0.3, tuck = 0, lean = 0, air = 0 },
		moves = SkierPose.moves(),
	}
	rigs[character] = made
	return made
end

-- Call from PreSimulation, after the Animator has written its own pose.
function SkierPose.apply(character: Model, target: Look, dt: number)
	local rig = rigFor(character)
	if not rig then
		return
	end
	local t = 1 - math.exp(-10 * dt)
	local look = rig.look
	look.crouch += (target.crouch - look.crouch) * t
	look.tuck += (target.tuck - look.tuck) * t
	look.lean += (target.lean - look.lean) * t
	look.air += (target.air - look.air) * t

	local now = Workspace:GetServerTimeNow()
	local cheered = character:GetAttribute("Cheer")
	local extras = SkierPose.advance(
		rig.moves,
		target,
		now,
		dt,
		if typeof(cheered) == "number" then now - cheered else -1
	)
	if rig.classic then
		for name, turn in SkierPose.computeClassic(look, rig.reach, extras) do
			local joint = rig.joints[name]
			if joint then
				local axes = joint.C0.Rotation
				joint.Transform = axes:Inverse() * turn * axes
			end
		end
	else
		for name, transform in SkierPose.compute(look, rig.reach, extras) do
			local joint = rig.joints[name]
			if joint then
				joint.Transform = transform
			end
		end
	end
end

function SkierPose.forget(character: Model)
	rigs[character] = nil
end

return SkierPose
