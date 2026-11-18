--!strict
-- Draws one enemy and moves it every frame from its motion attributes (EnemyRules.ATTR), tumbling while knocked.
-- It flashes white when hurt (with a damage number colored by HitElement, a burst and the hitting weapon's own
-- sound, HitWeapon, else EnemyHit) and jolts back along the blow; a crit adds a ring and a sting. It lunges forward when it
-- attacks, bursts into flying parts at 0 HP (EnemyLook.pop) and poofs when it goes another way (a pit or the
-- Core). Its statuses tint it, change its material, give off particles and show as icons above it (Icons, a stack
-- count in the corner; Marked too); combos pop their name, Juggles their count and a kill with a Combo
-- Multiplier a huge "Combo xN" with a gold burst (MatchHud echoes it under the score). The local player's quick
-- kills shout a multi-kill (MultiKill); an elite's defeat rings gold and chimes, a boss's sends a shockwave and shakes
-- the camera.
-- The model comes from EnemyLook and EnemyAnimator poses it (walk, hit recoil, attack swings, status poses).
-- Armored enemies wear their pieces (ArmorLook); damage to armor flashes and clanks, and a piece that breaks or
-- is knocked off flies away as local debris, as do the ones left when it pops.
-- Enchanted enemies show their aura (AuraLook: particles, glow and a ground ring as far as it reaches) and its
-- name after an Aura icon first among the labels; while Hushed the aura's look switches off and its name fades.
-- Elites are built from their Elite stats (bigger) and wear a crown with a gold glow (EliteLook), raised onto a
-- helmet until it breaks, and a tag with the Elite icon and its trait's name leads the others; the trait's motes
-- thicken while it is active, Enrage and Vampiric heals pop, healing puffs in the trait's color. A Splitter's
-- copies are built smaller (EnemyRules.split) with a silver crown and a "Split" label. Bosses are built from
-- their size's stats (BossRules.stats; a Mini looks younger), lead the labels with their name after a Boss icon,
-- show their attacks (BossLook) and go out with a huge "<name> defeated!" ("Dismounted!" when a next phase comes).
-- Attributes are mirrored into a table on change rather than read every frame, and the labels are only rebuilt
-- when their text changes. Enemies off-screen aren't posed, and further ones are posed less often
-- (Config.ENEMY_NEAR_ANIM_DISTANCE, ENEMY_FAR_ANIM_DISTANCE; closer in low detail, Detail).
-- Its HP shows in a bar while the pointer is on it (EnemyHover).
-- It enters with a hop out of the portal, a glide or a pop (EnemyEntrance), unless far from the camera.
-- The visual is local to this client; the server only has the tagged Folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArmorLook = require(script.Parent.Parent.ArmorLook)
local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local AuraLook = require(script.Parent.Parent.AuraLook)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local BlockedCells = require(script.Parent.Parent.BlockedCells)
local BossLook = require(script.Parent.Parent.BossLook)
local BossRules = require(ReplicatedStorage.Shared.BossRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local Icons = require(ReplicatedStorage.Shared.Icons)
local EnemyArrows = require(script.Parent.Parent.EnemyArrows)
local EnemyHover = require(script.Parent.Parent.EnemyHover)
local EnemyAnimator = require(script.Parent.Parent.EnemyAnimator)
local EnemyEntrance = require(script.Parent.Parent.EnemyEntrance)
local EliteLook = require(script.Parent.Parent.EliteLook)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local EnemyPops = require(script.Parent.Parent.EnemyPops)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local MatchHud = require(script.Parent.Parent.Controllers.MatchHud)
local MultiKill = require(script.Parent.Parent.MultiKill)
local Skins = require(ReplicatedStorage.Shared.Skins)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local WeaponSounds = require(ReplicatedStorage.Shared.WeaponSounds)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR
-- Higher turns faster toward the direction of travel.
local TURN_RATE = 10
local HURT_TIME = 0.15
local LUNGE_TIME = 0.25
-- A hit jolts the body back along the blow: out and back over JOLT_TIME seconds, JOLT_REACH of its size at most
-- (scaled by the recoil's strength).
local JOLT_TIME = 0.12
local JOLT_REACH = 0.18
-- A boss's defeat: its shockwave's reach (times its radius) and the camera's shake, kicks in degrees
-- BOSS_SHAKE_GAP seconds apart.
local BOSS_WAVE = 5
local BOSS_SHAKE = { 3, 2, 1.2, 0.6 }
local BOSS_SHAKE_GAP = 0.06
-- Lunge distance, as a share of the body size.
local LUNGE_REACH = 0.4
-- Hits of at least this much damage get a big number.
local BIG_HIT = 30
-- Hit recoil strength per share of max HP lost, and its floor.
local RECOIL_PER_HP = 4
local RECOIL_MIN = 0.3
-- How far the body color leans toward its strongest status's color.
local STATUS_TINT = 0.6
local STATUS_PARTICLES = 8 -- per second
-- How faded a Hushed enemy's aura name is.
local HUSHED_FADE = 0.6
local JUGGLE_COLOR = Color3.fromRGB(255, 120, 220)
-- Spellbreaker's "Interrupted!" pop.
local INTERRUPT_COLOR = Color3.fromRGB(150, 210, 255)
local CRIT_COLOR = Color3.fromRGB(255, 214, 60)
-- Name tags and icon chips over its head are this tall.
local TAG_HEIGHT = 22
local BOSS_COLOR = Color3.fromRGB(255, 120, 60)
local MULTIPLIER_COLOR = Color3.fromRGB(255, 214, 80)
local ARMOR_COLOR = Color3.fromRGB(200, 205, 215)
-- A status's sound plays at most this often across all enemies, so a splash doesn't stack a dozen.
local STATUS_SOUND_GAP = 0.2
-- A wall bounce (EnemyRules.bounces) thuds and puffs dust, unless this client saw it this many seconds late.
local BOUNCE_LATE = 0.3
local BOUNCE_SOUND_GAP = 0.06
local DUST_COLOR = Color3.fromRGB(225, 218, 200)
-- Ranged (EnemyBow): it faces its aim while drawing and this long after the shot. A thin aim line runs from the
-- bow to the target while it draws, fading in from AIM_LINE_FADE to AIM_LINE_SOLID transparency. An arrow seen
-- more than SHOT_LATE seconds after it was loosed isn't shown.
local AIM_HOLD = 0.45
local AIM_LINE_COLOR = Color3.fromRGB(255, 70, 60)
local AIM_LINE_WIDTH = 0.12
local AIM_LINE_FADE = 0.95
local AIM_LINE_SOLID = 0.35
local SHOT_LATE = 0.5
-- A Ward shield: a ForceField bubble this much wider than the body, more see-through as it wears down. A shield
-- gone within SHIELD_EXPIRY_SLACK seconds of its end ran out (no hit shown).
local SHIELD_SIZE = 1.35
local SHIELD_SOLID = 0.2
local SHIELD_FADED = 0.75
local SHIELD_EXPIRY_SLACK = 0.3

type Shown = { status: Types.StatusId, stats: Types.StatusStats, stacks: number }

-- The routes and pits (the Enemies folder's attributes) with the walk grid, decoded once and shared by every
-- enemy, read only: a wave's hundreds would each parse the whole grid as they spawn. The routes are read again
-- after any of them changes (enemies made before keep the ones they started with); the grid never changes in a
-- match.
local sharedField: Types.EnemyField? = nil
local sharedWalls: Types.WalkGrid? = nil
local fieldFolder: Instance? = nil
local function fieldOf(folder: Instance): Types.EnemyField
	if fieldFolder ~= folder then
		fieldFolder, sharedField = folder, nil
		folder.AttributeChanged:Connect(function()
			if fieldFolder == folder then
				sharedField = nil
			end
		end)
	end
	local walls = sharedWalls
	if not walls then
		local walk = ReplicatedStorage:FindFirstChild(FlowField.FOLDER)
		walls = if walk then EnemyRules.readWalls(walk:GetAttributes()) else nil
		sharedWalls = walls
	end
	local shared = sharedField
	if shared and shared.walls == walls then
		return shared
	end
	local field = EnemyRules.readField(folder:GetAttributes())
	field.walls = walls
	sharedField = field
	return field
end

local ARMOR_ATTRS: { [string]: string } = {}
for id in Config.ARMOR do
	ARMOR_ATTRS[id] = ArmorRules.attr(id)
end
local STATUS_ATTRS: { [string]: string } = {}
-- Attribute name -> the status it holds.
local STATUS_OF: { [string]: Types.StatusId } = {}
for status in Config.STATUSES do
	STATUS_ATTRS[status] = StatusRules.attr(status)
	STATUS_OF[StatusRules.attr(status)] = status
end
-- The statuses in `attributes`, strongest look first.
local function readStatuses(attributes: { [string]: unknown }): { Shown }
	local shown = {}
	for status, stats in Config.STATUSES do
		local stacks = attributes[STATUS_ATTRS[status]]
		if typeof(stacks) == "number" then
			table.insert(shown, { status = status, stats = stats, stacks = stacks })
		end
	end
	table.sort(shown, function(a, b)
		return a.stats.order < b.stats.order
	end)
	return shown
end

local function comboColor(name: unknown): Color3
	for _, combo in Config.STATUS_COMBOS do
		if combo.displayName == name then
			return Config.ELEMENT_COLORS[combo.element]
		end
	end
	return Color3.new(1, 1, 1)
end

-- True when a body of `radius` around `center` may be in view (with room for swinging limbs).
local function inView(camera: Camera, center: Vector3, radius: number): boolean
	local point = camera:WorldToViewportPoint(center)
	if point.Z < -radius * 2 then
		return false
	end
	local size = camera.ViewportSize
	local scale = size.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * math.max(point.Z, 1))
	local margin = radius * 2 * scale
	return point.X > -margin and point.X < size.X + margin and point.Y > -margin and point.Y < size.Y + margin
end

local visuals = Instance.new("Folder")
visuals.Name = "EnemyVisuals"
visuals.Parent = workspace

-- Labels above the body and a particle emitter in it, both empty until it has statuses.
local function buildStatusLook(body: Part, radius: number): (BillboardGui, ParticleEmitter)
	local tags = Instance.new("BillboardGui")
	tags.Name = "Statuses"
	tags.Adornee = body
	tags.Size = UDim2.fromOffset(260, TAG_HEIGHT)
	tags.StudsOffsetWorldSpace = Vector3.new(0, radius + 1.5, 0)
	tags.LightInfluence = 0
	tags.MaxDistance = 150
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = tags
	tags.Parent = body

	local attachment = Instance.new("Attachment")
	attachment.Parent = body
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Rate = STATUS_PARTICLES
	emitter.LightEmission = 0.5
	emitter.Lifetime = NumberRange.new(0.5, 0.8)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, 4, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = attachment
	return tags, emitter
end

-- A name tag: a pill in `color`, `icon` (Icons) before the name when given.
local function makeTag(text: string, color: Color3, index: number, icon: Icons.Kind?): TextLabel
	local tag = Instance.new("TextLabel")
	tag.Name = "Tag"
	tag.LayoutOrder = index
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromScale(0, 1)
	tag.BackgroundColor3 = color
	tag.TextColor3 = Color3.fromRGB(30, 30, 40)
	tag.Font = Enum.Font.FredokaOne
	tag.TextSize = 14
	tag.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = tag
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, if icon then TAG_HEIGHT else 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = tag
	if icon then
		local drawn = Icons.make(tag, icon, TAG_HEIGHT - 4)
		drawn.Position = UDim2.new(0, -TAG_HEIGHT / 2 + 1, 0.5, 0)
	end
	return tag
end

-- A status or Marked icon on a dark disc, its stack count in the corner when more than one.
type Chip = { frame: Frame, count: TextLabel }
local function makeChip(kind: Icons.Kind, parent: Instance): Chip
	local frame = Instance.new("Frame")
	frame.Name = "Chip"
	frame.Size = UDim2.fromOffset(TAG_HEIGHT, TAG_HEIGHT)
	frame.BackgroundColor3 = Color3.fromRGB(30, 22, 16)
	frame.BackgroundTransparency = 0.25
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	Icons.make(frame, kind, TAG_HEIGHT - 4).Position = UDim2.fromScale(0.5, 0.5)
	local count = Instance.new("TextLabel")
	count.Name = "Count"
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(1, 3, 1, 3)
	count.Size = UDim2.fromOffset(12, 12)
	count.BackgroundTransparency = 1
	count.TextColor3 = Color3.new(1, 1, 1)
	count.TextStrokeTransparency = 0
	count.Font = Enum.Font.FredokaOne
	count.TextSize = 12
	count.ZIndex = 10
	count.Parent = frame
	frame.Parent = parent
	return { frame = frame, count = count }
end
return function(instance: Instance): Types.Cleanup
	local kind = instance:GetAttribute(ATTR.Kind)
	local kindStats = if typeof(kind) == "string" then (Config.ENEMIES :: any)[kind] :: Types.EnemyStats? else nil
	local folder = instance.Parent
	if not kindStats or not folder then
		warn(`[Enemy] {instance:GetFullName()} has an unknown Kind`)
		return function() end
	end
	local elite = instance:GetAttribute(ATTR.Elite) == true
	local split = instance:GetAttribute(ATTR.Split) == true
	local bossSize: Types.BossSize = if instance:GetAttribute(ATTR.Mini) == true then "Mini" else "Full"
	local stats = if elite
		then EnemyRules.elite(kindStats)
		elseif split then EnemyRules.split(kindStats)
		elseif kindStats.boss then BossRules.stats(kind :: Types.EnemyKind, bossSize)
		else kindStats
	local bossName = if kindStats.boss then BossRules.displayName(kindStats.boss, bossSize) else nil
	local traitId = instance:GetAttribute(ATTR.Trait)
	local trait = if typeof(traitId) == "string"
		then (Config.ELITE_TRAITS :: any)[traitId] :: Types.EliteTraitStats?
		else nil

	local field = fieldOf(folder)
	local path = EnemyRules.route(field, instance:GetAttribute(ATTR.Route), instance:GetAttribute(ATTR.Lane))
	-- The floor point under `position` (it may be in the air).
	local function groundUnder(position: Vector3): Vector3
		local walls = field.walls
		local y = if walls then FlowField.heightAt(walls, position) else EnemyRules.groundY(field)
		return Vector3.new(position.X, y, position.Z)
	end
	-- A flyer moves between air lanes and ground routes (EnemyService): re-read the routes on a change.
	local function rereadPath()
		field = fieldOf(folder)
		path = EnemyRules.route(field, instance:GetAttribute(ATTR.Route), instance:GetAttribute(ATTR.Lane))
	end
	local schoolId = instance:GetAttribute(ATTR.School)
	local spell = if typeof(schoolId) == "string" then (Config.SPELLS :: any)[schoolId] :: Types.SpellStats? else nil
	local accent = if spell then spell.color elseif bossSize == "Mini" and bossName then stats.color else nil
	local enemyLook = EnemyLook.build(instance.Name, kind :: Types.EnemyKind, stats, accent)
	local model, body = enemyLook.model, enemyLook.root
	local animator = EnemyAnimator.new(enemyLook, kind :: Types.EnemyKind, stats)
	-- Mirrors the instance's attributes (kept by AttributeChanged).
	local attributes = instance:GetAttributes()
	local worn = {}
	for id in Config.ARMOR do
		if typeof(attributes[ARMOR_ATTRS[id]]) == "number" then
			table.insert(worn, id)
		end
	end
	local pieces = ArmorLook.build(enemyLook, worn)
	local bossLook = if bossName then BossLook.new(model, attributes[ATTR.DrawAt], attributes[ATTR.ShotAt]) else nil
	local helmeted = table.find(worn, "Helmet") ~= nil
	local eliteLook = if elite or split then EliteLook.build(enemyLook, helmeted, trait, split, model) else nil
	-- HP left in the pieces still worn.
	local function armorLeft(): number
		local total = 0
		for _, piece in pieces do
			local left = attributes[ARMOR_ATTRS[piece.id]]
			total += if typeof(left) == "number" then left else 0
		end
		return total
	end
	local shieldHp = 0
	local bubble: Part? = nil
	local armorHp = armorLeft()
	local knockSeen: number? = nil
	local radius = stats.size / 2
	local facing: Vector3? = nil
	local walked = 0
	local last: Vector3? = nil
	local plan: Types.KnockPlan? = nil
	local planAt: number? = nil
	local bounces: { { at: number, point: Vector3, slam: number? } } = {}
	local bounced = 0
	local hp = attributes[ATTR.Hp]
	local hurtAt = -math.huge
	-- The last hit's jolt: when, which way (flat) and how hard (0..1).
	local joltAt, joltWay, joltStrength = -math.huge, Vector3.zero, 0
	-- The CritAt last shown; a hit that comes with a new one pops as a crit.
	local critSeen = attributes[ATTR.CritAt]
	-- The same for an Echo thread's second landing (EchoAt).
	local echoSeen = attributes[ATTR.EchoAt]
	local defeated = false
	local lastCenter: Vector3? = nil
	local tags, emitter = buildStatusLook(body, radius)
	-- The hover health bar's numbers: HP, max HP, and armor plus a Ward shield.
	local untrackHover = EnemyHover.track(body, radius, function()
		local now, most, shield = attributes[ATTR.Hp], attributes[ATTR.MaxHp], attributes[ATTR.Shield]
		return if typeof(now) == "number" then now else 0,
			if typeof(most) == "number" then most else 0,
			armorLeft() + (if typeof(shield) == "number" then shield else 0)
	end)
	local tint: Color3? = nil
	-- The status material on the body now (nil: its own).
	local shownMaterial: Enum.Material? = nil
	local wasHurt = false
	local auraId = attributes[ATTR.Aura]
	local aura = if typeof(auraId) == "string" then Config.AURAS[auraId] else nil
	local auraLook = if aura then AuraLook.build(body, radius, aura, model) else nil
	-- Seconds of animation not yet posed (far enemies pose in bigger steps).
	local pending = 0
	-- Ranged and bolt Casters: the telegraph line from its bow or staff to what it aims at, hidden unless drawing.
	local aimLine: Part? = nil
	local windUp = if stats.bow then stats.bow.draw elseif spell then spell.cast else 0
	if stats.bow or (spell and spell.boltSpeed) then
		local line = Instance.new("Part")
		line.Name = "AimLine"
		line.Anchored = true
		line.CanCollide = false
		line.CanQuery = false
		line.CanTouch = false
		line.CastShadow = false
		line.Material = Enum.Material.Neon
		line.Color = if spell then spell.color else AIM_LINE_COLOR
		line.Transparency = 1
		line.Size = Vector3.one * AIM_LINE_WIDTH
		line.Parent = model
		aimLine = line
	end

	-- Colors every tinted part: its own color, leaning toward the top status, flashing white while hurt.
	local function paint(hurt: number)
		for _, entry in enemyLook.tinted do
			local color = if tint then entry.color:Lerp(tint, STATUS_TINT) else entry.color
			entry.part.Color = color:Lerp(Color3.new(1, 1, 1), hurt)
		end
	end

	-- What the labels last showed, so a change that leaves them the same doesn't rebuild them.
	local shownKey = nil
	-- Its status and Marked chips, made once each and hidden when not shown.
	local chips: { [string]: Chip } = {}
	local function showStatuses()
		local shown = readStatuses(attributes)
		local hushed = false
		local key = (if attributes[ATTR.Marked] then "M" else "") .. (if attributes[ATTR.Bounty] then "B" else "")
		for _, entry in shown do
			hushed = hushed or entry.stats.hushes == true
			key ..= `|{entry.stats.displayName}{entry.stacks}`
		end
		if key == shownKey then
			return
		end
		shownKey = key
		for _, child in tags:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for _, chip in chips do
			chip.frame.Visible = false
		end
		local function chip(icon: Icons.Kind, stacks: number, index: number)
			local made = chips[icon] or makeChip(icon, tags)
			chips[icon] = made
			made.frame.LayoutOrder = index
			made.frame.Visible = true
			made.count.Text = if stacks > 1 then tostring(stacks) else ""
		end
		if aura then
			local tag = makeTag(aura.displayName, aura.color, 0, "Aura")
			tag.TextTransparency = if hushed then HUSHED_FADE else 0
			tag.Parent = tags
		end
		if bossName then
			makeTag(bossName, BOSS_COLOR, -4, "Boss").Parent = tags
		end
		if elite then
			makeTag(if trait then trait.displayName else "Elite", Config.ELITE.color, -3, "Elite").Parent = tags
		elseif split then
			makeTag("Split", Config.ELITE_TRAITS["Splitter" :: Types.EliteTrait].color, -3).Parent = tags
		end
		if spell then
			local tag = makeTag(spell.displayName, spell.color, -2)
			tag.TextTransparency = if hushed then HUSHED_FADE else 0
			tag.Parent = tags
		end
		if auraLook then
			AuraLook.hush(auraLook, hushed)
		end
		if attributes[ATTR.Marked] then
			chip("Marked", 1, -1)
		end
		if attributes[ATTR.Bounty] then
			chip("Bounty", 1, 0)
		end
		local any = (attributes[ATTR.Marked] ~= nil and attributes[ATTR.Marked] ~= false)
			or attributes[ATTR.Bounty] == true
		for i, entry in shown do
			chip(entry.status :: Icons.Kind, entry.stacks, i)
			any = true
		end
		for _, child in tags:GetChildren() do
			any = any or child:IsA("TextLabel")
		end
		tags.Enabled = any
		local top = shown[1]
		tint = if top then top.stats.color else nil
		local material = if top then top.stats.material else nil
		if material ~= shownMaterial then
			shownMaterial = material
			for _, entry in enemyLook.tinted do
				entry.part.Material = material or entry.material or Enum.Material.SmoothPlastic
			end
		end
		paint(0)
		emitter.Enabled = top ~= nil
		if top then
			emitter.Color = ColorSequence.new(top.stats.color)
		end
	end
	showStatuses()
	local attributeChanged = instance.AttributeChanged:Connect(function(name)
		local before = attributes[name]
		attributes[name] = instance:GetAttribute(name)
		if name == ATTR.Route then
			rereadPath()
			planAt = nil
		elseif name == ATTR.Marked or name == ATTR.Bounty then
			showStatuses()
		elseif string.sub(name, 1, 6) == "Status" then
			showStatuses()
			local status = STATUS_OF[name]
			local sound = if status then Config.STATUSES[status].sound else nil
			if sound and before == nil and attributes[name] ~= nil and lastCenter then
				Sounds.playSpaced(sound, STATUS_SOUND_GAP, lastCenter)
			end
		elseif name == ATTR.ShotAt and (stats.bow or spell) then
			local at, from, direction =
				attributes[ATTR.ShotAt], attributes[ATTR.ShotFrom], attributes[ATTR.ShotDirection]
			if typeof(at) ~= "number" or MatchClock.now() - at >= SHOT_LATE then
				return
			end
			local bow = stats.bow
			if typeof(from) == "Vector3" and typeof(direction) == "Vector3" then
				if bow then
					EnemyArrows.fire(from, direction, at, EnemyArrows.arrow(bow))
					Sounds.play("ArcherLoose", from)
				elseif spell then
					-- A Hex bolt flies only as far as the trap it aims at; a Curse bolt stops at players.
					local aimAt = attributes[ATTR.AimAt]
					local reach = spell.reach
						or if typeof(aimAt) == "Vector3" then (aimAt - from).Magnitude else spell.range
					EnemyArrows.fire(from, direction, at, {
						speed = spell.boltSpeed or 1,
						reach = reach,
						radius = spell.boltRadius or 0,
						color = spell.color,
					})
					Sounds.play("ShamanCast", from)
				end
			elseif spell and lastCenter then
				-- A Ward: a burst of its color around the caster.
				Effects.burst(lastCenter, spell.color, 30, 25, radius * 0.5)
				Sounds.play("ShamanCast", lastCenter)
			end
		elseif name == ATTR.ComboAt and lastCenter then
			local combo = attributes[ATTR.Combo]
			local color = comboColor(combo)
			Effects.popText(lastCenter + Vector3.new(0, radius * 2, 0), `{combo}!`, color, true)
			Effects.burst(lastCenter, color, 30, 40, radius * 0.5)
		elseif name == ATTR.JuggleAt and lastCenter then
			local count = attributes[ATTR.Juggle]
			Effects.popText(lastCenter + Vector3.new(0, radius * 2.6, 0), `Juggle x{count}!`, JUGGLE_COLOR, true)
		elseif name == ATTR.Enraged and attributes[name] and lastCenter and trait then
			Effects.popText(lastCenter + Vector3.new(0, radius * 2, 0), "Enraged!", trait.color, true)
			Effects.burst(lastCenter, trait.color, 30, 30, radius * 0.5)
		elseif name == ATTR.InterruptAt and lastCenter then
			Effects.popText(lastCenter + Vector3.new(0, radius * 2, 0), "Interrupted!", INTERRUPT_COLOR, true)
			Effects.burst(lastCenter, INTERRUPT_COLOR, 24, 30, radius * 0.5)
		elseif name == ATTR.DrainAt and lastCenter and trait then
			Effects.burst(lastCenter, trait.color, 14, 15, radius * 0.4)
		elseif name == ATTR.Multiplier and lastCenter then
			local multiplier = attributes[ATTR.Multiplier] :: number? or 1
			Effects.hugeText(
				lastCenter + Vector3.new(0, radius * 3.2, 0),
				`Combo x{string.format("%g", multiplier)}!`,
				MULTIPLIER_COLOR
			)
			Effects.burst(lastCenter, MULTIPLIER_COLOR, 50, 50, radius * 0.6)
			MatchHud.comboMultiplier(multiplier)
		end
	end)

	-- Its entrance (EnemyEntrance), decided on the first frame: none when far from the camera (or knocked first).
	local entrance: EnemyEntrance.Entrance? = nil
	local firstFrame = true
	local connection
	connection = RunService.RenderStepped:Connect(function(frame)
		-- Animation and turning on the fight's clock (slow motion).
		local dt = frame * MatchClock.scale()
		local time = MatchClock.now()
		local knock = EnemyRules.readKnock(attributes)
		if not knock then
			plan, planAt = nil, nil
		elseif knock.at ~= planAt then
			field.blocked = BlockedCells.get()
			local newPlan = EnemyRules.plan(field, path, knock, radius)
			plan, planAt = newPlan, knock.at
			bounces, bounced = EnemyRules.bounces(newPlan), 0
		end

		local position, direction, phase, spin
		-- How far along its lane it walks (where it is when last walking, while knocked).
		local walkDistance = 0
		if plan then
			position, direction, phase, spin = EnemyRules.planAt(field, plan, time)
			walkDistance = plan.knock.rejoinMax
		else
			local distance = EnemyRules.distanceAt(
				path,
				attributes[ATTR.Distance] :: number? or 0,
				attributes[ATTR.Speed] :: number? or 0,
				attributes[ATTR.StartedAt] :: number? or 0,
				time
			)
			position, direction = EnemyRules.sample(path, distance)
			walkDistance = distance
			phase, spin = "Walk", 0
			if attributes[ATTR.Airborne] == true then
				local liftFrom, liftAt = attributes[ATTR.LiftFrom], attributes[ATTR.LiftAt]
				position = EnemyRules.lift(
					position,
					if typeof(liftFrom) == "Vector3" then liftFrom else nil,
					if typeof(liftAt) == "number" then liftAt else nil,
					time,
					-- Read fresh: a Stone Wall placed after this flyer spawned still lifts it.
					fieldOf(folder).overfly
				)
			else
				position = EnemyRules.ground(field, position)
			end
		end
		local walking = phase == "Walk" or phase == "Return"
		local step = if last then (position - last).Magnitude else 0
		-- Ranged: turns to its aim while drawing and just after the shot.
		local drawAt, shotAt, aimAt = attributes[ATTR.DrawAt], attributes[ATTR.ShotAt], attributes[ATTR.AimAt]
		local drawing = typeof(drawAt) == "number" and not (typeof(shotAt) == "number" and shotAt >= drawAt)
		local aiming = drawing or (typeof(shotAt) == "number" and time - shotAt < AIM_HOLD)
		local heading = direction
		-- Battering a sub-core: turns to it.
		local faceAt = attributes[ATTR.FaceAt]
		local toward = if aiming and typeof(aimAt) == "Vector3"
			then aimAt
			elseif typeof(faceAt) == "Vector3" then faceAt
			else nil
		if toward then
			local flat = Vector3.new(toward.X - position.X, 0, toward.Z - position.Z)
			if flat.Magnitude > 1e-3 then
				heading = flat.Unit
			end
		end
		if walking then
			walked += step
			facing = if facing then facing:Lerp(heading, 1 - math.exp(-TURN_RATE * dt)).Unit else heading
		end
		if aimLine then
			if walking and drawing and typeof(aimAt) == "Vector3" then
				local from = EnemyRules.bowPoint(position, stats.size)
				local progress = math.clamp((time - (drawAt :: number)) / windUp, 0, 1)
				aimLine.Transparency = AIM_LINE_FADE + (AIM_LINE_SOLID - AIM_LINE_FADE) * progress
				aimLine.Size = Vector3.new(AIM_LINE_WIDTH, AIM_LINE_WIDTH, (aimAt - from).Magnitude)
				aimLine.CFrame = CFrame.lookAt((from + aimAt) / 2, aimAt)
			else
				aimLine.Transparency = 1
			end
		end
		last = position
		local look = facing or direction
		local center = position + Vector3.new(0, radius, 0)
		local tumble = CFrame.identity
		if spin ~= 0 then
			-- Flip forward along the flight, around the axis across it.
			tumble = CFrame.fromAxisAngle(Vector3.new(-direction.Z, 0, direction.X).Unit, -spin)
		end
		local attackAt = attributes[ATTR.AttackAt]
		local sinceAttack = if typeof(attackAt) == "number" then time - attackAt else math.huge
		if sinceAttack >= 0 and sinceAttack < LUNGE_TIME then
			center += look * math.sin(sinceAttack / LUNGE_TIME * math.pi) * stats.size * LUNGE_REACH
		end
		local sinceJolt = os.clock() - joltAt
		if sinceJolt < JOLT_TIME then
			center += joltWay * math.sin(sinceJolt / JOLT_TIME * math.pi) * stats.size * JOLT_REACH * joltStrength
		end
		if firstFrame then
			firstFrame = false
			local reach = if Detail.low() then 0.5 else 1
			local from = workspace.CurrentCamera.CFrame.Position
			if not plan and (center - from).Magnitude < Config.ENEMY_FAR_ANIM_DISTANCE * reach then
				local start, startHeading = EnemyRules.sample(path, 0)
				local distance, startedAt = attributes[ATTR.Distance], attributes[ATTR.StartedAt]
				entrance = EnemyEntrance.new(
					if typeof(distance) == "number" then distance else 0,
					if typeof(startedAt) == "number" then startedAt else time,
					time,
					EnemyRules.ground(field, start),
					startHeading,
					radius,
					attributes[ATTR.Airborne] == true,
					bossName ~= nil,
					split
				)
			end
		end
		local grow: number? = nil
		if entrance and plan then
			entrance = nil -- knocked mid-entrance
		elseif entrance then
			local shown, size, squash, over = EnemyEntrance.step(entrance, time, center, groundUnder(position))
			center, grow = shown, size
			if squash ~= 0 then
				animator.squash(squash)
			end
			if over then
				entrance = nil
			end
		end
		body.CFrame = CFrame.new(center) * tumble * CFrame.lookAt(Vector3.zero, look)
		local camera = workspace.CurrentCamera
		lastCenter = center
		while plan and bounced < #bounces and time >= bounces[bounced + 1].at do
			bounced += 1
			if time - bounces[bounced].at < BOUNCE_LATE then
				if bounces[bounced].slam then
					Sounds.playSpaced("WallSlam", BOUNCE_SOUND_GAP, center)
					Effects.burst(center, DUST_COLOR, 24, 25, radius * 0.8)
				else
					Sounds.playSpaced("WallThud", BOUNCE_SOUND_GAP, center)
					Effects.burst(center, DUST_COLOR, 10, 15, radius * 0.5)
				end
			end
		end
		if auraLook then
			AuraLook.step(auraLook, groundUnder(position), time)
		end
		if bossLook then
			BossLook.step(bossLook, attributes, time, center, radius, path, walkDistance)
		end
		if eliteLook then
			local chargeUntil = attributes[ATTR.ChargeUntil]
			EliteLook.setActive(
				eliteLook,
				attributes[ATTR.Enraged] == true
					or attributes[ATTR.Regen] == true
					or typeof(chargeUntil) == "number" and time < chargeUntil
			)
			EliteLook.step(eliteLook, time, groundUnder(position))
		end

		local newHp = attributes[ATTR.Hp]
		-- A Ward shield counts with the armor (a hit on it flashes and clanks), unless it just ran out.
		local shieldAttr, shieldUntil = attributes[ATTR.Shield], attributes[ATTR.ShieldUntil]
		local newShield = if typeof(shieldAttr) == "number" then shieldAttr else 0
		if
			newShield == 0
			and shieldHp > 0
			and typeof(shieldUntil) == "number"
			and time >= shieldUntil - SHIELD_EXPIRY_SLACK
		then
			armorHp -= shieldHp
		end
		shieldHp = newShield
		local newArmorHp = armorLeft() + newShield
		local shieldMax = attributes[ATTR.ShieldMax]
		if newShield > 0 and typeof(shieldMax) == "number" and shieldMax > 0 then
			if not bubble then
				local ball = Instance.new("Part")
				ball.Name = "WardShield"
				ball.Shape = Enum.PartType.Ball
				ball.Anchored = true
				ball.CanCollide = false
				ball.CanQuery = false
				ball.CanTouch = false
				ball.CastShadow = false
				ball.Material = Enum.Material.ForceField
				ball.Color = Config.SPELLS["Ward" :: Types.SpellId].color
				ball.Size = Vector3.one * stats.size * SHIELD_SIZE
				ball.Parent = model
				bubble = ball
			end
			local shown = bubble :: Part
			shown.CFrame = CFrame.new(center)
			shown.Transparency = SHIELD_FADED + (SHIELD_SOLID - SHIELD_FADED) * math.clamp(newShield / shieldMax, 0, 1)
		elseif bubble then
			bubble:Destroy()
			bubble = nil
		end
		local push = if knock and knock.at ~= knockSeen then knock.velocity * 0.3 else Vector3.zero
		for i = #pieces, 1, -1 do
			local piece = pieces[i]
			if attributes[ARMOR_ATTRS[piece.id]] == nil then
				table.remove(pieces, i)
				ArmorLook.fling(enemyLook, piece, center, push)
				if eliteLook and piece.id == "Helmet" then
					EliteLook.lower(eliteLook)
				end
				Effects.burst(piece.parts[1].Position, ARMOR_COLOR, 14, 25, 0.5)
				Sounds.play("ArmorBreak", center)
			end
		end
		if typeof(newHp) == "number" and typeof(hp) == "number" and newHp + newArmorHp < hp + armorHp then
			hurtAt = os.clock()
			local lost = hp + armorHp - newHp - newArmorHp
			local color = (Config.ELEMENT_COLORS :: any)[attributes[ATTR.HitElement]] or Color3.new(1, 1, 1)
			local critAt = attributes[ATTR.CritAt]
			local crit = critAt ~= critSeen
			if crit then
				critSeen = critAt
				Effects.critNumber(center + Vector3.new(0, radius * 1.4, 0), lost)
				Effects.burst(center, CRIT_COLOR, 24, 45, radius * 0.45)
				Effects.ring(center, radius, CRIT_COLOR)
				Sounds.play("CritSting", center)
			else
				Effects.damageNumber(center + Vector3.new(0, radius, 0), lost, color, lost >= BIG_HIT)
			end
			local weapon, by = attributes[ATTR.HitWeapon], attributes[ATTR.HitBy]
			local hitter = if typeof(by) == "number" then Players:GetPlayerByUserId(by) else nil
			-- A themed weapon skin's hit bursts its theme's particles instead (Config.THEME_WEAPON).
			local themed = if typeof(weapon) == "string"
					and newHp < hp
					and hitter
				then Skins.heldLook(hitter.Character)
				else nil
			if themed then
				Effects.themeBurst(center, themed.particle)
			else
				Effects.burst(center, if newHp < hp then stats.color else ARMOR_COLOR, 6, 20, 0.6)
			end
			local echoAt = attributes[ATTR.EchoAt]
			local echo = echoAt ~= echoSeen
			if echo then
				echoSeen = echoAt
			end
			local weaponStats = Config.WEAPONS[attributes[ATTR.HitWeapon] :: any]
			if echo then
				Effects.echoRipple(center, radius, if weaponStats then weaponStats.color else color)
			end
			-- A weapon's own hit sound where it hurts (also on the defeating blow); armor still clanks. A crit plays it
			-- higher and louder, on armor too.
			local hitSound = if typeof(weapon) == "string" and (newHp < hp or crit)
				then WeaponSounds.of(weapon, hitter).hit
				else nil
			if hitSound and crit then
				Sounds.play(hitSound, center, Config.CRIT_SOUND.pitch, Config.CRIT_SOUND.loudness)
			elseif hitSound and echo then
				-- An echo rings again, lower and softer.
				Sounds.play(hitSound, center, Config.ECHO_SOUND.pitch, Config.ECHO_SOUND.loudness)
			elseif hitSound then
				Sounds.play(hitSound, center)
			end
			if newHp <= 0 then
				defeated = true
				if auraLook then
					AuraLook.pop(auraLook, center, radius)
				end
				if elite then
					Effects.burst(center, Config.ELITE.color, 20, 35, radius * 0.5)
					Effects.ring(center, radius, Config.ELITE.color)
					Sounds.play("EliteDefeat", center)
				end
				if bossName then
					-- A first phase with a dismount isn't the end of it.
					local text = if BossRules.nextPhase(kind :: Types.EnemyKind)
						then "Dismounted!"
						else `{bossName} defeated!`
					Effects.hugeText(center + Vector3.new(0, radius * 2.5, 0), text, BOSS_COLOR)
					Effects.burst(center, BOSS_COLOR, 60, 60, radius * 0.4)
					Effects.blastArea(groundUnder(position), radius * BOSS_WAVE, BOSS_COLOR)
					Sounds.play("BossDefeat", center)
					for i, degrees in BOSS_SHAKE do
						task.delay((i - 1) * BOSS_SHAKE_GAP, CameraController.kick, degrees)
					end
				end
				if eliteLook then
					EliteLook.pop(eliteLook)
				end
				for _, piece in pieces do
					ArmorLook.fling(enemyLook, piece, center, push)
				end
				attributeChanged:Disconnect()
				Effects.burst(center, stats.color, 12, 35, radius * 0.4)
				Effects.confetti(center, attributes[ATTR.Killer], math.clamp(radius * 0.25, 0.25, 0.8))
				MultiKill.note(center + Vector3.new(0, radius * 2.2, 0), attributes[ATTR.Killer])
				Sounds.play("EnemyPop", center)
				EnemyPops.fire(center)
				connection:Disconnect()
				EnemyLook.pop(enemyLook, center, push)
				return
			end
			if not hitSound then
				Sounds.play(if newHp < hp then "EnemyHit" else "ArmorClank", center)
			end
			-- Recoils along a fresh knock, else away from the camera.
			local recoil = center - camera.CFrame.Position
			if knock and knock.at ~= knockSeen and knock.velocity.Magnitude > 0 then
				recoil = knock.velocity
			end
			local maxHp = attributes[ATTR.MaxHp]
			local share = if typeof(maxHp) == "number" and maxHp > 0 then lost / maxHp else 0
			local strength = math.clamp(share * RECOIL_PER_HP, RECOIL_MIN, 1)
			animator.hit(body.CFrame:VectorToObjectSpace(recoil), strength)
			local flat = Vector3.new(recoil.X, 0, recoil.Z)
			if flat.Magnitude > 1e-3 then
				joltAt, joltWay, joltStrength = os.clock(), flat.Unit, strength
			end
		end
		if typeof(newHp) == "number" and typeof(hp) == "number" and newHp > hp and trait and attributes[ATTR.Regen] then
			Effects.burst(center, trait.color, 4, 8, radius * 0.4)
		end
		knockSeen = if knock then knock.at else nil
		hp = newHp
		armorHp = newArmorHp
		pending += dt
		local reach = if Detail.low() then 0.5 else 1
		local away = (center - camera.CFrame.Position).Magnitude
		local interval = if away < Config.ENEMY_NEAR_ANIM_DISTANCE * reach
			then 0
			elseif away < Config.ENEMY_FAR_ANIM_DISTANCE * reach then Config.ENEMY_MID_ANIM_INTERVAL
			else Config.ENEMY_FAR_ANIM_INTERVAL
		if not inView(camera, center, radius) then
			pending = 0
		elseif pending >= interval then
			animator.step(pending, {
				walked = walked,
				moving = walking and step > dt * 0.5,
				knocked = not walking,
				attributes = attributes,
				time = time,
				grow = grow,
			})
			pending = 0
		end
		local hurt = math.clamp(1 - (os.clock() - hurtAt) / HURT_TIME, 0, 1)
		if hurt > 0 or wasHurt then
			paint(hurt)
			wasHurt = hurt > 0
		end
	end)
	model.Parent = visuals

	return function()
		connection:Disconnect()
		attributeChanged:Disconnect()
		untrackHover()
		model:Destroy()
		if not defeated and lastCenter then
			Effects.burst(lastCenter, stats.color, 16, 25, radius * 0.4)
			-- A pit fall's (gone the frame it's credited, so read it off the instance).
			Effects.confetti(lastCenter, instance:GetAttribute(ATTR.Killer), math.clamp(radius * 0.25, 0.25, 0.8))
			MultiKill.note(lastCenter + Vector3.new(0, radius * 2.2, 0), instance:GetAttribute(ATTR.Killer))
		end
	end
end
