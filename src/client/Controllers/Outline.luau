--!strict
--[[
	Outline  (ModuleScript)
	Location: StarterPlayerScripts/Client/Controllers/Outline

	The real shape of a piece of a body, as the few points of it that can touch the floor first. A sculpted part has its own
	(PartOutlines, from the models themselves); a block its corners; a ball or a cylinder points round it. By the box round it
	a claw's slam stopped a quarter of a stud over the floor, and a shin its box said was clear went a third of a stud in.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PartMeshes = require(Shared.PartMeshes)
local PartOutlines = require(Shared.PartOutlines)

local Outline = {}

-- (evenly round a ball)
local ROUND: { Vector3 } = {}
for i = 0, 25 do
	local y = 1 - 2 * (i + 0.5) / 26
	local r, a = math.sqrt(1 - y * y), i * 2.399963
	ROUND[i + 1] = Vector3.new(r * math.cos(a), y, r * math.sin(a))
end

local parsed: { [string]: { Vector3 } } = {}
local function outlineOf(mesh: string): { Vector3 }?
	local text = (PartOutlines :: any)[mesh]
	if not parsed[mesh] and text then
		local list, row = {}, {}
		for n in string.gmatch(text, "%-?%d+") do
			table.insert(row, (tonumber(n) :: number) / 1000)
			if #row == 3 then
				table.insert(list, Vector3.new(row[1], row[2], row[3]))
				row = {}
			end
		end
		parsed[mesh] = list
	end
	return parsed[mesh]
end

-- which mesh a piece is: "RightArm_3" is the third of its part's (NightmareAssembler)
local function meshOf(model: Model, part: BasePart): string?
	local slot, index = part.Name:match("^(%a+)_(%d+)$")
	local id = slot and (model:GetAttribute("BodyParts") or ""):match("%f[%w]" .. slot .. "=(%w+)")
	local entry = id and (PartMeshes :: any)[id] and (PartMeshes :: any)[id][tonumber(index)]
	if not entry then
		return nil
	end
	local mirrored = entry.Mesh .. "_L"
	return slot == "LeftArm" and (PartOutlines :: any)[mirrored] and mirrored or entry.Mesh
end

-- The outermost points of a piece, in its own axes.
function Outline.Of(model: Model, part: BasePart): { Vector3 }
	local size, half = part.Size, part.Size / 2
	local out = {}
	if part:IsA("MeshPart") then
		local mesh = meshOf(model, part)
		local list = mesh and outlineOf(mesh)
		if list then
			for _, p in list do
				table.insert(out, p * size)
			end
			return out
		end
	end
	local shape = part:IsA("Part") and part.Shape or nil
	if shape == Enum.PartType.Ball then
		for _, d in ROUND do
			table.insert(out, d * math.min(half.X, half.Y, half.Z))
		end
	elseif shape == Enum.PartType.Cylinder then -- (along its X)
		local r = math.min(half.Y, half.Z)
		for i = 0, 11 do
			local a = i * math.pi / 6
			table.insert(out, Vector3.new(half.X, r * math.cos(a), r * math.sin(a)))
			table.insert(out, Vector3.new(-half.X, r * math.cos(a), r * math.sin(a)))
		end
	elseif part:IsA("MeshPart") or part:FindFirstChildOfClass("SpecialMesh") then
		-- (a shape not known: half way between the box round it and a rounded one of that size)
		for _, d in ROUND do
			local s = d * half
			local corner = Vector3.new(d.X < 0 and -half.X or half.X, d.Y < 0 and -half.Y or half.Y, d.Z < 0 and -half.Z or half.Z)
			table.insert(out, (corner + half * s / math.max(s.Magnitude, 1e-4)) / 2)
		end
	else
		for i = 0, 7 do
			table.insert(out, Vector3.new(i % 2 == 0 and -half.X or half.X, i % 4 < 2 and -half.Y or half.Y, i < 4 and -half.Z or half.Z))
		end
	end
	return out
end

-- Of many points on one stiff piece, those that can ever be its lowest.
local MOST = 60
function Outline.Prune(points: { Vector3 }): { Vector3 }
	if #points <= MOST then
		return points
	end
	local out, had = {}, {}
	for i = 0, MOST - 1 do
		local y = 1 - 2 * (i + 0.5) / MOST
		local r, a = math.sqrt(1 - y * y), i * 2.399963
		local d, best, at = Vector3.new(r * math.cos(a), y, r * math.sin(a)), -math.huge, 1
		for n, p in points do
			local k = p:Dot(d)
			if k > best then
				best, at = k, n
			end
		end
		if not had[at] then
			had[at] = true
			table.insert(out, points[at])
		end
	end
	return out
end

return Outline
