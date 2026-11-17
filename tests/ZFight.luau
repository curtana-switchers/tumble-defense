--!nocheck
-- Z-fight check (paste into MCP execute_luau, Client, during a playtest): finds faces of visible Block and Cylinder
-- parts under ROOTS that share a plane and overlap, facing the same way (or either side of a see-through part), and
-- reports those a viewer could see: some sample of the overlap, 0.05 off the face, is outside every opaque part,
-- above the grass and outside OCCLUDERS (carved unions it can't test). Should print "0 visible". Visible parts with
-- a side under 0.01 studs count too ("THIN"): a size worked out backwards ends up 0 wide, and its two faces flicker
-- (0.6.28.1, the Practice Yard stairwell's left wall and rail).
local ROOTS = {
	workspace:FindFirstChild("Lobby"),
	workspace:FindFirstChild("Arenas"),
	workspace:FindFirstChild("EnemyVisuals"),
	workspace:FindFirstChild("Scenery"),
	workspace:FindFirstChild("Defenses"), -- placed defenses (place every form to check its model)
	workspace:FindFirstChild("EnemyPortals"), -- enemy portals (a phase where they show)
}
local GROUND = -0.6
-- Pairs checked by the user and allowed (part names, sorted): the Clerk's stamp mark on his sheet (2026-11-06).
local ALLOWED = { ["Sheet|StampMark"] = true }
-- Unions as simple shapes: the lobby's ceiling ring (y 24-25, radius 35.4-69).
local function occluded(pt: Vector3): boolean
	local radial = Vector2.new(pt.X, pt.Z).Magnitude
	return pt.Y > 24 and pt.Y < 25 and radial > 35.4 and radial < 69
end

local faces, solids = {}, {}
local function addFace(p, n, center, corners)
	local d = n:Dot(center)
	local sign = 1
	if n.X < -1e-4 or (math.abs(n.X) < 1e-4 and (n.Y < -1e-4 or (math.abs(n.Y) < 1e-4 and n.Z < 0))) then
		sign = -1
	end
	local cn = n * sign
	-- Rounded, and -0 turned to 0: a zero that comes out as -0 or -1e-17 prints as "-0.000" and would put the
	-- face in a group of its own, never compared.
	local function r(x: number): number
		return math.round(x * 1000) / 1000 + 0
	end
	table.insert(faces, {
		part = p,
		key = string.format("%.3f,%.3f,%.3f", r(cn.X), r(cn.Y), r(cn.Z)),
		d = d * sign,
		sign = sign,
		n = cn,
		corners = corners,
	})
end
for _, root in ROOTS do
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency == 0 then
			table.insert(solids, p)
		end
		if p:IsA("Part") and p.Transparency < 1 then
			local cf, s = p.CFrame, p.Size / 2
			if p.Shape == Enum.PartType.Block then
				for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
					for _, sg in { -1, 1 } do
						local ln = axis * sg
						local a1 = if axis == Vector3.xAxis then Vector3.yAxis else Vector3.xAxis
						local a2 = ln:Cross(a1).Unit
						local c = ln * (s * axis).Magnitude
						local e1, e2 = a1 * math.abs(a1:Dot(s)), a2 * math.abs(a2:Dot(s))
						local corners = {}
						for _, k in { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } } do
							table.insert(corners, cf:PointToWorldSpace(c + e1 * k[1] + e2 * k[2]))
						end
						addFace(p, cf:VectorToWorldSpace(ln), cf:PointToWorldSpace(c), corners)
					end
				end
			elseif p.Shape == Enum.PartType.Cylinder then
				local r = math.min(s.Y, s.Z)
				for _, sg in { -1, 1 } do
					local c = Vector3.xAxis * s.X * sg
					local corners = {}
					for i = 0, 15 do
						local a = i / 16 * 2 * math.pi
						table.insert(
							corners,
							cf:PointToWorldSpace(c + Vector3.new(0, math.cos(a) * r, math.sin(a) * r))
						)
					end
					addFace(p, cf:VectorToWorldSpace(Vector3.xAxis * sg), cf:PointToWorldSpace(c), corners)
				end
			end
		end
	end
end
local function inside(pt)
	if pt.Y < GROUND or occluded(pt) then
		return true
	end
	for _, q in solids do
		local l = q.CFrame:PointToObjectSpace(pt)
		local h = q.Size / 2
		if q:IsA("Part") and q.Shape == Enum.PartType.Ball then
			if l.Magnitude < h.X then
				return true
			end
		elseif q:IsA("Part") and q.Shape == Enum.PartType.Cylinder then
			if math.abs(l.X) < h.X and Vector2.new(l.Y, l.Z).Magnitude < math.min(h.Y, h.Z) then
				return true
			end
		elseif q:IsA("Part") and q.Shape == Enum.PartType.Block then
			if math.abs(l.X) < h.X and math.abs(l.Y) < h.Y and math.abs(l.Z) < h.Z then
				return true
			end
		end
	end
	return false
end
local function project(f, u, v)
	local pts = {}
	for _, c in f.corners do
		table.insert(pts, Vector2.new(c:Dot(u), c:Dot(v)))
	end
	return pts
end
local function inPoly(poly, q)
	local s0
	for i = 1, #poly do
		local a, b = poly[i], poly[i % #poly + 1]
		local cr = (b - a).X * (q - a).Y - (b - a).Y * (q - a).X
		if math.abs(cr) > 1e-6 then
			local s = cr > 0
			if s0 == nil then
				s0 = s
			elseif s ~= s0 then
				return false
			end
		end
	end
	return true
end
-- Separating axes: overlapping by more than 0.02 on every edge normal of both polygons.
local function overlap(a, b)
	for _, poly in { a, b } do
		for i = 1, #poly do
			local e = poly[i % #poly + 1] - poly[i]
			local ax = Vector2.new(-e.Y, e.X)
			if ax.Magnitude > 1e-6 then
				ax = ax.Unit
				local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
				for _, q in a do
					local t = q:Dot(ax)
					amin, amax = math.min(amin, t), math.max(amax, t)
				end
				for _, q in b do
					local t = q:Dot(ax)
					bmin, bmax = math.min(bmin, t), math.max(bmax, t)
				end
				if math.min(amax, bmax) - math.max(amin, bmin) < 0.02 then
					return false
				end
			end
		end
	end
	return true
end

local groups = {}
for _, f in faces do
	groups[f.key] = groups[f.key] or {}
	table.insert(groups[f.key], f)
end
local found, coplanar = {}, 0
for _, list in groups do
	table.sort(list, function(x, y)
		return x.d < y.d
	end)
	local n = list[1].n
	local u = (if math.abs(n.Y) < 0.9 then n:Cross(Vector3.yAxis) else n:Cross(Vector3.xAxis)).Unit
	local v = n:Cross(u).Unit
	for i = 1, #list do
		local a = list[i]
		for j = i + 1, #list do
			local b = list[j]
			if b.d - a.d > 0.005 then
				break
			end
			local same = a.sign == b.sign
			local glassy = a.part.Transparency > 0 or b.part.Transparency > 0
			local pa, pb = project(a, u, v), project(b, u, v)
			if a.part ~= b.part and (same or glassy) and overlap(pa, pb) then
				coplanar += 1
				-- Samples over both faces' boxes: over one only, a thin face on a big one (a gate's foot on a floor)
				-- falls between the big one's samples (0.10.3.1: the VIP gate).
				local where
				for _, poly in { pa, pb } do
					local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
					for _, q in poly do
						lo, hi = lo:Min(q), hi:Max(q)
					end
					for gx = 0, 8 do
						for gy = 0, 8 do
							local q = lo + (hi - lo) * Vector2.new((gx + 0.5) / 9, (gy + 0.5) / 9)
							if inPoly(pa, q) and inPoly(pb, q) then
								local w = u * q.X + v * q.Y + n * a.d
								for _, o in (if same then { n * a.sign } else { n, -n }) do
									if not inside(w + o * 0.05) then
										where = w + o * 0.05
									end
								end
							end
						end
					end
				end
				local pair = { a.part.Name, b.part.Name }
				table.sort(pair)
				if where and not ALLOWED[`{pair[1]}|{pair[2]}`] then
					local names = { a.part:GetFullName(), b.part:GetFullName() }
					table.sort(names)
					found[`{if same then "SAME" else "GLASS"} {names[1]} | {names[2]}`] =
						string.format("%.1f,%.1f,%.1f", where.X, where.Y, where.Z)
				end
			end
		end
	end
end
for _, root in ROOTS do
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and math.min(p.Size.X, p.Size.Y, p.Size.Z) < 0.01 then
			found[`THIN {p:GetFullName()}`] = string.format("%.1f,%.1f,%.1f", p.Position.X, p.Position.Y, p.Position.Z)
		end
	end
end
local out = {}
for k, at in found do
	table.insert(out, `{k} @ {at}`)
end
table.sort(out)
return `{#faces} faces, {coplanar} coplanar, {#out} visible\n` .. table.concat(out, "\n", 1, math.min(#out, 50))
