--!strict
-- Poses skiers in code, no uploaded animations needed. Every client runs this for every
-- skier it can see; `compute` is pure so the tests can check it.

local SkierPose = {}

export type Look = {
	crouch: number, -- 0 standing tall, 1 full tuck
	tuck: number, -- 0..1, how much the arms and back fold in
	lean: number, -- radians the body is rolled into the turn, right positive
	air: number, -- 0..1
}

function SkierPose.compute(look: Look, legLength: number): { [string]: CFrame }
	local bend = 0.2 + 0.72 * look.crouch
	local drop = legLength * (1 - math.cos(bend))
	local back = -(0.3 + 0.75 * look.tuck)
	local shoulder = 0.55 + 0.4 * look.tuck
	local elbow = 0.85 + 0.75 * look.tuck
	local spread = 0.32 * (1 - look.tuck) + 0.5 * look.air
	-- Skiers tip the legs in and keep the shoulders level over the skis.
	local level = CFrame.Angles(0, 0, look.lean * 0.55)

	local leg = CFrame.Angles(bend, 0, 0)
	-- Poles trail behind, and tuck up under the arms at speed.
	local wrist = CFrame.Angles(-0.45 - 0.75 * look.tuck, 0, 0)
	local knee = CFrame.Angles(-2 * bend, 0, 0)
	return {
		Root = CFrame.new(0, -drop, 0),
		LeftHip = leg,
		RightHip = leg,
		LeftKnee = knee,
		RightKnee = knee,
		LeftAnkle = leg,
		RightAnkle = leg,
		Waist = level * CFrame.Angles(back, 0, 0),
		Neck = CFrame.Angles(-back * 0.8, 0, 0),
		LeftShoulder = CFrame.Angles(shoulder, 0, -spread),
		RightShoulder = CFrame.Angles(shoulder, 0, spread),
		LeftElbow = CFrame.Angles(elbow, 0, 0),
		RightElbow = CFrame.Angles(elbow, 0, 0),
		LeftWrist = wrist,
		RightWrist = wrist,
	}
end

type Rig = { joints: { [string]: any }, legLength: number, look: Look }
local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any

local function rigFor(character: Model): Rig?
	local rig = rigs[character]
	if rig then
		return rig
	end
	local upper = character:FindFirstChild("LeftUpperLeg") :: BasePart?
	local lower = character:FindFirstChild("LeftLowerLeg") :: BasePart?
	if not upper or not lower then
		return nil -- still loading, or an R6 body, which keeps its default pose
	end
	local joints = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			joints[descendant.Name] = descendant
		end
	end
	local made: Rig = {
		joints = joints,
		legLength = (upper.Size.Y + lower.Size.Y) * 0.725, -- hip joint to ankle joint
		look = { crouch = 0.3, tuck = 0, lean = 0, air = 0 },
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
	for name, transform in SkierPose.compute(look, rig.legLength) do
		local joint = rig.joints[name]
		if joint then
			joint.Transform = transform
		end
	end
end

function SkierPose.forget(character: Model)
	rigs[character] = nil
end

return SkierPose
