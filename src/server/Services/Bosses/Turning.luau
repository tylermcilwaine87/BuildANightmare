--!strict
--[[
	Turning: how a boss comes round to face something. Left to the Humanoid (AutoRotate) it whips round a
	corner in 0.4 s at 600 degrees a second, whatever it weighs: no feet can step through that, and tons of iron
	don't do it. Here each has a turning speed (BossDefinitions TurnRate), gathered and let go smoothly, and it
	slows its walk into a tight corner (Pace).

	Only while it hunts: an attack faces its target itself (Context:Face), so BossService lets go first (Hold).
]]

local RunService = game:GetService("RunService")

local Turning = {}
Turning.__index = Turning

local GATHER = 0.22 -- seconds from still to full turning speed
local SLOWEST = 0.35 -- of its walking speed, turned a quarter or more away from where it is going
local OUT_OF_STEP = math.rad(12) -- moved round by something else (put somewhere, thrown): start from there

local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function Turning.new(model: Model, humanoid: Humanoid, root: BasePart, rate: number)
	humanoid.AutoRotate = false
	local attachment = Instance.new("Attachment")
	attachment.Name = "TurningAttachment"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "TurningAlign"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = math.huge
	align.MaxAngularVelocity = math.huge
	align.Responsiveness = 200
	align.Enabled = false
	align.Parent = root
	local self = setmetatable({
		Model = model, Humanoid = humanoid, Root = root, Align = align,
		Rate = math.rad(rate), Boost = 1, -- (Boost: faster in Overdrive)
		Goal = nil :: Vector3?, Yaw = yawOf(root.CFrame), Speed = 0,
	}, Turning)
	local connection = RunService.Heartbeat:Connect(function(dt)
		self:Step(dt)
	end)
	model.Destroying:Connect(function()
		connection:Disconnect()
	end)
	return self
end

-- how far round it still has to come to face the goal (radians, signed)
function Turning:Off(goal: Vector3?): number
	local to = goal or self.Goal
	local d = to and (to - self.Root.Position) * Vector3.new(1, 0, 1)
	if not d or d.Magnitude < 0.5 then
		return 0
	end
	return wrap(math.atan2(-d.X, -d.Z) - yawOf(self.Root.CFrame))
end

-- come round to face `goal`, and keep facing it
function Turning:Toward(goal: Vector3)
	self.Goal = goal
end

-- let go of it at once (an attack turns it itself)
function Turning:Hold()
	self.Goal = nil
	self.Speed = 0
	self.Align.Enabled = false
end

-- how much of its walking speed to use, so it doesn't stride off sideways while it is still turning
function Turning:Pace(): number
	return SLOWEST + (1 - SLOWEST) * math.max(math.cos(self:Off()), 0)
end

function Turning:Step(dt: number)
	local root, align = self.Root, self.Align
	local actual = yawOf(root.CFrame)
	if not self.Goal or root.Anchored or self.Humanoid.Health <= 0 or self.Model:GetAttribute("Ragdolled") then
		align.Enabled = false
		self.Yaw, self.Speed = actual, 0
		return
	end
	if not align.Enabled or math.abs(wrap(actual - self.Yaw)) > OUT_OF_STEP + math.abs(self.Speed) * 0.1 then
		self.Yaw = actual
	end
	local d = (self.Goal - root.Position) * Vector3.new(1, 0, 1)
	local off = d.Magnitude > 0.5 and wrap(math.atan2(-d.X, -d.Z) - self.Yaw) or 0
	-- as fast as it can still stop from in what is left, up to its rate
	local rate = self.Rate * self.Boost
	local gather = rate / GATHER
	local want = math.sign(off) * math.min(rate, math.sqrt(2 * gather * math.abs(off)) * 0.9)
	self.Speed += math.clamp(want - self.Speed, -gather * dt, gather * dt)
	local step = self.Speed * dt
	if math.abs(step) > math.abs(off) and step * off >= 0 then
		step, self.Speed = off, 0
	end
	self.Yaw = wrap(self.Yaw + step)
	align.CFrame = CFrame.Angles(0, self.Yaw, 0)
	align.Enabled = true
end

return Turning
