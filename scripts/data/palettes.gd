class_name Palettes
## Colour identities for each biome. Gameplay-critical colours (hazards, ricochet stone,
## bounce pads, parryable shots) are paired with distinct shapes so nothing relies on colour alone.

const SETS := {
	"city": {
		"sky": [Color("1f2a55"), Color("6a5a8c"), Color("e89a6a"), Color("f7d39a")],
		"far": Color("7d7aa6"), "mid": Color("54557f"), "near": Color("3a3b5e"),
		"rock": Color("9a8672"), "rock_dark": Color("4a3d3a"), "edge": Color("c9b394"),
		"top": Color("5e9e4f"), "top_light": Color("a8dc72"), "flower": Color("ffd38a"),
		"oneway": Color("8b6a4a"), "accent": Color("6ff3e0"), "hazard": Color("e8e2d4"),
		"fog": Color(1.0, 0.85, 0.7, 0.10), "modulate": Color(1, 1, 1), "mote": Color(1.0, 0.9, 0.6, 0.6),
	},
	"depths": {
		"sky": [Color("0c0808"), Color("1d1110"), Color("3d1d10"), Color("6a2e12")],
		"far": Color("2f201c"), "mid": Color("3d2a22"), "near": Color("4b3328"),
		"rock": Color("6b5e5a"), "rock_dark": Color("2a2326"), "edge": Color("a59a92"),
		"top": Color("9a6236"), "top_light": Color("e3a45a"), "flower": Color("ffcf4a"),
		"oneway": Color("77706a"), "accent": Color("ffb04a"), "hazard": Color("d8d2c8"),
		"fog": Color(1.0, 0.45, 0.2, 0.10), "modulate": Color(0.66, 0.6, 0.6), "mote": Color(1.0, 0.6, 0.25, 0.8),
	},
	"wilds": {
		"sky": [Color("060b1f"), Color("0f1d40"), Color("1e3a63"), Color("2f5a7a")],
		"far": Color("1c2f4c"), "mid": Color("16263d"), "near": Color("101c2e"),
		"rock": Color("566761"), "rock_dark": Color("1f2a2c"), "edge": Color("8fa89c"),
		"top": Color("3f8a62"), "top_light": Color("86eab0"), "flower": Color("c79bff"),
		"oneway": Color("6a5440"), "accent": Color("8af4ff"), "hazard": Color("d9e8dc"),
		"fog": Color(0.6, 0.8, 1.0, 0.08), "modulate": Color(0.62, 0.7, 0.88), "mote": Color(0.6, 1.0, 0.85, 0.8),
	},
	"core": {
		"sky": [Color("07040f"), Color("170c2c"), Color("341a5a"), Color("5b2a78")],
		"far": Color("2a1a4a"), "mid": Color("221540"), "near": Color("1a0f33"),
		"rock": Color("4a4570"), "rock_dark": Color("1c1933"), "edge": Color("9d94d6"),
		"top": Color("7f6cf0"), "top_light": Color("d8ccff"), "flower": Color("ff8af0"),
		"oneway": Color("6a62a8"), "accent": Color("ff7af0"), "hazard": Color("f0e8ff"),
		"fog": Color(0.8, 0.5, 1.0, 0.08), "modulate": Color(0.7, 0.64, 0.84), "mote": Color(1.0, 0.6, 1.0, 0.8),
	},
}

const ENERGY := Color("5ff0ff")
const ENERGY_HOT := Color("e6fdff")
const OVERCHARGE := Color("ffe08a")
const DANGER := Color("ff5a4a")
const PARRYABLE := Color("ff9cf2") # parryable shots are also drawn with a ring + bright core
const SCARF := Color("e8643a")
