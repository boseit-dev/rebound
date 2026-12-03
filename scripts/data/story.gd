class_name Story
## All narrative text: dialogue scenes, survivor conversations, memory shards and cinematics.
## Speakers: "kael", "echo", NPC ids, or "" for narration.

const SPEAKERS := {
	"kael": {"name": "Kael", "color": Color("e8643a")},
	"echo": {"name": "Echo", "color": Color("5ff0ff")},
	"mara": {"name": "Mara", "color": Color("d8b070")},
	"brann": {"name": "Brann", "color": Color("e09a50")},
	"tamsin": {"name": "Tamsin", "color": Color("86eab0")},
	"orrin": {"name": "Orrin's Echo", "color": Color("c8b0ff")},
	"": {"name": "", "color": Color("d8d0c0")},
}

const NPCS := {
	"mara": {"color": Color("8a6a4a"), "staff": true},
	"brann": {"color": Color("6a5040")},
	"tamsin": {"color": Color("4a6a5a"), "staff": true},
}

const OPENING := [
	{"shot": "golden", "text": "Aetherfall was built on a promise: nothing that rose would ever have to fall."},
	{"shot": "golden", "text": "At its centre beat the Heart of Gravity, holding a thousand islands above the endless storm."},
	{"shot": "heart", "text": "For three hundred years, the Heart held. Every year, the Ascendant Council asked it to hold a little higher."},
	{"shot": "sundering", "text": "Then, on the night of the Lantern Festival, it broke."},
	{"shot": "falling", "text": "The survivors call it the Sundering. Whole cities slid from the sky like lanterns cut loose."},
	{"shot": "kael", "text": "On a small island called Wren's Rest, a young explorer named Kael was looking up when the light went out."},
]

const SCENES := {
	"wake": [
		{"who": "kael", "text": "...Still here. Still breathing. Okay."},
		{"who": "kael", "text": "Wren's Rest is gone. The whole island just — tipped."},
		{"who": "kael", "text": "That tower. There was a light in it on the way down. If anyone's alive, they'd go toward the light."},
	],
	"tut_move": [{"who": "", "text": "Move with {move_left} / {move_right}. Jump with {jump} — hold it longer to jump higher."}],
	"tut_wall": [{"who": "", "text": "Press into a wall while falling to slide. Jump off it to climb."}],
	"tut_dash": [{"who": "", "text": "Press {dash} to dash. You can dash once in the air before landing."}],
	"tut_attack": [{"who": "", "text": "Attack with {attack}. Chain up to three strikes. Hold {up} or {down} in mid-air to aim. Hold the attack to charge a heavy blow."}],
	"engine": [
		{"who": "", "text": "A ring of metal, warm to the touch, hums at the centre of the ruined laboratory. It clamps around Kael's chest like it has been waiting."},
		{"who": "echo", "text": "Oh! Oh, you're real. You're a person. Hello, person!"},
		{"who": "kael", "text": "Who said that?"},
		{"who": "echo", "text": "Up here. Small, round, very handsome. I'm Echo. I look after the Rebound Engine. Which, ah — you're now wearing."},
		{"who": "kael", "text": "Get it off me."},
		{"who": "echo", "text": "It doesn't come off until it decides you're done falling. Orrin built it that way. He had a sense of humour about it."},
		{"who": "echo", "text": "Here's the trick: every impact has energy in it. The Engine catches it instead of letting it break you."},
		{"who": "echo", "text": "Land hard and jump right as you touch down. You'll bounce back higher. Try it."},
	],
	"tut_rebound": [{"who": "echo", "text": "Fall, then press {jump} the instant you land. A perfect rebound launches you higher and charges the Engine."}],
	"tut_bounce": [{"who": "echo", "text": "Each full ring on the Engine is a cell. Press {rebound} to spend one and launch — hold a direction to aim it."}],
	"first_enemy": [
		{"who": "echo", "text": "Careful. The scavengers came up from the undercity when the walls fell. They're frightened, mostly. And hungry."},
	],
	"mara_meet": [
		{"who": "mara", "text": "Stop right there — oh. A child. With a lantern bot. Of course."},
		{"who": "kael", "text": "I'm not a child. Are there others?"},
		{"who": "mara", "text": "A few dozen, down in the old bell-yard. The Sentinel won't let anyone past the First Gate. Not since the night."},
	],
	"parry_shrine": [
		{"who": "echo", "text": "The casters throw light that the Engine can catch. Parry just before it lands and you'll send it straight back."},
	],
	"sentinel_intro": [
		{"who": "echo", "text": "That's the Iron Sentinel. It used to open the First Gate for festival boats."},
		{"who": "echo", "text": "There's a Heart fragment wedged in its chest. That's what's driving it wild."},
		{"who": "kael", "text": "Then I'll take it back."},
	],
	"sentinel_down": [
		{"who": "echo", "text": "It's... stopping. Look — it's kneeling to the gate. Like it remembers."},
		{"who": "echo", "text": "The fragment. Take it. It's warm, isn't it? It's always been warm."},
		{"who": "kael", "text": "There are more of these?"},
		{"who": "echo", "text": "Four. One here, one in the foundries below, one in the forest, and the last at the Core where the Heart was."},
		{"who": "echo", "text": "Put them back together and the sky holds again. That's what Orrin said. Mostly said."},
	],
	"depths_arrive": [
		{"who": "kael", "text": "It's so hot down here."},
		{"who": "echo", "text": "The Iron Depths. The foundries that fed the Heart. Every anchor-chain that held an island was forged here."},
		{"who": "echo", "text": "Mind the presses. They don't know the shifts ended."},
	],
	"dash_shrine": [
		{"who": "echo", "text": "Resonant stone! The blue blocks. Dash into them and the Engine rebounds you — and gives your dash back."},
	],
	"brann_meet": [
		{"who": "brann", "text": "Ha! Someone climbed down instead of up. First sensible thing I've seen in a month."},
		{"who": "brann", "text": "Name's Brann. Ran Furnace Nine before the Titan woke up and started hammering anchors nobody needs."},
		{"who": "brann", "text": "You want to know a secret? We were told to forge them heavier every year. Pull the islands higher. Heavier chains, deeper anchors, bigger Heart."},
		{"who": "brann", "text": "Something that heavy doesn't hold forever. Everyone down here knew it. Nobody up there wanted to hear it."},
	],
	"slam_shrine": [
		{"who": "echo", "text": "This one's my favourite. Hold {down} and attack in mid-air to slam. The higher you fall, the harder you hit."},
		{"who": "echo", "text": "Slam the plates and the old machines will listen."},
	],
	"titan_intro": [
		{"who": "echo", "text": "The Forge Titan. It made every chain in Aetherfall."},
		{"who": "kael", "text": "It's still making them."},
		{"who": "echo", "text": "It doesn't know how to stop. Let's help it."},
	],
	"titan_down": [
		{"who": "echo", "text": "There. Fires out. The second fragment."},
		{"who": "kael", "text": "Echo... Brann said they knew. That the Heart was being pushed too hard."},
		{"who": "echo", "text": "...My memory's in pieces too, Kael. But yes. I think Orrin knew."},
	],
	"wilds_arrive": [
		{"who": "kael", "text": "Trees? This far down?"},
		{"who": "echo", "text": "The Lost Wilds. Islands that fell a long time ago — long before the Sundering. Look what grew on them."},
		{"who": "kael", "text": "They fell, and they... kept living."},
	],
	"tamsin_meet": [
		{"who": "tamsin", "text": "Shh. The Stag is walking tonight. Can you hear the bells in its antlers?"},
		{"who": "tamsin", "text": "I was a gardener on the Ascendant terraces. When I was too old to be useful they let my island sink. I thought it was the end."},
		{"who": "tamsin", "text": "It was the softest landing of my life. The forest caught me. It catches everything, if you let it."},
	],
	"recover_shrine": [
		{"who": "echo", "text": "Air Recovery. If you're falling and out of options, press {jump} again in the air. It costs a cell, and it only works once per fall."},
	],
	"stag_intro": [
		{"who": "echo", "text": "The Hollow Stag. The Wilds' oldest guardian. The fragment has wrapped around its heart."},
		{"who": "kael", "text": "I don't want to hurt it."},
		{"who": "echo", "text": "Then don't fight to win. Fight to set it free."},
	],
	"stag_down": [
		{"who": "", "text": "The violet light pours out of the Stag like water. It lowers its antlers to Kael — and a memory opens in Echo."},
		{"who": "orrin", "text": "Log, final. The Council has ordered the Heart raised another four hundred spans. I've told them it will shatter."},
		{"who": "orrin", "text": "They told me Aetherfall does not fall. So I built something for when it does. Something that bends instead of breaking."},
		{"who": "orrin", "text": "Echo, if you hear this: don't let them rebuild it the same way. A thing that can't fall can't get back up."},
		{"who": "kael", "text": "Echo...?"},
		{"who": "echo", "text": "I remember now. I remember everything. He made me to carry this choice. I'm sorry I forgot."},
	],
	"core_arrive": [
		{"who": "echo", "text": "The Gravity Core. Where the Heart used to be. Space is tearing here — up and down will trade places."},
		{"who": "kael", "text": "Whatever's waiting at the centre... it's still holding on, isn't it?"},
		{"who": "echo", "text": "With everything it has left."},
	],
	"heart_intro": [
		{"who": "orrin", "text": "HOLD. HOLD. NOTHING FALLS. NOTHING FALLS."},
		{"who": "echo", "text": "It's the Heart's last command, still running. It's trying to lift the whole world on a broken spine."},
		{"who": "kael", "text": "Then we'll let it rest."},
	],
	"escape": [
		{"who": "echo", "text": "The Core is collapsing — run, Kael! Run right and don't look back!"},
	],
	"choice": [
		{"who": "echo", "text": "Four fragments. Enough to rebuild the Heart exactly as it was. The islands would rise. The sky would be held again."},
		{"who": "echo", "text": "Or... the Rebound Engine can become the new heart. It won't hold the islands rigid. They'll drift, sink, rise again — like breathing."},
		{"who": "echo", "text": "But the Engine needs a mind to guide it. That would be me. I'd stay here. In the centre. For good."},
		{"who": "kael", "text": "Echo, no—"},
		{"who": "echo", "text": "It's what I was made for. But it's your choice. It always was."},
	],
	"ending_restore": [
		{"who": "", "text": "Kael sets the four fragments back into their cradle. The old Heart flares gold, and every island in Aetherfall lurches upward at once."},
		{"who": "", "text": "The cities are lifted. The survivors cheer. Echo spins happily on Kael's shoulder."},
		{"who": "", "text": "But late at night, if you press your ear to the stone, you can hear it: a thin, patient crack, waiting."},
		{"who": "echo", "text": "We'll keep watch, won't we? Together. And next time, we'll be ready to catch it."},
	],
	"ending_rebound": [
		{"who": "", "text": "Echo settles into the empty cradle. The Engine's ring unfolds around it, larger and larger, until it is the size of the sky."},
		{"who": "", "text": "The islands do not leap upward. They sigh, and sink, and slow, and rise again — a whole world learning to breathe."},
		{"who": "", "text": "Some islands settle into the soft forests below. Some ride the storm's warm currents. None of them will ever be held too tightly again."},
		{"who": "kael", "text": "Every time the islands rise, I'll know that's you."},
		{"who": "", "text": "And every time they rise, they rise a little stronger."},
	],
}

const ENDING_SHOTS := {
	"restore": ["restore_a", "restore_b"],
	"rebound": ["rebound_a", "rebound_b"],
}

const NPC_LINES := {
	"mara": [
		[{"who": "mara", "text": "The Sentinel's past the bell-yard. It hits the ground hard enough to crack stone. Don't stand where it lands."}],
		[{"who": "mara", "text": "I taught at the Academy. Forty years of telling children that Aetherfall would never fall. I don't know what to teach them now."},
			{"who": "kael", "text": "Maybe how to get back up."}, {"who": "mara", "text": "...Maybe."}],
	],
	"brann": [
		[{"who": "brann", "text": "The Titan overheats if it works too long. When the furnace opens, hit it where it's hot."}],
		[{"who": "brann", "text": "If you rebuild the Heart, build it lighter, eh? Promise me that much."}],
	],
	"tamsin": [
		[{"who": "tamsin", "text": "The Stag isn't cruel. It's in pain. Things in pain lash out. Be patient with it."}],
		[{"who": "tamsin", "text": "Do you know why the forest grows best on the islands that fell? Because the fall broke the stone open. Roots need cracks."}],
	],
}

const LORE := {
	"city_1": "Festival notice, Old Caelum: 'In honour of the Heart's Tricentennial, the Council raises the city forty spans. Aetherfall does not fall!'",
	"city_2": "A child's drawing: an island with a parachute. Written underneath, in careful letters: 'just in case'.",
	"city_3": "Bell-yard ledger. The last entry is a list of names, and a note: 'The Sentinel has closed the gate. It thinks it is protecting us.'",
	"depths_1": "Foundry order, stamped URGENT: 'Anchor weight to increase twelve percent. Questions about structural tolerance will be noted.'",
	"depths_2": "Scratched into a locker door: 'Nine years forging chains for islands I'll never be allowed to stand on.'",
	"depths_3": "Orrin's memo to the Council: 'The Heart is not a pillar. It is a muscle, and you are tearing it.' Stamped: REJECTED.",
	"wilds_1": "Carved into bark: 'Fell here in the 212th year. Broke my leg. Grew apples. Not so bad.'",
	"wilds_2": "A gardener's note: 'Plants that bend in the storm outlive the ones that stand straight. Wonder if that's true of cities.'",
	"wilds_3": "Orrin's sketchbook: an engine shaped like a ring, labelled 'REBOUND — to catch the fall instead of forbidding it'.",
	"core_1": "Council decree, cracked in half: 'The Heart shall hold. Doubt is treason.'",
	"core_2": "Orrin's last schematic. In the margin: 'Echo — I'm sorry to give you this choice. I trust you more than I trust them.'",
	"core_3": "Inscribed on the Heart's cradle, worn almost smooth: 'For everything that falls, and everyone who rises after.'",
}

const REGION_CARDS := [
	["The Fallen City", "Old Caelum"],
	["The Iron Depths", "Foundries of the Anchor"],
	["The Lost Wilds", "Where the Fallen Grew"],
	["The Gravity Core", "Heart of Aetherfall"],
]

const CREDITS := [
	["REBOUND", ""],
	["A game by Aarush", "Concept, direction and playtesting"],
	["Built with AI assistance", "Code, art scripts and audio scripts written with Claude (Anthropic)"],
	["Engine", "Godot Engine 4.7 — MIT licence, godotengine.org"],
	["Typefaces", "Fraunces by Undercase Type & Nunito by Vernon Adams — SIL Open Font License 1.1"],
	["Art", "Painted by the project's own scripts (tools/paint). No third-party art."],
	["Music & sound", "Synthesised by the project's own script (tools/gen_audio.py). No third-party samples."],
	["Thank you for playing", "When the world knocks you down, you rise stronger."],
]


## Fills {action} placeholders with the player's current key bindings.
static func fmt(s: String) -> String:
	var out := s
	for a in Game.ACTIONS.keys():
		out = out.replace("{%s}" % a, Game.key_name(a))
	return out
