--!strict
-- Small modelling kit: grids, tubes and rounded boxes with smooth normals, collected
-- into the vertex and corner lists MeshKit turns into a MeshPart.

local FrameBudget = require(script.Parent.FrameBudget)
local MeshKit = require(script.Parent.MeshKit)

local Shape = {}
Shape.__index = Shape

export type Point = { at: Vector3, color: Color3?, uv: Vector2? }
export type Shape = typeof(setmetatable(
	{} :: {
		vertices: { MeshKit.Vertex },
		corners: { number },
	},
	Shape
))

function Shape.new(): Shape
	return setmetatable({ vertices = {}, corners = {} }, Shape) :: any
end

-- A grid of points, `point(row, column)` with both from 0 to 1, facing away from
-- `middle`. Where two edges of the grid meet, they are shaded as one surface.
function Shape.sheet(
	self: Shape,
	rows: number,
	columns: number,
	middle: Vector3,
	point: (number, number) -> Point
)
	local first = #self.vertices
	local width = columns + 1
	local normals = table.create((rows + 1) * width, Vector3.zero)
	local at: { Vector3 } = {}
	for row = 0, rows do
		for column = 0, columns do
			local made = point(row / rows, column / columns)
			table.insert(at, made.at)
			table.insert(self.vertices, {
				position = made.at,
				normal = Vector3.yAxis,
				color = made.color,
				uv = made.uv,
			})
		end
		FrameBudget.breathe()
	end
	local faces = {}
	local outward = 0
	local function face(a: number, b: number, c: number)
		local cross = (at[b] - at[a]):Cross(at[c] - at[a])
		if cross.Magnitude < 1e-7 then
			return -- pinched to a point, at a pole
		end
		normals[a] += cross
		normals[b] += cross
		normals[c] += cross
		outward += cross:Dot((at[a] + at[b] + at[c]) / 3 - middle)
		table.insert(faces, { a, b, c })
	end
	for row = 0, rows - 1 do
		for column = 1, columns do
			local a = row * width + column
			local b, c, d = a + 1, a + width, a + width + 1
			face(a, c, b)
			face(b, c, d)
		end
	end
	-- Points in the same place share a normal, unless they are on opposite faces.
	local together: { [string]: Vector3 } = {}
	local function key(p: Vector3): string
		return string.format("%.3f %.3f %.3f", p.X + 1e-5, p.Y + 1e-5, p.Z + 1e-5)
	end
	for index, normal in normals do
		local k = key(at[index])
		together[k] = (together[k] or Vector3.zero) + normal
	end
	local flip = if outward < 0 then -1 else 1
	for index = 1, #at do
		local normal = together[key(at[index])]
		if normal.Magnitude < 1e-7 then
			normal = Vector3.yAxis
		end
		self.vertices[first + index].normal = normal.Unit * flip
	end
	for _, corner in faces do
		local a, b, c = corner[1], corner[2], corner[3]
		if flip < 0 then
			b, c = c, b
		end
		table.insert(self.corners, first + a)
		table.insert(self.corners, first + b)
		table.insert(self.corners, first + c)
	end
end

-- A round bar along `path`. `radius` may be one number or one for each point.
function Shape.tube(
	self: Shape,
	path: { Vector3 },
	radius: number | { number },
	sides: number,
	color: Color3 | { Color3 }
)
	local count = #path
	local frames = {}
	local side: Vector3? = nil
	for index = 1, count do
		local along = path[math.min(index + 1, count)] - path[math.max(index - 1, 1)]
		local forward = along.Unit
		local across = side or (if math.abs(forward.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis)
		local x = (across - forward * across:Dot(forward)).Unit
		side = x
		frames[index] = { x = x, y = forward:Cross(x) }
	end
	-- Two extra rings, shrunk to a point, close the ends.
	local rings = count + 1
	local middle = (path[1] + path[count]) / 2
	local first = #self.vertices
	self:sheet(rings, sides, middle, function(row, column)
		local ring = math.round(row * rings)
		local index = math.clamp(ring, 1, count)
		local size = if typeof(radius) == "table" then radius[index] else radius :: number
		if ring == 0 or ring == rings then
			size = 0
		end
		local angle = column * math.pi * 2
		local frame = frames[index]
		return {
			at = path[index] + (frame.x * math.cos(angle) + frame.y * math.sin(angle)) * size,
			color = if typeof(color) == "table" then color[index] else color :: Color3,
		}
	end)
	-- Curved bars can fool the inside-out check, so settle it from the bar itself.
	local vertex = self.vertices[first + (sides + 1) + 1]
	if vertex.normal:Dot(vertex.position - path[1]) < 0 then
		for index = first + 1, #self.vertices do
			self.vertices[index].normal = -self.vertices[index].normal
		end
		for corner = 1, #self.corners, 3 do
			if self.corners[corner] > first then
				self.corners[corner + 1], self.corners[corner + 2] =
					self.corners[corner + 2], self.corners[corner + 1]
			end
		end
	end
end

-- A box with soft edges. `round` runs from 0, a plain box, to 1, an egg.
function Shape.block(self: Shape, frame: CFrame, size: Vector3, round: number, color: Color3, detail: number?)
	local steps = detail or 3
	local half = size / 2
	local radius = math.min(half.X, half.Y, half.Z) * math.max(round, 0.02)
	local inner = half - Vector3.one * radius
	local rows, columns = steps * 2 + 1, steps * 4 + 4
	self:sheet(rows, columns, frame.Position, function(row, column)
		-- Walk a ball's surface, pushing each eighth out to its own corner of the box.
		local r, c = math.round(row * rows), math.round(column * columns)
		local top = r <= steps
		local polar = (if top then r else r - 1) / (steps * 2) * math.pi
		local quarter = math.floor(c / (steps + 1)) % 4
		local within = c % (steps + 1)
		local angle = (quarter + within / steps) * math.pi / 2
		local out =
			Vector3.new(math.sin(polar) * math.cos(angle), math.cos(polar), math.sin(polar) * math.sin(angle))
		local corner = Vector3.new(
			if quarter == 0 or quarter == 3 then inner.X else -inner.X,
			if top then inner.Y else -inner.Y,
			if quarter < 2 then inner.Z else -inner.Z
		)
		return { at = frame:PointToWorldSpace(corner + out * radius), color = color }
	end)
	-- The poles of that ball leave the flat top and bottom open: cap them.
	for sign = -1, 1, 2 do
		self:sheet(1, 1, frame.Position, function(row, column)
			local p = Vector3.new((column * 2 - 1) * inner.X, sign * half.Y, (row * 2 - 1) * inner.Z)
			return { at = frame:PointToWorldSpace(p), color = color }
		end)
	end
end

function Shape.part(self: Shape, options: MeshKit.Options?): MeshPart?
	return MeshKit.part(self.vertices, self.corners, options)
end

return Shape
