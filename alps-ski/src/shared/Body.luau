--!strict
-- Measures a character, so riders stand on the snow and gear fits, whatever the
-- avatar's scale and whether it is a modern (R15) or classic blocky (R6) body.

local Body = {}

export type Hand = { part: BasePart, grip: CFrame }
export type Fit = {
	root: BasePart,
	sole: number, -- from the middle of the root part down to the ground, negative
	stance: number, -- from the middle out to each ski
	scale: number,
	head: BasePart?,
	headScale: Vector3, -- against a head 1.2 studs across
	torso: BasePart?,
	torsoScale: Vector3, -- against a torso 2 x 1.6 x 1
	torsoLift: number, -- from the torso part's middle up to the middle of the chest
	hands: { Left: Hand?, Right: Hand? },
}

function Body.isClassic(humanoid: Humanoid): boolean
	return humanoid.RigType == Enum.HumanoidRigType.R6
end

-- Middle of the root part above the ground, standing.
function Body.height(humanoid: Humanoid, root: BasePart): number
	local height = humanoid.HipHeight + root.Size.Y / 2
	-- Classic bodies leave the legs, as long as the root is tall, out of HipHeight.
	return if Body.isClassic(humanoid) then height + root.Size.Y else height
end

local function part(character: Instance, name: string): BasePart?
	local found = character:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

function Body.fit(character: Instance): Fit?
	local root = part(character, "HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil
	end
	local classic = Body.isClassic(humanoid)

	local head = part(character, "Head")
	local headScale = Vector3.one
	if head then
		local size = head.Size
		if head:FindFirstChildOfClass("SpecialMesh") then
			-- An old-style head: the part is wider than the face drawn on it.
			size = Vector3.one * size.Y * 1.25
		end
		headScale = size / 1.2
	end

	local torso = part(character, if classic then "Torso" else "UpperTorso")
	local torsoScale, torsoLift = Vector3.one, 0
	if torso then
		-- A classic torso is one long block; the chest is its upper part.
		local tall = if classic then torso.Size.Y * 0.8 else torso.Size.Y
		torsoScale = Vector3.new(torso.Size.X / 2, tall / 1.6, torso.Size.Z)
		torsoLift = (torso.Size.Y - tall) / 2
	end

	local function hand(side: string): Hand?
		local held = part(character, if classic then side .. " Arm" else side .. "Hand")
		if not held then
			return nil
		end
		return { part = held, grip = CFrame.new(0, if classic then -held.Size.Y / 2 else 0, 0) }
	end

	return {
		root = root,
		sole = -Body.height(humanoid, root),
		stance = root.Size.X * 0.27,
		scale = math.clamp(root.Size.Y / 2, 0.6, 1.4),
		head = head,
		headScale = headScale,
		torso = torso,
		torsoScale = torsoScale,
		torsoLift = torsoLift,
		hands = { Left = hand("Left"), Right = hand("Right") },
	}
end

return Body
