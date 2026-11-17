--!strict
--!native
-- Client only, used by both places: draws a model of plain parts (blocks, wedges, cylinders, balls) into an RGBA
-- picture, for Thumbnail's pictures (user 2026-11-15: a menu full of live 3D previews lagged on phones). A small
-- rasterizer in Luau: the parts are cut into triangles, projected through the camera, and the nearest one per pixel
-- is kept; then each pixel is lit like a ViewportFrame (ambient plus one directional light), with a pattern drawn
-- for its material (Roblox's own material textures can't be read: wood grain, brushed metal with a shine, stone
-- speckle, fabric weave), see-through parts blended over the rest, and neon unlit with a soft glow around it. The
-- picture is drawn SUPERSAMPLE times bigger and averaged down, for smooth edges. `render` calls `pace` often, so a
-- caller can spread a picture over several frames (Thumbnail yields there).
local Picture = {}

export type Light = { ambient: Color3, color: Color3, direction: Vector3 }

-- Segments around a cylinder, and a ball's rings and segments.
local CYLINDER_SIDES = 20
local BALL_RINGS = 10
local BALL_SIDES = 16
-- A ViewportFrame's light reaches about this share of a plain Lambert light (measured against one, 2026-11-15).
local DIFFUSE = 0.77
-- How much brighter than its colour neon draws, the glow's reach (output pixels), and its strength.
local NEON = 1.15
local GLOW_RADIUS = 3
local GLOW = 0.9
-- A material's look: its pattern, its shine (strength, tightness), how strong the pattern is, and how Roblox's own
-- texture tints the colour on average (measured: grey cubes in a ViewportFrame against pictures, 2026-11-15).
type Look = { pattern: string, shine: number, tight: number, depth: number, tint: Vector3 }
local function lookOf(
	pattern: string,
	shine: number,
	tight: number,
	depth: number,
	r: number,
	g: number?,
	b: number?
): Look
	return { pattern = pattern, shine = shine, tight = tight, depth = depth, tint = Vector3.new(r, g or r, b or r) }
end
local LOOKS: { [Enum.Material]: Look } = {
	[Enum.Material.Wood] = lookOf("Grain", 0.04, 8, 0.12, 0.89),
	[Enum.Material.WoodPlanks] = lookOf("Planks", 0.04, 8, 0.12, 0.82, 0.8, 0.78),
	[Enum.Material.Metal] = lookOf("Brushed", 0.25, 24, 0.05, 0.75),
	[Enum.Material.DiamondPlate] = lookOf("Brushed", 0.25, 24, 0.06, 0.98),
	[Enum.Material.CorrodedMetal] = lookOf("Rust", 0.2, 12, 0.18, 0.9, 0.74, 0.64),
	[Enum.Material.Slate] = lookOf("Speckle", 0.05, 8, 0.1, 0.78),
	[Enum.Material.Cobblestone] = lookOf("Speckle", 0.05, 8, 0.14, 0.82, 0.77, 0.72),
	[Enum.Material.Ground] = lookOf("Speckle", 0, 8, 0.12, 0.47),
	[Enum.Material.Rock] = lookOf("Speckle", 0.04, 8, 0.12, 0.9),
	[Enum.Material.Concrete] = lookOf("Speckle", 0.03, 8, 0.06, 1),
	[Enum.Material.Brick] = lookOf("Speckle", 0.03, 8, 0.1, 1),
	[Enum.Material.Grass] = lookOf("Speckle", 0, 8, 0.16, 0.61),
	[Enum.Material.Sand] = lookOf("Speckle", 0, 8, 0.08, 0.9),
	[Enum.Material.Fabric] = lookOf("Weave", 0, 8, 0.07, 0.42),
	[Enum.Material.Glass] = lookOf("None", 0.6, 40, 0, 1),
	[Enum.Material.Ice] = lookOf("Speckle", 0.5, 30, 0.04, 1),
	[Enum.Material.Marble] = lookOf("Speckle", 0.3, 20, 0.05, 1),
	[Enum.Material.Granite] = lookOf("Speckle", 0.1, 12, 0.1, 0.9),
}
local PLAIN: Look = lookOf("None", 0, 12, 0, 1)

-- A cheap repeatable noise in [0, 1) over a 2D lattice, smoothed between lattice points.
local function hash(x: number, y: number): number
	local h = math.sin(x * 127.1 + y * 311.7) * 43758.5453
	return h - math.floor(h)
end
local function noise(x: number, y: number): number
	local ix, iy = math.floor(x), math.floor(y)
	local fx, fy = x - ix, y - iy
	fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
	local a, b = hash(ix, iy), hash(ix + 1, iy)
	local c, d = hash(ix, iy + 1), hash(ix + 1, iy + 1)
	return (a + (b - a) * fx) + ((c + (d - c) * fx) - (a + (b - a) * fx)) * fy
end

-- The pattern's brightness at local point (x, y, z) of a part `size` big, on the face whose local normal is (nx, ny,
-- nz): around 1, darker or lighter by up to the look's depth.
local function patternAt(
	look: Look,
	size: Vector3,
	x: number,
	y: number,
	z: number,
	nx: number,
	ny: number,
	nz: number
): number
	if look.depth == 0 then
		return 1
	end
	-- The two local axes across the face (the ones the normal points along least).
	local ax, ay, az = math.abs(nx), math.abs(ny), math.abs(nz)
	local u: number, v: number, alongU: boolean
	if ax >= ay and ax >= az then
		u, v = y, z
		alongU = size.Y >= size.Z
	elseif ay >= az then
		u, v = x, z
		alongU = size.X >= size.Z
	else
		u, v = x, y
		alongU = size.X >= size.Y
	end
	-- `along` runs down the part's longer side on this face (grain, brushing), `across` the other way.
	local along, across = if alongU then u else v, if alongU then v else u
	local pattern = look.pattern
	local value: number
	if pattern == "Grain" or pattern == "Planks" then
		local wobble = noise(along * 0.8, across * 3) * 2.5
		value = math.sin((across * 9 + wobble) * 2) * 0.5 + (noise(along * 2, across * 12) - 0.5) * 0.8
		if pattern == "Planks" and (across * 1.25) % 1 < 0.06 then
			value = -1.6
		end
	elseif pattern == "Brushed" then
		value = (noise(along * 1.5, across * 40) - 0.5) * 2
	elseif pattern == "Rust" then
		value = (noise(u * 2.2, v * 2.2) - 0.5) * 2 + (noise(u * 9, v * 9) - 0.5)
	elseif pattern == "Weave" then
		value = math.sin(u * 28) * math.sin(v * 28)
	else
		value = (noise(u * 6, v * 6) - 0.5) * 1.4 + (noise(u * 18, v * 18) - 0.5) * 0.8
	end
	return 1 + value * look.depth
end

-- The triangles: each TRI numbers in `tris` from its index: the part, then per corner its screen x, y, 1/depth,
-- local position (3) and local normal (3).
local TRI = 1 + 3 * 9

-- Draws `model` seen from camera `camera` (FieldOfView `fov` degrees, vertical) into a `size` x `size` RGBA8 buffer,
-- lit by `light`; calls `pace()` every so often (it may yield).
function Picture.render(
	model: Model,
	camera: CFrame,
	fov: number,
	size: number,
	supersample: number,
	light: Light,
	pace: () -> ()
): buffer
	local w = size * supersample
	local scale = (w / 2) / math.tan(math.rad(fov / 2))
	local half = w / 2
	local camPos = camera.Position
	local toLight = -light.direction.Unit

	-- The parts.
	type Part = {
		cframe: CFrame,
		size: Vector3,
		color: Color3,
		look: Look,
		neon: boolean,
		alpha: number,
		depth: number,
		shape: string,
		-- What's left after reflecting a ViewportFrame's empty, dark surroundings.
		kept: number,
	}
	local parts: { Part } = {}
	for _, object in model:GetDescendants() do
		if object:IsA("BasePart") and object.Transparency < 0.98 then
			local material = object.Material
			table.insert(parts, {
				cframe = object.CFrame,
				size = object.Size,
				color = object.Color,
				look = LOOKS[material] or PLAIN,
				neon = material == Enum.Material.Neon,
				alpha = 1 - object.Transparency,
				depth = (object.Position - camPos).Magnitude,
				kept = 1 - object.Reflectance,
				shape = if object:IsA("WedgePart")
					then "Wedge"
					elseif object:IsA("Part") then object.Shape.Name
					else "Block",
			})
		end
	end

	-- Triangles of see-through parts are drawn after the solid ones, farthest part first.
	local solid: { number } = {}
	local clear: { { number } } = {}
	local clearOrder: { number } = {}

	-- Adds a triangle of part `index` (local corners a, b, c with local normals na, nb, nc), facing out along `out`
	-- (a local direction), to `list`; skips one facing away from the camera.
	local function triangle(
		list: { number },
		index: number,
		part: Part,
		a: Vector3,
		b: Vector3,
		c: Vector3,
		na: Vector3,
		nb: Vector3,
		nc: Vector3
	)
		local cf = part.cframe
		local wa, wb, wc = cf * a, cf * b, cf * c
		local face = (wb - wa):Cross(wc - wa)
		if face:Dot(cf:VectorToWorldSpace(na + nb + nc)) < 0 then
			b, c, nb, nc = c, b, nc, nb
			wb, wc = wc, wb
			face = -face
		end
		if face:Dot(wa - camPos) >= 0 then
			return
		end
		local at = #list
		list[at + 1] = index
		local corners = { wa, wb, wc }
		local locals = { a, b, c }
		local normals = { na, nb, nc }
		for k = 1, 3 do
			local p = camera:PointToObjectSpace(corners[k])
			local depth = math.max(-p.Z, 0.01)
			local o = at + 1 + (k - 1) * 9
			list[o + 1] = half + p.X / depth * scale
			list[o + 2] = half - p.Y / depth * scale
			list[o + 3] = 1 / depth
			local l, n = locals[k], normals[k]
			list[o + 4], list[o + 5], list[o + 6] = l.X, l.Y, l.Z
			list[o + 7], list[o + 8], list[o + 9] = n.X, n.Y, n.Z
		end
	end
	local function quad(
		list: { number },
		index: number,
		part: Part,
		a: Vector3,
		b: Vector3,
		c: Vector3,
		d: Vector3,
		n: Vector3
	)
		triangle(list, index, part, a, b, c, n, n, n)
		triangle(list, index, part, a, c, d, n, n, n)
	end

	for index, part in parts do
		local list = solid
		if part.alpha < 1 then
			list = {}
			clear[index] = list
			table.insert(clearOrder, index)
		end
		local s = part.size / 2
		local shape = part.shape
		if shape == "Ball" then
			local r = math.min(s.X, s.Y, s.Z)
			local function at(ring: number, side: number): Vector3
				local theta = math.pi * ring / BALL_RINGS
				local phi = 2 * math.pi * side / BALL_SIDES
				return Vector3.new(math.sin(theta) * math.cos(phi), math.cos(theta), math.sin(theta) * math.sin(phi))
			end
			for ring = 0, BALL_RINGS - 1 do
				for side = 0, BALL_SIDES - 1 do
					local a, b = at(ring, side), at(ring + 1, side)
					local c, d = at(ring + 1, side + 1), at(ring, side + 1)
					if ring > 0 then
						triangle(list, index, part, a * r, b * r, d * r, a, b, d)
					end
					if ring < BALL_RINGS - 1 then
						triangle(list, index, part, b * r, c * r, d * r, b, c, d)
					end
				end
			end
		elseif shape == "Cylinder" then
			local r, h = math.min(s.Y, s.Z), s.X
			local left, right = Vector3.new(-h, 0, 0), Vector3.new(h, 0, 0)
			for side = 0, CYLINDER_SIDES - 1 do
				local a1 = 2 * math.pi * side / CYLINDER_SIDES
				local a2 = 2 * math.pi * (side + 1) / CYLINDER_SIDES
				local n1 = Vector3.new(0, math.cos(a1), math.sin(a1))
				local n2 = Vector3.new(0, math.cos(a2), math.sin(a2))
				local p1, p2 = n1 * r, n2 * r
				triangle(list, index, part, left + p1, right + p1, right + p2, n1, n1, n2)
				triangle(list, index, part, left + p1, right + p2, left + p2, n1, n2, n2)
				triangle(list, index, part, right, right + p1, right + p2, Vector3.xAxis, Vector3.xAxis, Vector3.xAxis)
				triangle(list, index, part, left, left + p2, left + p1, -Vector3.xAxis, -Vector3.xAxis, -Vector3.xAxis)
			end
		elseif shape == "Wedge" then
			local x, y, z = s.X, s.Y, s.Z
			local slope = Vector3.new(0, z, -y).Unit
			quad(
				list,
				index,
				part,
				Vector3.new(-x, -y, -z),
				Vector3.new(x, -y, -z),
				Vector3.new(x, -y, z),
				Vector3.new(-x, -y, z),
				-Vector3.yAxis
			)
			quad(
				list,
				index,
				part,
				Vector3.new(-x, -y, z),
				Vector3.new(x, -y, z),
				Vector3.new(x, y, z),
				Vector3.new(-x, y, z),
				Vector3.zAxis
			)
			quad(
				list,
				index,
				part,
				Vector3.new(-x, y, z),
				Vector3.new(x, y, z),
				Vector3.new(x, -y, -z),
				Vector3.new(-x, -y, -z),
				slope
			)
			for _, sx in { -x, x } do
				local n = Vector3.new(math.sign(sx), 0, 0)
				triangle(
					list,
					index,
					part,
					Vector3.new(sx, -y, -z),
					Vector3.new(sx, -y, z),
					Vector3.new(sx, y, z),
					n,
					n,
					n
				)
			end
		else
			local x, y, z = s.X, s.Y, s.Z
			for axis = 1, 3 do
				for _, sign in { -1, 1 } do
					local n = if axis == 1
						then Vector3.new(sign, 0, 0)
						elseif axis == 2 then Vector3.new(0, sign, 0)
						else Vector3.new(0, 0, sign)
					local corners = {}
					for _, pair in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
						local p, q = pair[1], pair[2]
						table.insert(
							corners,
							if axis == 1
								then Vector3.new(sign * x, p * y, q * z)
								elseif axis == 2 then Vector3.new(p * x, sign * y, q * z)
								else Vector3.new(p * x, q * y, sign * z)
						)
					end
					quad(list, index, part, corners[1], corners[2], corners[3], corners[4], n)
				end
			end
		end
		pace()
	end

	-- The nearest solid triangle per pixel: its offset in `solid` and two of its screen weights.
	local count = w * w
	local nearest = table.create(count, 0)
	local hit = table.create(count, 0)
	local weight0 = table.create(count, 0)
	local weight1 = table.create(count, 0)

	-- Calls `each(pixel, w0, w1, w2, 1/depth)` for every pixel centre inside the triangle starting at `o` in `list`.
	local function raster(
		list: { number },
		o: number,
		each: (i: number, w0: number, w1: number, w2: number, iz: number) -> ()
	)
		local x0, y0, z0 = list[o + 1], list[o + 2], list[o + 3]
		local x1, y1, z1 = list[o + 10], list[o + 11], list[o + 12]
		local x2, y2, z2 = list[o + 19], list[o + 20], list[o + 21]
		local area = (x2 - x1) * (y0 - y1) - (y2 - y1) * (x0 - x1)
		if math.abs(area) < 1e-9 then
			return
		end
		local inverse = 1 / area
		local minX = math.max(0, math.floor(math.min(x0, x1, x2)))
		local maxX = math.min(w - 1, math.ceil(math.max(x0, x1, x2)))
		local minY = math.max(0, math.floor(math.min(y0, y1, y2)))
		local maxY = math.min(w - 1, math.ceil(math.max(y0, y1, y2)))
		for py = minY, maxY do
			-- A big face covers tens of thousands of samples: pace by the row, not only by the triangle.
			pace()
			local cy = py + 0.5
			for px = minX, maxX do
				local cx = px + 0.5
				local w0 = ((x2 - x1) * (cy - y1) - (y2 - y1) * (cx - x1)) * inverse
				if w0 >= -1e-7 then
					local w1 = ((x0 - x2) * (cy - y2) - (y0 - y2) * (cx - x2)) * inverse
					local w2 = 1 - w0 - w1
					if w1 >= -1e-7 and w2 >= -1e-7 then
						each(py * w + px + 1, w0, w1, w2, w0 * z0 + w1 * z1 + w2 * z2)
					end
				end
			end
		end
	end

	local drawn = 0
	for o = 1, #solid, TRI do
		raster(solid, o, function(i, w0, w1, _w2, iz)
			if iz > nearest[i] then
				nearest[i], hit[i], weight0[i], weight1[i] = iz, o, w0, w1
			end
		end)
		drawn += 1
		if drawn % 8 == 0 then
			pace()
		end
	end

	-- Premultiplied colour and coverage, and the neon light for the glow.
	local red, green, blue = table.create(count, 0), table.create(count, 0), table.create(count, 0)
	local alpha = table.create(count, 0)
	local glowR, glowG, glowB = table.create(count, 0), table.create(count, 0), table.create(count, 0)
	local glows = false
	local ambient, lightColor = light.ambient, light.color

	-- The colour of the triangle starting at `o` in `list` at screen weights (w0, w1, w2), and whether it's neon.
	local function shade(
		list: { number },
		o: number,
		w0: number,
		w1: number,
		w2: number
	): (number, number, number, boolean)
		local part = parts[list[o]]
		-- Perspective-correct weights.
		local z0, z1, z2 = list[o + 3], list[o + 12], list[o + 21]
		local iz = w0 * z0 + w1 * z1 + w2 * z2
		local p0, p1 = w0 * z0 / iz, w1 * z1 / iz
		local p2 = 1 - p0 - p1
		local lx = p0 * list[o + 4] + p1 * list[o + 13] + p2 * list[o + 22]
		local ly = p0 * list[o + 5] + p1 * list[o + 14] + p2 * list[o + 23]
		local lz = p0 * list[o + 6] + p1 * list[o + 15] + p2 * list[o + 24]
		local nx = p0 * list[o + 7] + p1 * list[o + 16] + p2 * list[o + 25]
		local ny = p0 * list[o + 8] + p1 * list[o + 17] + p2 * list[o + 26]
		local nz = p0 * list[o + 9] + p1 * list[o + 18] + p2 * list[o + 27]
		local color = part.color
		if part.neon then
			return color.R * NEON, color.G * NEON, color.B * NEON, true
		end
		local cf = part.cframe
		local normal = cf:VectorToWorldSpace(Vector3.new(nx, ny, nz)).Unit
		local diffuse = math.max(0, normal:Dot(toLight)) * DIFFUSE
		local look = part.look
		local m = patternAt(look, part.size, lx, ly, lz, nx, ny, nz)
		local tint = look.tint * part.kept
		local r = color.R * tint.X * (ambient.R + lightColor.R * diffuse) * m
		local g = color.G * tint.Y * (ambient.G + lightColor.G * diffuse) * m
		local b = color.B * tint.Z * (ambient.B + lightColor.B * diffuse) * m
		if look.shine > 0 and diffuse > 0 then
			local toEye = (camPos - cf * Vector3.new(lx, ly, lz)).Unit
			local halfway = (toEye + toLight).Unit
			local spec = look.shine * math.max(0, normal:Dot(halfway)) ^ look.tight
			r += lightColor.R * spec
			g += lightColor.G * spec
			b += lightColor.B * spec
		end
		return r, g, b, false
	end

	for i = 1, count do
		local o = hit[i]
		if o > 0 then
			local w0, w1 = weight0[i], weight1[i]
			local r, g, b, neon = shade(solid, o, w0, w1, 1 - w0 - w1)
			red[i], green[i], blue[i], alpha[i] = r, g, b, 1
			if neon then
				glowR[i], glowG[i], glowB[i] = r, g, b
				glows = true
			end
		end
		if i % w == 0 then
			pace()
		end
	end

	-- See-through parts, farthest first, over what's in front of them.
	table.sort(clearOrder, function(a, b)
		return parts[a].depth > parts[b].depth
	end)
	for _, index in clearOrder do
		local list = clear[index]
		local a = parts[index].alpha
		for o = 1, #list, TRI do
			raster(list, o, function(i, w0, w1, w2, iz)
				if iz > nearest[i] then
					local r, g, b = shade(list, o, w0, w1, w2)
					local keep = 1 - a
					red[i] = red[i] * keep + r * a
					green[i] = green[i] * keep + g * a
					blue[i] = blue[i] * keep + b * a
					alpha[i] = alpha[i] * keep + a
				end
			end)
		end
		pace()
	end

	-- Averaged down to `size` (premultiplied), the neon light with it.
	local n = size * size
	local cells = supersample * supersample
	local outR, outG, outB, outA = table.create(n, 0), table.create(n, 0), table.create(n, 0), table.create(n, 0)
	local lightR, lightG, lightB = table.create(n, 0), table.create(n, 0), table.create(n, 0)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local r, g, b, a = 0, 0, 0, 0
			local gr, gg, gb = 0, 0, 0
			for sy = 0, supersample - 1 do
				local row = (y * supersample + sy) * w + x * supersample + 1
				for sx = 0, supersample - 1 do
					local i = row + sx
					r += red[i]
					g += green[i]
					b += blue[i]
					a += alpha[i]
					if glows then
						gr += glowR[i]
						gg += glowG[i]
						gb += glowB[i]
					end
				end
			end
			local j = y * size + x + 1
			outR[j], outG[j], outB[j], outA[j] = r / cells, g / cells, b / cells, a / cells
			lightR[j], lightG[j], lightB[j] = gr / cells, gg / cells, gb / cells
		end
		pace()
	end

	-- The glow: the neon light spread by two box blurs each way (at the picture's size), added over it.
	if glows then
		local reach = GLOW_RADIUS
		local spare = table.create(n, 0)
		local function blur(source: { number }, target: { number }, across: boolean)
			local step = if across then 1 else size
			for line = 0, size - 1 do
				local base = if across then line * size + 1 else line + 1
				local sum = 0
				for k = 0, math.min(reach, size - 1) do
					sum += source[base + k * step]
				end
				for k = 0, size - 1 do
					target[base + k * step] = sum / (2 * reach + 1)
					local leaving, entering = k - reach, k + reach + 1
					if leaving >= 0 then
						sum -= source[base + leaving * step]
					end
					if entering < size then
						sum += source[base + entering * step]
					end
				end
			end
		end
		for _, channel in { lightR, lightG, lightB } do
			for _ = 1, 2 do
				blur(channel, spare, true)
				blur(spare, channel, false)
			end
			pace()
		end
		for j = 1, n do
			local gr, gg, gb = lightR[j] * GLOW, lightG[j] * GLOW, lightB[j] * GLOW
			if gr + gg + gb > 0 then
				outR[j] += gr
				outG[j] += gg
				outB[j] += gb
				outA[j] = math.min(1, outA[j] + math.max(gr, gg, gb))
			end
		end
	end

	-- Unpremultiplied into bytes.
	local out = buffer.create(n * 4)
	for j = 1, n do
		local a = outA[j]
		if a > 0 then
			local o = (j - 1) * 4
			buffer.writeu8(out, o, math.clamp(math.floor(outR[j] / a * 255 + 0.5), 0, 255))
			buffer.writeu8(out, o + 1, math.clamp(math.floor(outG[j] / a * 255 + 0.5), 0, 255))
			buffer.writeu8(out, o + 2, math.clamp(math.floor(outB[j] / a * 255 + 0.5), 0, 255))
			buffer.writeu8(out, o + 3, math.clamp(math.floor(a * 255 + 0.5), 0, 255))
		end
	end
	return out
end

return Picture
