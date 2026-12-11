--[[
	Body: everything derived from a creature's shape, worked out once per
	build. Motion reads this every frame; nothing in here changes while the
	creature walks.

	Coordinates are the creature's root frame: ground at y = 0, forward is
	-Z (Roblox's LookVector), right is +X.

	What gets derived, and from what:
	  ride height and pitch   fitted so every leg can reach the ground
	  foot rest positions     under each hip, splayed by the leg's splay
	  gait groups             from leg count: alternating, trot, tripod, ripple
	  step duration           from leg length (longer legs step slower)
	  walk speed              stride over step time, so speed follows leg length
	  neck and tail           whatever lies ahead of the front legs and behind
	                          the rear legs gets springy follow-through
]]

local Body = {}

local SOCKET_DEPTH = 0.72 -- hips sit this far out from the spine, as a share of radius

local function cr(p0, p1, p2, p3, t)
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

local function crd(p0, p1, p2, p3, t)
	local t2 = t * t
	return 0.5 * ((-p0 + p2) + 2 * (2 * p0 - 5 * p1 + 4 * p2 - p3) * t + 3 * (-p0 + 3 * p1 - 3 * p2 + p3) * t2)
end

-- Node k of a side-view spine, with mirrored phantom nodes past each end.
local function node(pts, k)
	local n = #pts
	if k < 1 then
		local a, b = pts[1], pts[2]
		return 2 * a.x - b.x, 2 * a.y - b.y, a.r
	elseif k > n then
		local a, b = pts[n], pts[n - 1]
		return 2 * a.x - b.x, 2 * a.y - b.y, a.r
	end
	local p = pts[k]
	return p.x, p.y, p.r
end

-- Point, tangent and radius on the side-view spine at node parameter u (0 .. n-1).
local function sample2(pts, u)
	local n = #pts
	local i = math.clamp(math.floor(u), 0, n - 2)
	local t = math.clamp(u - i, 0, 1)
	local x0, y0, r0 = node(pts, i)
	local x1, y1, r1 = node(pts, i + 1)
	local x2, y2, r2 = node(pts, i + 2)
	local x3, y3, r3 = node(pts, i + 3)
	local x, y = cr(x0, x1, x2, x3, t), cr(y0, y1, y2, y3, t)
	local dx, dy = crd(x0, x1, x2, x3, t), crd(y0, y1, y2, y3, t)
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1e-6 then
		dx, dy, len = 1, 0, 1
	end
	local r = math.max(cr(r0, r1, r2, r3, t), 0.05)
	return x, y, dx / len, dy / len, r
end
Body.sample2 = sample2

local function hexToRgb(hex)
	local v = tonumber(string.sub(hex, 2), 16) or 0
	return bit32.rshift(v, 16) % 256, bit32.rshift(v, 8) % 256, v % 256
end

local function mixHex(a, b, t)
	local r1, g1, b1 = hexToRgb(a)
	local r2, g2, b2 = hexToRgb(b)
	local function ch(x, y)
		return math.clamp(math.floor(x + (y - x) * t + 0.5), 0, 255)
	end
	return string.format("#%02x%02x%02x", ch(r1, r2), ch(g1, g2), ch(b1, b2))
end
Body.mixHex = mixHex

local function smooth(e0, e1, x)
	if e1 <= e0 then
		return if x >= e1 then 1 else 0
	end
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

function Body.build(def, tuning)
	tuning = tuning or {}
	local spacing = math.clamp(tuning.BeadSpacing or 0.55, 0.25, 1.5)

	-- 1. Normalise so the lowest belly point is at y = 0.
	local minBelly = math.huge
	for _, p in def.spine do
		minBelly = math.min(minBelly, p.y - p.r)
	end
	local pts = {}
	for i, p in def.spine do
		pts[i] = { x = p.x, y = p.y - minBelly, r = p.r }
	end
	local n = #pts

	-- 2. Arc length, so leg positions and beads are spread evenly.
	local SUB = 16
	local arcU, arcS = { 0 }, { 0 }
	local px, py = sample2(pts, 0)
	local total = 0
	for k = 1, (n - 1) * SUB do
		local u = k / SUB
		local x, y = sample2(pts, u)
		total += math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
		arcU[k + 1] = u
		arcS[k + 1] = total
		px, py = x, y
	end
	local function uAtS(s)
		s = math.clamp(s, 0, total)
		local lo, hi = 1, #arcS
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if arcS[mid] < s then
				lo = mid
			else
				hi = mid
			end
		end
		local span = arcS[hi] - arcS[lo]
		local f = if span > 1e-9 then (s - arcS[lo]) / span else 0
		return arcU[lo] + (arcU[hi] - arcU[lo]) * f
	end
	local function sAtU(u)
		local k = math.clamp(u * SUB, 0, #arcS - 1)
		local i = math.floor(k)
		local f = k - i
		local a = arcS[i + 1]
		local b = arcS[math.min(i + 2, #arcS)]
		return a + (b - a) * f
	end

	-- 3. Fit ride height and pitch so each leg stands at its stance height.
	local legInfo = {}
	local mf, mg = 0, 0
	for k, leg in def.legs do
		local u = uAtS(leg.t * total)
		local x, y, tx, ty, r = sample2(pts, u)
		local nx, ny = -ty, tx -- up normal in the side view
		local theta = math.rad(leg.hipAngle)
		local sf = x + nx * math.cos(theta) * r * SOCKET_DEPTH
		local sy = y + ny * math.cos(theta) * r * SOCKET_DEPTH
		local L = leg.upper + leg.lower
		local ankle = leg.thickness * 0.9
		local h = leg.stance * L + ankle
		legInfo[k] = { u = u, sf = sf, sy = sy, h = h, L = L, ankle = ankle }
		mf += sf
		mg += h - sy
	end
	local nl = #def.legs
	local pitch = 0
	if nl > 0 then
		mf /= nl
		mg /= nl
		local var, cov = 0, 0
		for _, li in legInfo do
			var += (li.sf - mf) ^ 2
			cov += (li.sf - mf) * (li.h - li.sy - mg)
		end
		if var > 0.25 then
			pitch = math.clamp(math.atan(cov / var), -0.45, 0.45)
		end
	end
	local cp, sp = math.cos(pitch), math.sin(pitch)
	local function rot(f, y)
		return f * cp - y * sp, f * sp + y * cp
	end
	local y0 = 0
	if nl > 0 then
		for _, li in legInfo do
			local _, ry = rot(li.sf, li.sy)
			y0 += li.h - ry
		end
		y0 /= nl
	end
	-- keep the belly just off the ground; short legs on a thick body crouch
	local minY = math.huge
	for _, p in pts do
		local _, ry = rot(p.x, p.y)
		minY = math.min(minY, ry - p.r)
	end
	y0 = math.max(y0, 0.05 - minY)

	local function toRoot(f, y)
		local rf, ry = rot(f, y)
		return Vector3.new(0, ry + y0, -rf)
	end

	-- 4. Rest pose of the spine in the root frame.
	local restNodes, nodeS, nodeR = {}, {}, {}
	local top = 0
	for i, p in pts do
		restNodes[i] = toRoot(p.x, p.y)
		nodeS[i] = sAtU(i - 1) / total
		nodeR[i] = p.r
		top = math.max(top, restNodes[i].Y + p.r)
	end
	local segLen = {}
	for i = 1, n - 1 do
		segLen[i] = (restNodes[i + 1] - restNodes[i]).Magnitude
	end

	-- 5. Legs: hips, foot rest positions, gait groups.
	local legs = {}
	local uRear, uFront = math.huge, -math.huge
	local Lsum = 0
	for k, leg in def.legs do
		local li = legInfo[k]
		uRear = math.min(uRear, li.u)
		uFront = math.max(uFront, li.u)
		Lsum += li.L
		local x, y, tx, ty, r = sample2(pts, li.u)
		local c3 = toRoot(x, y)
		local nf, ny = rot(-ty, tx)
		local up3 = Vector3.new(0, ny, -nf)
		local theta = math.rad(leg.hipAngle)
		local rank = nl - k -- 0 for the front pair
		for _, side in { -1, 1 } do
			local dir = up3 * math.cos(theta) + Vector3.new(side, 0, 0) * math.sin(theta)
			local hip = c3 + dir * r * SOCKET_DEPTH
			local reach = math.sqrt(math.max((0.96 * li.L) ^ 2 - (hip.Y - li.ankle) ^ 2, 0))
			local out = math.min(leg.splay * li.L, reach * 0.9)
			local home = Vector3.new(hip.X + side * out, 0, hip.Z)
			table.insert(legs, {
				pair = k,
				side = side,
				u = li.u,
				hipAngle = theta,
				socketDepth = r * SOCKET_DEPTH,
				upper = leg.upper,
				lower = leg.lower,
				L = li.L,
				thickness = leg.thickness,
				ankle = li.ankle,
				foot = leg.foot,
				knee = leg.knee,
				home = home,
				restHip = hip,
				group = (rank + (if side > 0 then 1 else 0)) % 2,
			})
		end
	end
	local Lavg = if nl > 0 then Lsum / nl else 2

	-- 6. Which spine nodes get follow-through.
	local tailEnd, neckStart = 0, n + 1
	if nl > 0 then
		for i = 1, n do
			if (i - 1) < uRear - 0.35 then
				tailEnd = i
			end
		end
		for i = n, 1, -1 do
			if (i - 1) > uFront + 0.35 then
				neckStart = i
			end
		end
		-- keep springs off the nodes that shape the curve around the hips
		tailEnd = math.min(tailEnd, math.floor(uRear))
		neckStart = math.max(neckStart, math.floor(uFront) + 3)
	else
		tailEnd = math.floor(n / 2) - 1
		neckStart = math.floor(n / 2) + 2
	end
	local tRear = if nl > 0 then sAtU(uRear) / total else 0.4
	local tFront = if nl > 0 then sAtU(uFront) / total else 0.6
	local tMid = (tRear + tFront) / 2
	local swayWeight, leanWeight = {}, {}
	for i = 1, n do
		swayWeight[i] = 0.35 + 2.2 * math.abs(nodeS[i] - tMid)
		leanWeight[i] = if i <= tailEnd then (tailEnd - i + 1) / math.max(tailEnd, 1) else 0
	end

	-- 7. Parts: body beads, eyes, then five per leg.
	local colors = def.colors
	local parts = {}
	local beads = {}
	local s = 0
	local guard = 0
	local step = spacing
	-- widen spacing on very long bodies so the part count stays sane
	do
		local count, ss = 0, 0
		while ss <= total do
			local _, _, _, _, r = sample2(pts, uAtS(ss))
			ss += math.max(0.1, r * step)
			count += 1
		end
		if count > 90 then
			step *= count / 90
		end
	end
	while s <= total + 1e-6 and guard < 200 do
		guard += 1
		local u = uAtS(s)
		local _, _, _, _, r = sample2(pts, u)
		local t = s / total
		local col = colors.body
		if t < tRear then
			col = mixHex(colors.tail, colors.body, smooth(0, tRear, t))
		elseif t > tFront then
			col = mixHex(colors.body, colors.head, smooth(tFront, 1, t))
		end
		if math.floor(s / math.max(r * 2.6, 0.4)) % 2 == 0 then
			col = mixHex(col, "#000000", 0.06)
		end
		table.insert(beads, { u = u, r = r })
		table.insert(parts, { shape = "ball", size = Vector3.new(r * 2, r * 2, r * 2), color = col })
		if s >= total then
			break
		end
		s = math.min(s + math.max(0.1, r * step), total)
	end

	local headU = math.max(n - 1 - 0.55, 0)
	local _, _, _, _, headR = sample2(pts, headU)
	local eyeR = headR * 0.36
	local eyeStart = #parts + 1
	for _ = 1, 2 do
		table.insert(parts, { shape = "ball", size = Vector3.new(eyeR * 2, eyeR * 2, eyeR * 2), color = colors.eye })
		local pr = eyeR * 1.1
		table.insert(parts, { shape = "ball", size = Vector3.new(pr, pr, pr), color = colors.pupil })
	end

	local legStart = #parts + 1
	for _, leg in legs do
		local th = leg.thickness
		table.insert(parts, { shape = "cyl", size = Vector3.new(leg.upper, th * 2, th * 2), color = colors.leg })
		table.insert(parts, { shape = "cyl", size = Vector3.new(leg.lower, th * 1.5, th * 1.5), color = colors.leg })
		table.insert(parts, { shape = "ball", size = Vector3.new(th * 1.9, th * 1.9, th * 1.9), color = colors.leg })
		table.insert(parts, { shape = "ball", size = Vector3.new(th * 1.5, th * 1.5, th * 1.5), color = colors.foot })
		table.insert(parts, { shape = "ellipsoid", size = Vector3.new(th * 2.4, th * 1.1, leg.foot), color = colors.foot })
	end

	-- 8. Timing and speed. A foot travels about one leg length per step, and
	-- longer legs swing slower, like a pendulum.
	local stepDur = math.clamp(0.17 * math.sqrt(Lavg / 3), 0.1, 0.38)
	if nl >= 3 then
		stepDur *= 0.85 -- many-legged gaits take quicker, shorter steps
	end
	local walkSpeed = math.clamp(Lavg / (2 * stepDur), 5, 22) * (tuning.WalkSpeedScale or 1)

	local maxR = 0
	for _, p in pts do
		maxR = math.max(maxR, p.r)
	end
	local centerY = 0
	do
		local uMid = if nl > 0 then (uRear + uFront) / 2 else (n - 1) / 2
		local x, y = sample2(pts, uMid)
		centerY = toRoot(x, y).Y
	end

	return {
		def = def,
		pts = pts,
		n = n,
		total = total,
		uAtS = uAtS,
		restNodes = restNodes,
		nodeS = nodeS,
		nodeR = nodeR,
		segLen = segLen,
		tailEnd = tailEnd,
		neckStart = neckStart,
		swayWeight = swayWeight,
		leanWeight = leanWeight,
		legs = legs,
		beads = beads,
		headU = headU,
		headR = headR,
		eyeR = eyeR,
		eyeStart = eyeStart,
		legStart = legStart,
		parts = parts,
		pitch = pitch,
		rideHeight = y0,
		centerY = centerY,
		height = top,
		width = maxR * 2,
		legLength = Lavg,
		stepDur = stepDur,
		walkSpeed = walkSpeed,
		gait = #def.legs,
	}
end

return Body
