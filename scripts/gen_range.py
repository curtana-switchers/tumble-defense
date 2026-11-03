"""Writes maps/TestRange.rbxmx, the test range (ROADMAP 0.3.8.6).

Eight walled lanes run north (+Z) from a hall. Each lane: a 12-stud floor grid, grid walls both sides, a
roofed stretch (ceiling grid), an EnemySpawn at its mouth and a RouteGoal at its far end, so its dummy walks
the lane and nothing else. Lane 8 has a Tumble Pit trench on its east side. Players walk the hall, or take the
ramp to the balcony over the lane mouths and walk the wall tops. East of lane 8 the weapon range (ROADMAP 0.3.8.7) is
lane 9: an open 32-stud floor grid, walled but unroofed, its mouth on the hall, so players walk in beside its
dummy. Run: python scripts/gen_range.py
"""

import base64
import pathlib

LANES = 8
PITCH = 16  # lane floor (12) + divider (4)
WIDTH = 12
LENGTH = 64
HEIGHT = 16
ROOF = (40, 56)  # z span of each lane's roof
PIT = (20, 44)  # z span of lane 8's pit trench

# Rotation rows (R00..R22) by which way the part's +Y face points.
UP = (1, 0, 0, 0, 1, 0, 0, 0, 1)
DOWN = (1, 0, 0, 0, -1, 0, 0, 0, -1)
EAST = (0, 1, 0, 0, 0, 1, 1, 0, 0)  # faces +X; size = (length along Z, 2, height)
WEST = (0, -1, 0, 0, 0, 1, -1, 0, 0)  # faces -X
SOUTH = (1, 0, 0, 0, 0, 1, 0, -1, 0)  # faces -Z; size = (length along X, 2, height)

MAT = {"Plastic": 272, "Neon": 288, "Wood": 512, "WoodPlanks": 528, "Slate": 800, "Concrete": 816, "Cobblestone": 880}
FLOOR = (0xB4AA96, "Concrete")
WALL = (0x9C7A54, "WoodPlanks")
ROOF_LOOK = (0x7A4A32, "WoodPlanks")
HALL = (0x8C8A86, "Cobblestone")
PIT_LOOK = (0x1A141F, "Slate")
TRIM = (0x6E5236, "Wood")
MARKER = (0xFF00FF, "Plastic")

items = []


def part(name, pos, size, rot=UP, look=TRIM, tags=(), marker=False, cls="Part"):
    items.append((cls, name, pos, size, rot, look, tags, marker))


def wall(name, pos, size, rot):
    part(name, pos, size, rot, WALL, ("GridSurface",))


for i in range(LANES):
    x0 = i * PITCH
    mid = x0 + WIDTH / 2
    n = i + 1
    part(f"Lane{n}Floor", (mid, -1, LENGTH / 2), (WIDTH, 2, LENGTH), UP, FLOOR, ("GridSurface",))
    part(f"Lane{n}Roof", (mid, HEIGHT + 1, sum(ROOF) / 2), (WIDTH, 2, ROOF[1] - ROOF[0]), DOWN, ROOF_LOOK, ("GridSurface",))
    part(f"Spawn{n}", (mid, 0.5, 6), (8, 1, 8), UP, MARKER, ("EnemySpawn",), marker=True)
    part(f"Goal{n}", (mid, 0.5, LENGTH - 4), (8, 1, 4), UP, MARKER, ("RouteGoal",), marker=True)
    if i < LANES - 1:
        # The divider: one grid face toward each lane, its top a 4-stud walkway.
        wall(f"Divider{n}West", (x0 + 13, HEIGHT / 2, LENGTH / 2), (LENGTH, 2, HEIGHT), WEST)
        wall(f"Divider{n}East", (x0 + 15, HEIGHT / 2, LENGTH / 2), (LENGTH, 2, HEIGHT), EAST)

east = LANES * PITCH - 4  # lane 8's east edge (124)
wall("WestWall", (-1, HEIGHT / 2, LENGTH / 2), (LENGTH, 2, HEIGHT), EAST)
wall("NorthWall", (east / 2, HEIGHT / 2, LENGTH + 1), (east + 4, 2, HEIGHT), SOUTH)
south_len, north_len = PIT[0], LENGTH - PIT[1]
wall("EastWallSouth", (east + 1, HEIGHT / 2, south_len / 2), (south_len, 2, HEIGHT), WEST)
wall("EastWallNorth", (east + 1, HEIGHT / 2, PIT[1] + north_len / 2), (north_len, 2, HEIGHT), WEST)
# Under the east wall's two stretches, so no gap shows below them from the pit.
part("EastLipSouth", (east + 1, -1, south_len / 2), (2, 2, south_len), UP, PIT_LOOK)
part("EastLipNorth", (east + 1, -1, PIT[1] + north_len / 2), (2, 2, north_len), UP, PIT_LOOK)

# Lane 8's pit trench, x 124..136, with a ledge to x 140.
pit_mid = sum(PIT) / 2
pit_len = PIT[1] - PIT[0]
part("TumblePit", (east + 6, -22, pit_mid), (12, 36, pit_len), UP, MARKER, ("TumblePit",), marker=True)
part("PitWallWest", (east - 1, -21, pit_mid), (2, 38, pit_len), UP, PIT_LOOK)
part("PitWallEast", (east + 13, -21, pit_mid), (2, 38, pit_len), UP, PIT_LOOK)
# A floor grid past the trench: knocks stop at the floors' bounds, so the pit must lie inside them.
part("PitLedge", (east + 14, -1, pit_mid), (4, 2, pit_len), UP, FLOOR, ("GridSurface",))
part("OuterEast", (east + 17, HEIGHT / 2 - 1, pit_mid), (2, HEIGHT + 2, pit_len + 4), UP, PIT_LOOK)
for side, z in (("South", PIT[0] - 1), ("North", PIT[1] + 1)):
    part(f"PitWall{side}Low", (east + 6, -21, z), (16, 38, 2), UP, PIT_LOOK)
    part(f"PitWall{side}High", (east + 9, HEIGHT / 2 - 1, z), (14, HEIGHT + 2, 2), UP, PIT_LOOK)

# The weapon range, x 144..176, z 0..56: lane 9, the last spawn by name. Its floor starts at z 0 like the lanes',
# so knocks stop at its mouth (MapService.getBounds), and its walls are plain (no grid) so it stays a firing range.
GALLERY = (144, 176)
GALLERY_LENGTH = 56
gallery_mid = sum(GALLERY) / 2
gallery_width = GALLERY[1] - GALLERY[0]
part("GalleryFloor", (gallery_mid, -1, GALLERY_LENGTH / 2), (gallery_width, 2, GALLERY_LENGTH), UP, FLOOR, ("GridSurface",))
part("Spawn9", (gallery_mid, 0.5, 6), (8, 1, 8), UP, MARKER, ("EnemySpawn",), marker=True)
part("Goal9", (gallery_mid, 0.5, GALLERY_LENGTH - 4), (8, 1, 4), UP, MARKER, ("RouteGoal",), marker=True)
part("GalleryWest", (GALLERY[0] - 1, HEIGHT / 2 - 1, GALLERY_LENGTH / 2 + 1), (2, HEIGHT + 2, GALLERY_LENGTH + 2), UP, TRIM)
part("GalleryEast", (GALLERY[1] + 1, HEIGHT / 2 - 1, GALLERY_LENGTH / 2 + 1), (2, HEIGHT + 2, GALLERY_LENGTH + 2), UP, TRIM)
part("GalleryNorth", (gallery_mid, HEIGHT / 2 - 1, GALLERY_LENGTH + 1), (gallery_width, HEIGHT + 2, 2), UP, TRIM)

# The hall, x -16..180, z -28..0, and its walls.
hall_east = GALLERY[1] + 4
part("HallFloor", ((hall_east - 16) / 2, -1, -14), (hall_east + 16, 2, 28), UP, HALL)
part("HallSouth", ((hall_east - 16) / 2, 8, -29), (hall_east + 20, 16, 2), UP, TRIM)
part("HallWest", (-17, 8, -14), (2, 16, 28), UP, TRIM)
part("HallEast", (hall_east + 1, 8, -14), (2, 16, 28), UP, TRIM)
part("RailWest", (-9, 2, 1), (14, 4, 2), UP, TRIM)
# From lane 8's east wall to the weapon range's west wall, and past its east wall to the hall's.
part("RailEast", ((east + 2 + GALLERY[0] - 2) / 2, 2, 1), (GALLERY[0] - 2 - (east + 2), 4, 2), UP, TRIM)
part("RailFarEast", ((GALLERY[1] + 2 + hall_east) / 2, 2, 1), (hall_east - GALLERY[1] - 2, 4, 2), UP, TRIM)
# Balcony over the lane mouths at wall-top height, and the ramp up to it.
part("Balcony", (55, HEIGHT - 1, -2), (142, 2, 4), UP, TRIM)
part("Ramp", (-12, HEIGHT / 2, -16), (8, HEIGHT, 24), UP, TRIM, cls="WedgePart")

part("CorePedestal", (132, 1, -16), (10, 2, 10), UP, (0x707076, "Slate"))
part("Core", (132, 5, -16), (6, 6, 6), UP, (0x5AD7FF, "Neon"), ("Core",))
part("PlayerSpawn", (60, 0.5, -16), (8, 1, 8), UP, MARKER, ("PlayerSpawn",), marker=True)


def fmt(v):
    return f"{v:g}"


def xml():
    out = ['<roblox version="4">', '  <Item class="Model" referent="0">', "    <Properties>"]
    out += ['      <string name="Name">TestRange</string>', '      <bool name="NeedsPivotMigration">false</bool>']
    out.append("    </Properties>")
    for ref, (cls, name, pos, size, rot, look, tags, marker) in enumerate(items, 1):
        color, material = look
        p = [f'    <Item class="{cls}" referent="{ref}">', "      <Properties>"]
        p.append(f'        <string name="Name">{name}</string>')
        p.append('        <bool name="Anchored">true</bool>')
        p.append('        <token name="BottomSurface">0</token>')
        p.append('        <CoordinateFrame name="CFrame">')
        for key, value in zip(("X", "Y", "Z"), pos):
            p.append(f"          <{key}>{fmt(value)}</{key}>")
        for key, value in zip(("R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"), rot):
            p.append(f"          <{key}>{fmt(value)}</{key}>")
        p.append("        </CoordinateFrame>")
        p.append(f'        <bool name="CanCollide">{"false" if marker else "true"}</bool>')
        if marker:
            p.append('        <bool name="CanQuery">false</bool>')
            p.append('        <bool name="CanTouch">false</bool>')
            p.append('        <bool name="CastShadow">false</bool>')
        p.append(f'        <Color3uint8 name="Color3uint8">{color}</Color3uint8>')
        p.append(f'        <token name="Material">{MAT[material]}</token>')
        p.append('        <Vector3 name="size">')
        for key, value in zip(("X", "Y", "Z"), size):
            p.append(f"          <{key}>{fmt(value)}</{key}>")
        p.append("        </Vector3>")
        if tags:
            encoded = base64.b64encode("\0".join(tags).encode()).decode()
            p.append(f'        <BinaryString name="Tags">{encoded}</BinaryString>')
        p.append('        <token name="TopSurface">0</token>')
        p.append(f'        <float name="Transparency">{"1" if marker else "0"}</float>')
        p += ["      </Properties>", "    </Item>"]
        out += p
    out += ["  </Item>", "</roblox>", ""]
    return "\n".join(out)


path = pathlib.Path(__file__).resolve().parent.parent / "maps" / "TestRange.rbxmx"
path.write_text(xml(), encoding="utf-8", newline="\n")
print(f"wrote {path} ({len(items)} parts)")
