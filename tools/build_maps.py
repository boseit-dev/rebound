"""Builds the four REBOUND regions, checks reachability and writes scripts/data/region_*.gd.

Run: python3 tools/build_maps.py [--preview REGION]
Markers: P start, C beacon, * aether, o energy orb, $ memory shard, H heart vessel, U engine coil,
A ability shrine, T story trigger, n NPC, E exit, [ ] K boss arena, m mover, g gear, c crusher,
! slam switch, l lamp, W waterfall, Y landmark, Z escape wall. Enemies: a s u t h d x k.
Tiles: # solid, = one-way, ^ spikes, B bounce pad, R ricochet, % cracked, ~ crumble, L lava, | gate, G gravity field.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from mapkit import Map, check, report, write_gd, preview  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..")


def city():
    """Fallen City (overhaul layout): vertical, two routes over the rooftops, secrets in every section."""
    m = Map(254, 44)
    # A — waking on a high ledge of the collapsed plaza; broken stairs lead down
    m.ground(0, 14, 30)
    m.put(3, 29, "P")
    m.put(6, 29, "T", event="wake")
    m.put(10, 29, "T", event="tut_move")
    m.put(12, 29, "l")
    m.ground(15, 18, 32)
    m.ground(19, 29, 34)
    m.put(21, 33, "*")
    # B — the chimney: wall-jump up between two ruined towers; a cracked wall hides a balcony
    m.fill(25, 16, 25, 31)
    m.put(27, 33, "T", event="tut_wall", h=8)
    m.fill(19, 17, 24, 18)
    m.fill(19, 22, 24, 23)
    m.fill(25, 19, 25, 21, "%")
    m.put(21, 21, "*")
    m.put(23, 21, "*")
    # C — rooftops: a dash gap; miss it and you climb out of the courtyard pit
    m.ground(30, 44, 14)
    m.put(36, 13, "*")
    m.put(43, 13, "T", event="tut_dash")
    m.ground(45, 66, 30)
    m.put(47, 29, "*")
    m.fill(51, 14, 58, 29)
    m.put(55, 13, "l")
    m.ground(59, 66, 18)
    # D — the old plaza: first foes, a ladder of ledges to a memory shard, the bell tower ahead
    m.ground(67, 118, 26)
    m.put(69, 25, "T", event="tut_attack")
    m.put(74, 25, "T", event="first_enemy")
    m.put(80, 25, "a")
    m.put(93, 25, "a")
    m.fill(72, 23, 74, 23, "=")
    m.fill(77, 20, 79, 20, "=")
    m.fill(82, 17, 84, 17, "=")
    m.put(83, 16, "$", lore="city_1")
    m.put(88, 25, "l")
    m.put(97, 25, "C")
    # E — Orrin's vault below the plaza: the Rebound Engine; rebound up and out
    m.clear(101, 26, 103, 28)
    m.clear(101, 29, 118, 34)
    m.put(105, 34, "C")
    m.put(110, 34, "T", event="engine")
    m.put(112, 34, "T", event="tut_rebound")
    m.fill(114, 30, 116, 30, "=")
    m.clear(117, 26, 118, 28)
    m.put(108, 30, "l")
    # the broken bell tower: Super Bounce up its shaft to a heart vessel
    m.ground(119, 159, 26)
    m.put(121, 25, "T", event="tut_bounce")
    m.fill(123, 6, 123, 22)
    m.fill(129, 10, 129, 25)
    m.fill(124, 19, 128, 19, "=")
    m.fill(124, 12, 127, 12, "=")
    m.put(125, 11, "H")
    m.put(126, 25, "o")
    # F — the bell-yard: Mara, scouts, a bounce pad to a high ledge
    m.put(134, 25, "C")
    m.put(138, 25, "n", npc="mara")
    m.put(146, 18, "s")
    m.put(150, 25, "a")
    m.put(156, 26, "B")
    m.fill(153, 17, 158, 17, "=")
    m.put(154, 16, "o")
    m.put(157, 16, "*")
    # G — the terraces: a cracked cliff face hides a shard; the parry shrine and casters
    m.ground(160, 186, 22)
    m.fill(160, 23, 160, 25, "%")
    m.clear(161, 23, 164, 25)
    m.put(163, 25, "$", lore="city_2")
    m.put(166, 21, "A", ability="parry")
    m.fill(170, 17, 174, 21)
    m.put(172, 16, "t")
    m.fill(178, 15, 182, 21)
    m.put(180, 14, "t", delay=2.2)
    m.put(176, 21, "a")
    m.fill(184, 15, 186, 15, "=")
    m.put(185, 14, "$", lore="city_3")
    # H — the fallen bridge: crumbling stones over the abyss, a guardian on the far side
    m.ground(187, 200, 42)
    m.fill(187, 41, 200, 41, "^")
    m.fill(188, 22, 189, 22, "~")
    m.fill(192, 21, 193, 21, "~")
    m.fill(196, 22, 197, 22, "~")
    m.ground(201, 212, 22)
    m.put(206, 21, "u")
    m.put(210, 21, "C")
    # J — the First Gate: the Iron Sentinel's arena
    m.ground(213, 253, 28)
    m.put(213, 27, "[")
    m.put(242, 27, "]")
    m.put(236, 27, "K", boss="sentinel", h=15)
    m.put(248, 27, "E", to=1, needs="sentinel")
    m.put(245, 27, "l")
    meta = {"id": "city", "style": "city", "music": "city", "boss_music": "boss_mech", "boss": "sentinel",
            "boss_reward": "", "objective": "Find Orrin's vault beneath the old plaza.", "objective_after": "Pass through the First Gate.",
            "arrive_event": ""}
    return m, meta, {"engine", "bounce"}, []


def depths():
    m = Map(270, 36)
    # A — the lift shaft mouth, stepping down into the heat
    m.ground(0, 20, 12)
    m.put(3, 11, "P")
    m.put(2, 6, "l")
    m.put(12, 11, "Y", kind="gear")
    m.ground(21, 26, 15)
    m.ground(27, 34, 18)
    m.put(30, 17, "a")
    # B — the slag lake, crossed on a rail platform
    m.ground(35, 56, 30)
    m.fill(35, 29, 56, 29, "L")
    m.put(38, 18, "m", w=3, dx=14, dy=0, period=5.0)
    m.fill(45, 12, 48, 12, "=")
    m.put(46, 11, "$", lore="depths_1")
    m.ground(57, 64, 18)
    m.put(59, 17, "C")
    # C — the press hall: crushers under a low ceiling
    m.ground(65, 97, 18)
    m.fill(61, 6, 97, 12)
    m.put(68, 13, "c", period=3.0, delay=0.0, w=2)
    m.put(76, 13, "c", period=3.0, delay=1.0, w=2)
    m.put(84, 13, "c", period=2.4, delay=0.4, w=2)
    m.put(72, 17, "o")
    m.put(80, 17, "a")
    m.put(90, 17, "x")
    m.put(94, 17, "A", ability="dash")
    m.put(64, 13, "l")
    # D — Brann's forge-stop and the ricochet chimney
    m.ground(98, 104, 18)
    m.put(100, 17, "n", npc="brann")
    m.fill(104, 4, 104, 14, "R")  # open at the bottom: walk in, wall-jump up
    m.fill(109, 6, 109, 17, "R")
    m.clear(105, 4, 108, 17)
    m.ground(105, 109, 18)
    m.put(106, 17, "*")
    m.put(107, 10, "*")
    # E — upper catwalks: saw-gears and scouts, then the slam shrine and its locked door
    m.ground(110, 152, 8)
    m.fill(98, 0, 152, 0)
    m.put(118, 5, "g", r=1.0, dx=6, dy=0, period=4.0, speed=4.0)
    m.put(128, 3, "s")
    m.put(132, 7, "C")
    m.put(136, 7, "A", ability="slam")
    m.put(141, 7, "!")
    m.fill(146, 1, 150, 2)
    m.fill(148, 3, 148, 7, "|")
    m.fill(112, 4, 114, 4, "=")
    m.put(113, 3, "$", lore="depths_2")
    m.put(124, 7, "l")
    # F — down into the forge: lava pools, a guardian and a charger; a cracked floor hides a coil
    m.ground(153, 165, 8)
    m.ground(166, 169, 20)
    m.ground(170, 178, 22)
    m.fill(170, 21, 178, 21, "L")
    m.fill(172, 17, 173, 17, "=")
    m.fill(176, 18, 177, 18, "=")
    m.ground(179, 207, 20)
    m.put(181, 19, "C")
    m.put(186, 19, "u")
    m.put(197, 19, "h")
    m.fill(194, 20, 196, 20, "%")
    m.clear(192, 21, 199, 23)
    m.put(196, 23, "U")
    m.put(193, 23, "*")
    m.put(183, 6, "W")
    m.fill(181, 4, 185, 5)
    m.put(166, 12, "g", r=1.2, orbit=0, dx=0, dy=4, period=3.0, speed=5.0)
    # G — the foundry floor: a warden and a caster guard the way to the Titan
    m.fill(202, 17, 204, 19)
    m.put(203, 16, "t", delay=1.5)
    m.put(212, 19, "d")
    m.ground(208, 227, 20)
    m.fill(216, 14, 218, 14, "=")
    m.put(217, 13, "$", lore="depths_3")
    m.put(224, 19, "C")
    m.put(220, 19, "l")
    # H — the Great Furnace: the Forge Titan
    m.ground(228, 269, 26)
    m.put(228, 25, "[")
    m.put(259, 25, "]")
    m.put(252, 25, "K", boss="titan", h=15)
    m.put(265, 25, "E", to=2, needs="titan")
    m.put(262, 25, "l")
    meta = {"id": "depths", "style": "depths", "music": "depths", "boss_music": "boss_mech", "boss": "titan",
            "boss_reward": "", "objective": "Find the way down to the Great Furnace.",
            "objective_after": "Ride the lift up into the Lost Wilds.", "arrive_event": "depths_arrive"}
    return m, meta, {"engine", "bounce", "parry", "dash", "slam"}, [(38, 18, 14, 0, 3)]


def wilds():
    m = Map(270, 40)
    # A — waking under the great tree
    m.ground(0, 18, 24)
    m.put(3, 23, "P")
    m.put(10, 23, "Y", kind="tree")
    m.put(14, 4, "W")
    m.fill(12, 2, 16, 3)
    m.fill(7, 18, 11, 18, "=")
    m.put(9, 17, "$", lore="wilds_1")
    # B — rolling hills
    m.ground(19, 30, 22)
    m.put(25, 21, "a")
    m.ground(31, 40, 25)
    m.fill(33, 22, 36, 22, "=")
    m.put(34, 21, "*")
    m.ground(41, 55, 21)
    m.put(48, 14, "s")
    m.put(52, 20, "a")
    # C — the thorn ravine, crossed on crumbling roots
    m.ground(56, 80, 34)
    m.fill(56, 33, 80, 33, "^")
    m.fill(59, 21, 60, 21, "~")
    m.fill(64, 20, 65, 20, "~")
    m.fill(69, 21, 70, 21, "~")
    m.fill(74, 20, 75, 20, "~")
    m.fill(66, 28, 70, 28)
    m.put(68, 27, "U")
    m.ground(81, 96, 21)
    m.put(83, 20, "C")
    m.put(88, 20, "n", npc="tamsin")
    m.put(93, 20, "A", ability="recover")
    m.put(90, 20, "l")
    # D — the leap of faith: Air Recovery makes it comfortable
    m.ground(97, 104, 36)
    m.fill(97, 35, 104, 35, "^")
    m.ground(105, 150, 24)
    m.put(108, 23, "*")
    # E — the canopy floor: casters in the boughs, a knight on patrol, a pad to a hidden hollow
    m.fill(113, 18, 115, 19)  # a bough to walk under
    m.put(114, 17, "t")
    m.put(120, 24, "B")
    m.fill(118, 13, 123, 13, "=")
    m.put(121, 12, "H")
    m.fill(128, 19, 131, 19, "=")
    m.put(130, 18, "o")
    m.put(136, 23, "Y", kind="tree")
    m.put(142, 23, "k")
    m.put(148, 23, "C")
    # F — climbing the falls to the high meadow
    m.ground(151, 160, 24)
    m.ground(161, 166, 21)
    m.ground(167, 172, 18)
    m.ground(173, 178, 15)
    m.put(179, 15, "m", w=3, dx=0, dy=-5, period=4.0)
    m.ground(179, 183, 36)
    m.fill(179, 35, 183, 35, "^")
    m.put(181, 3, "W")
    m.fill(179, 1, 183, 2)
    m.ground(184, 207, 10)
    m.put(186, 9, "C")
    m.put(192, 9, "$", lore="wilds_2")
    m.put(196, 9, "h")
    m.put(200, 3, "s")
    m.put(204, 9, "l")
    # G — down into the hollow grove
    m.ground(208, 216, 14)
    m.put(212, 13, "a")
    m.ground(217, 228, 18)
    m.put(219, 17, "$", lore="wilds_3")
    m.put(224, 17, "C")
    # H — the Hollow Stag's clearing
    m.ground(229, 269, 22)
    m.put(229, 21, "[")
    m.put(259, 21, "]")
    m.put(252, 21, "K", boss="stag", h=14)
    m.put(265, 21, "E", to=3, needs="stag")
    m.put(244, 21, "Y", kind="tree")
    meta = {"id": "wilds", "style": "wilds", "music": "wilds", "boss_music": "boss_stag", "boss": "stag",
            "boss_reward": "overcharge", "objective": "Follow the river to the heart of the grove.",
            "objective_after": "Climb the roots to the Gravity Core.", "arrive_event": "wilds_arrive"}
    return m, meta, {"engine", "bounce", "parry", "dash", "slam", "recover"}, [(179, 15, 0, -5, 3)]


def core():
    m = Map(300, 40)
    # A — the threshold
    m.ground(0, 20, 24)
    m.put(3, 23, "P")
    m.put(12, 23, "Y", kind="pylon")
    m.put(17, 23, "l")
    # B — the first inverted field: fall up, walk the ceiling, drop back down
    m.fill(21, 3, 34, 7)
    m.fill(21, 8, 34, 30, "G")
    m.ground(21, 34, 38)
    m.fill(21, 37, 34, 37, "^")
    m.ground(35, 55, 24)
    m.put(40, 23, "k")
    m.put(46, 23, "x")
    m.put(50, 23, "x")
    # C — the lift column: an upward field carries you to the upper ring
    m.fill(52, 6, 55, 23, "G")
    m.fill(48, 0, 62, 5)
    m.ground(56, 80, 9)
    m.put(60, 8, "C")
    m.put(66, 8, "d")
    m.put(74, 8, "o")
    # D — the shattered bridge: ricochet stones over a spike pit
    m.ground(81, 100, 30)
    m.fill(81, 29, 100, 29, "^")
    m.put(86, 7, "R")
    m.put(92, 9, "R")
    m.put(92, 8, "$", lore="core_1")
    m.put(97, 7, "R")
    m.ground(101, 120, 9)
    m.put(110, 8, "d")
    m.fill(116, 6, 118, 8)
    m.put(117, 5, "t")
    # E — the great inversion: walk the ceiling over the void; a cracked floor hides a record
    m.ground(121, 140, 20)
    m.fill(129, 20, 131, 20, "%")
    m.clear(127, 21, 133, 23)
    m.put(130, 23, "$", lore="core_3")
    m.put(124, 19, "C")
    m.fill(138, 0, 160, 5)
    m.fill(141, 6, 156, 25, "G")
    m.put(146, 6, "^")
    m.put(147, 6, "^")
    m.put(152, 6, "^")
    m.ground(141, 156, 32)
    m.fill(141, 31, 156, 31, "^")
    m.ground(157, 175, 20)
    m.fill(160, 13, 162, 13, "=")
    m.put(161, 12, "H")
    m.put(165, 19, "k")
    m.put(172, 19, "C")
    # F — the last approach: mites, a warden and a caster
    m.ground(176, 190, 22)
    m.put(181, 21, "x")
    m.put(185, 21, "t", delay=1.0)
    m.ground(191, 205, 24)
    m.fill(195, 18, 197, 18, "=")
    m.put(196, 17, "$", lore="core_2")
    m.put(199, 23, "d")
    m.put(202, 23, "C")
    # G — the Heart chamber (ceiling for the gravity flip), then the escape run to the surface
    m.fill(206, 0, 245, 9)
    m.ground(206, 258, 26)
    m.put(208, 25, "[")
    m.put(243, 25, "]")
    m.put(236, 25, "K", boss="heart", h=16)
    m.put(210, 25, "Z")
    m.put(247, 25, "C")
    m.ground(259, 264, 34)
    m.fill(259, 33, 264, 33, "^")
    m.ground(265, 275, 24)
    m.ground(276, 281, 34)
    m.fill(276, 33, 281, 33, "^")
    m.fill(277, 23, 278, 23, "~")
    m.ground(282, 299, 26)
    m.put(296, 25, "E", to=4, needs="heart")
    meta = {"id": "core", "style": "core", "music": "core", "boss_music": "boss_heart", "boss": "heart",
            "boss_reward": "", "objective": "Descend to the Heart of Gravity.",
            "objective_after": "Escape the collapsing Core!", "arrive_event": "core_arrive"}
    return m, meta, {"engine", "bounce", "parry", "dash", "slam", "recover", "overcharge"}, []


REGIONS = [("city", city), ("depths", depths), ("wilds", wilds), ("core", core)]


def main():
    want = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    failed = False
    for rid, fn in REGIONS:
        m, meta, ab, movers = fn()
        chk = Map(m.w, m.h)
        chk.g = [["." if c == "|" else c for c in row] for row in m.g]  # gates open via switches/events
        reach = check(chk, ab, movers=movers)
        if report(rid, m, reach):
            failed = True
        if want == rid:
            preview(m)
        write_gd(os.path.join(ROOT, "scripts", "data", f"region_{rid}.gd"), rid, meta, m)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
