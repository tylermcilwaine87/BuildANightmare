-- client: through the next _G.LAG_TIMES (16) knockdowns of _G.BODY ("LabBoss"): when the body's middle jumps over 2 studs in
-- a frame, the frames on either side of it: the root, the core joint, and what the model is said to be doing. [LAG]
local m = workspace:FindFirstChild(_G.BODY or "LabBoss", true)
local r, RS = m.PrimaryPart, game:GetService("RunService")
local core = m:FindFirstChild("Joint_Core", true)
local part = core.Part1
local function v(p) return string.format("(%.1f %.1f %.1f)", p.X, p.Y, p.Z) end
local function deg(c) local x, y, z = c:ToEulerAnglesXYZ() return string.format("(%.0f %.0f %.0f)", math.deg(x), math.deg(y), math.deg(z)) end
task.spawn(function() for i = 1, _G.LAG_TIMES or 16 do
	repeat RS.RenderStepped:Wait() until m:GetAttribute("Ragdolled")
	repeat RS.RenderStepped:Wait() until not m:GetAttribute("Ragdolled")
	local t0, rows, bad, last = os.clock(), {}, nil, part.Position
	-- (and in the middle of a frame, before the animator has had its say: old places coming in, that nobody sees)
	local mid, midLast, midAt = 0, part.Position, 0
	local con = RS.RenderStepped:Connect(function() local d = (part.Position - midLast).Magnitude midLast = part.Position if d > mid then mid, midAt = d, os.clock() - t0 end end)
	while os.clock() - t0 < 1.2 do
		RS.PreAnimation:Wait() -- (just after the frame is drawn: what was really on the screen)
		local d = (part.Position - last).Magnitude
		last = part.Position
		table.insert(rows, string.format("%.3f core at %s moved %.1f | root %s %s | joint %s %s on %s | want %s", os.clock() - t0, v(part.Position), d, v(r.Position), deg(r.CFrame), v(core.Transform.Position), deg(core.Transform), tostring(core.Enabled), v((r.CFrame * core.C0 * core.Transform * core.C1:Inverse()).Position)))
		if d > 2 and not bad then bad = #rows end
	end
	con:Disconnect()
	print("[LAG]", m:GetAttribute("GetUpFrom"), bad and "JUMP" or "fine", string.format("(mid-frame %.1f at %.2f)", mid, midAt))
	if bad then for k = math.max(1, bad - 3), math.min(#rows, bad + 4) do print("[LAG]  ", rows[k]) end end
end print("[LAG] done") end)
