-- Minimal Roblox stand-ins (Vector3, CFrame, Random, Enum, game) for running client modules
-- outside Studio (tools/GaitSim). Only what Gait uses.
local V = {}
V.__index = function(self, key)
	if key == "Magnitude" then
		return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
	elseif key == "Unit" then
		local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		if m == 0 then
			return Vector3.new(0 / 0, 0 / 0, 0 / 0)
		end
		return Vector3.new(self.X / m, self.Y / m, self.Z / m)
	end
	return V[key]
end
function V.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function V.Cross(a, b)
	return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function V.Lerp(a, b, t)
	return a + (b - a) * t
end
V.__add = function(a, b)
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__sub = function(a, b)
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__unm = function(a)
	return Vector3.new(-a.X, -a.Y, -a.Z)
end
V.__mul = function(a, b)
	if type(a) == "number" then
		return Vector3.new(b.X * a, b.Y * a, b.Z * a)
	elseif type(b) == "number" then
		return Vector3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b)
	return Vector3.new(a.X / b, a.Y / b, a.Z / b)
end
V.__tostring = function(a)
	return string.format("(%.3f, %.3f, %.3f)", a.X, a.Y, a.Z)
end
V.__type = "Vector3"

Vector3 = {}
function Vector3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V)
end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.yAxis = Vector3.new(0, 1, 0)

-- CFrame: rotation rows r (3x3) and position p
local C = {}
local function mk(r, p)
	return setmetatable({ r = r, p = p }, C)
end
local function mul33(a, b)
	local o = {}
	for i = 1, 3 do
		o[i] = {}
		for j = 1, 3 do
			o[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
		end
	end
	return o
end
local function apply(r, v)
	return Vector3.new(r[1][1] * v.X + r[1][2] * v.Y + r[1][3] * v.Z, r[2][1] * v.X + r[2][2] * v.Y + r[2][3] * v.Z, r[3][1] * v.X + r[3][2] * v.Y + r[3][3] * v.Z)
end
local function transpose(r)
	return { { r[1][1], r[2][1], r[3][1] }, { r[1][2], r[2][2], r[3][2] }, { r[1][3], r[2][3], r[3][3] } }
end
local I = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
C.__index = function(self, key)
	if key == "Position" then
		return self.p
	elseif key == "X" then
		return self.p.X
	elseif key == "Y" then
		return self.p.Y
	elseif key == "Z" then
		return self.p.Z
	elseif key == "RightVector" then
		return Vector3.new(self.r[1][1], self.r[2][1], self.r[3][1])
	elseif key == "UpVector" then
		return Vector3.new(self.r[1][2], self.r[2][2], self.r[3][2])
	elseif key == "Rotation" then
		return setmetatable({ p = Vector3.new(0, 0, 0), r = self.r }, C)
	elseif key == "LookVector" then
		return Vector3.new(-self.r[1][3], -self.r[2][3], -self.r[3][3])
	end
	return C[key]
end
C.__add = function(a, b)
	return mk(a.r, a.p + b)
end
C.__sub = function(a, b)
	return mk(a.r, a.p - b)
end
C.__mul = function(a, b)
	if getmetatable(b) == V then
		return apply(a.r, b) + a.p
	end
	return mk(mul33(a.r, b.r), apply(a.r, b.p) + a.p)
end
function C.ToAxisAngle(a)
	local r = a.r
	local angle = math.acos(math.clamp((r[1][1] + r[2][2] + r[3][3] - 1) / 2, -1, 1))
	local axis = Vector3.new(r[3][2] - r[2][3], r[1][3] - r[3][1], r[2][1] - r[1][2])
	return axis.Magnitude > 1e-9 and axis.Unit or Vector3.new(1, 0, 0), angle
end
function C.Inverse(a)
	local t = transpose(a.r)
	return mk(t, -apply(t, a.p))
end
function C.PointToWorldSpace(a, v)
	return apply(a.r, v) + a.p
end
function C.PointToObjectSpace(a, v)
	return apply(transpose(a.r), v - a.p)
end
function C.VectorToObjectSpace(a, v)
	return apply(transpose(a.r), v)
end
function C.VectorToWorldSpace(a, v)
	return apply(a.r, v)
end
function C.ToObjectSpace(a, b)
	return a:Inverse() * b
end
-- axis-angle of a rotation matrix
local function toAxisAngle(r)
	local tr = r[1][1] + r[2][2] + r[3][3]
	local angle = math.acos(math.clamp((tr - 1) / 2, -1, 1))
	if angle < 1e-7 then
		return Vector3.new(0, 1, 0), 0
	end
	local axis = Vector3.new(r[3][2] - r[2][3], r[1][3] - r[3][1], r[2][1] - r[1][2])
	if axis.Magnitude < 1e-7 then
		return Vector3.new(0, 1, 0), angle -- (180 degrees: rare here)
	end
	return axis.Unit, angle
end
function C.Lerp(a, b, t)
	local rel = transpose(a.r)
	rel = mul33(rel, b.r)
	local axis, angle = toAxisAngle(rel)
	local rot = CFrame.fromAxisAngle(axis, angle * t)
	return mk(mul33(a.r, rot.r), a.p + (b.p - a.p) * t)
end
function C.GetComponents(a)
	return a.p.X, a.p.Y, a.p.Z
end
C.__type = "CFrame"

CFrame = {}
function CFrame.new(x, y, z)
	if getmetatable(x) == V then
		return mk(I, x)
	end
	return mk(I, Vector3.new(x or 0, y or 0, z or 0))
end
local function rx(a)
	local c, s = math.cos(a), math.sin(a)
	return { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } }
end
local function ry(a)
	local c, s = math.cos(a), math.sin(a)
	return { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } }
end
local function rz(a)
	local c, s = math.cos(a), math.sin(a)
	return { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } }
end
function CFrame.Angles(x, y, z)
	return mk(mul33(mul33(rx(x), ry(y)), rz(z)), Vector3.zero)
end
function CFrame.fromAxisAngle(axis, angle)
	local u = axis.Unit
	local c, s, t = math.cos(angle), math.sin(angle), 1 - math.cos(angle)
	local x, y, z = u.X, u.Y, u.Z
	return mk({
		{ t * x * x + c, t * x * y - s * z, t * x * z + s * y },
		{ t * x * y + s * z, t * y * y + c, t * y * z - s * x },
		{ t * x * z - s * y, t * y * z + s * x, t * z * z + c },
	}, Vector3.zero)
end
CFrame.identity = CFrame.new(0, 0, 0)

local nativeTypeof = typeof
typeof = function(v)
	local mt = type(v) == "table" and getmetatable(v)
	if mt == V then
		return "Vector3"
	elseif mt == C then
		return "CFrame"
	end
	return nativeTypeof and nativeTypeof(v) or type(v)
end

Random = {}
function Random.new(seed)
	local state = seed or 12345
	return {
		NextNumber = function(_, a, b)
			state = (state * 1103515245 + 12345) % 2147483648
			local u = state / 2147483648
			return (a or 0) + ((b or 1) - (a or 0)) * u
		end,
	}
end

Enum = { Material = { Air = "Air", Plastic = "Plastic" } }

local workspaceMock = { Gravity = 196.2 }
local shared = {}
game = {
	GetService = function(_, name)
		if name == "Workspace" then
			return workspaceMock
		end
		return { IsStudio = function() return false end, WaitForChild = function()
			return shared
		end }
	end,
}
shared.WaitForChild = function(_, name)
	return name
end

return { Workspace = workspaceMock, game = game, Vector3 = Vector3, CFrame = CFrame, Random = Random, Enum = Enum, typeof = typeof }
