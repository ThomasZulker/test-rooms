extends RefCounted
## THE PROLOGUE'S SCRIPT: every word the player hears or is told, in one place.
## ALL OF THIS IS A CLAUDE PROPOSAL (a draft for Tom to edit), written on
## Tom's canon and the names of the story bible v2. The lines the story bible
## fixes are marked FIXED: change those in the bible first.
##
## Voices:
##   LEDGER   the suit's bounty ledger. The hunter never speaks and is never
##            heard on the radio: the ledger is the only voice the hunter has.
##   OSS      Warden Oss, the handler. Sincere, by the book, knows nothing.
##   CADE     Brother Cade, the Finder. Two lines in the whole prologue.
##   READER   the Readers aboard the Palmer. One line.
##   SERE     Head Reader Sere, at the fire.
##   CIRCLE   the twelve of the Circle, as one voice.
##   KING     the One Who Answers. Two words, then four.
##
## Tips are the tutorial prompts in the box at the bottom of the visor. In
## them {fire} {jump} {lock} ... stand for a button and are filled in for the
## pad or the keyboard (KEYS below).

const OSS := "WARDEN OSS"
const CADE := "BROTHER CADE"
const READER := "READER"
const SERE := "HEAD READER SERE"
const CIRCLE := "THE CIRCLE"
const KING := "THE ONE WHO ANSWERS"

const COLORS := {
	OSS: Color(1.0, 0.78, 0.45), CADE: Color(0.95, 0.9, 0.8), READER: Color(1.0, 0.42, 0.34),
	SERE: Color(1.0, 0.95, 0.82), CIRCLE: Color(0.9, 0.5, 0.4), KING: Color(1.0, 0.36, 0.1),
}

## [pad, keyboard]
const KEYS := {
	"move": ["Left stick", "W A S D"], "fire": ["A", "Left mouse"], "jump": ["B", "Space"], "ball": ["Y", "C"],
	"missile": ["X", "Q"], "lock": ["LT", "Right mouse"], "aim": ["RT", "F"], "scan": ["D-pad left", "V"],
	"combat": ["D-pad up", "B"], "map": ["RB", "M"],
}

# ---------------------------------------------------------------- the ledger
## The contract as the suit shows it. The opening card types the first block;
## the later states replace the last lines. (Terms "alive", the sealed rider
## and the three status lines are FIXED by the story bible.)
const LEDGER_TITLE := "BOUNTY LEDGER"
const LEDGER_OPEN := [
	"CONTRACT 7781",
	"Client: the Order of the Plain Word.",
	"Handler: Warden Oss.",
	"Quarry: Brother Cade, a Finder of the Order. Absent without leave.",
	"Last known: Crusader troopship Palmer, in orbit. He has claimed sanctuary.",
	"Terms: alive.",
	"Rider: sealed.",
]
const LEDGER_TAKEN := [
	"CONTRACT 7781",
	"Quarry status: in Order custody.",
	"Contract: open.",
]
const LEDGER_GATE := [
	"CONTRACT 7781",
	"Handler's instruction: wait at the gate.",
	"Logged. Not accepted.",
]
const LEDGER_DEAD := [
	"CONTRACT 7781",
	"Quarry status: in Order custody.",
	"Contract: open.",
	"Contractor status: deceased.",
]

# ---------------------------------------------------------------- the radio
## Warden Oss. Each entry is said once, when its moment comes (director.gd).
const RADIO := {
	"bay_start": [
		"Contractor. Warden Oss, for the Order. I have your beacon aboard the Palmer.",
		"Our brother Cade is in her sanctuary and will not come out. He has shut the whole ship behind him.",
		"Bring him out to me alive. Alive. I wrote that word in myself.",
	],
	"bay_seals": [
		"Three seals on that hatch, and they are ours. Nobody told me. Break them.",
	],
	"nave_enter": [
		"Two thousand Crusaders are asleep in that nave. They are our allies and they have done nothing. Go quietly.",
	],
	"nave_power": [
		"Main bus. Good. The sanctuary bulkhead will still refuse you: that is his seal.",
		"The deck plans show a way round through the hold, port side.",
	],
	"hold_enter": [
		"The hold is ours by charter. Cleared material, for disposal. There is nothing in those crates you need to look at.",
	],
	"hold_trap": [
		"That lockdown came from the bridge. Contractor, I did not order that. I am asking who did.",
	],
	"hold_clear": [
		"Lockdown lifted. The bridge does not answer me. Go on.",
	],
	"crawl_enter": [
		"Conduit three. Too tight for a suit, the plans say. I am told yours has an answer to that.",
	],
	"breach_enter": [
		"That compartment is open to space. Who did that? The field is holding. Cross it.",
	],
	"chapel_after": [
		"Contractor? The Readers aboard report the Finder is in hand. That was your work to finish, not theirs.",
		"Wait. The Palmer's reactor is showing me something I do not understand. Go forward. Go now.",
	],
	"reactor_enter": [
		"Containment is being held open from inside the well. By what?",
	],
	"escape": [
		"Contractor! Containment is gone. The Palmer is coming apart on my board.",
		"Starboard spine, back to your ship. Run.",
	],
	"spine_window": [
		"The sleeper hold is away. I see it. It is falling north, toward the mountains, in one piece.",
		"They may live. Now you.",
	],
	"bay_escape": [
		"Your ship is still on its pad. Go.",
	],
	"orbit_1": [
		"I have you clear. The Palmer is gone. There is nothing left to mark.",
	],
	"orbit_2": [
		"Follow my beacon down to Whitewall. The Readers brought Cade in ahead of you.",
		"Wait at the gate, Contractor. I will come for you myself.",
	],
	"flue_enter": [
		"Contractor, the gate watch has not seen you. Where are you?",
	],
}

# ---------------------------------------------------------------- the sanctuary
## FIXED: the three spoken lines.
const CHAPEL := {
	"cade_1": [CADE, "It is you. Good."],
	"reader": [READER, "You opened every door for us."],
	"cade_2": [CADE, "Look at what they burn."],
}

# ---------------------------------------------------------------- the furnace sanctum
## The Circle is reporting. Sere gives the tally, the Circle answers, the fire
## rises at each figure. FIXED: "More." and "I know that work."
const RITUAL := [
	[SERE, "One hundred and six worlds made plain."],
	[CIRCLE, "Weight logged."],
	[SERE, "Forty crates from the hold of the Palmer. Lamps. Doors. Bells. Faces."],
	[CIRCLE, "Weight logged."],
	[SERE, "Two thousand sleepers, given to the fire of the sky."],
	[CIRCLE, "Weight logged."],
	[SERE, "And one Finder, who put his hand into your fire and took back what was given."],
]
const KING_MORE := "More."
const RITUAL_BELL := [
	[SERE, "You will have more. The Last Word is poured, and hung, and cooling."],
	[SERE, "It will be rung once, at Almagest, with the fleets of both our friends beneath it."],
	[CIRCLE, "Weight logged."],
]
const KING_KNOWS := "I know that work."

# ---------------------------------------------------------------- tips
const TIPS := {
	"bay_turn": "{move}: walk and turn. The hatch into the ship is behind you.",
	"bay_lock": "Hold {lock} to lock on. {fire}: fire. Three seals hold the hatch shut.",
	"bay_look": "Hold {aim} to look freely. The last seal is above the hatch.",
	"bay_scan": "{scan}: scan visor. Hold {lock} on a marker to read it. Red markers do something.",
	"bay_hatch": "{combat}: back to the combat visor. Shoot the hatch to open it.",
	"nave_dark": "The ship is on berth power. Scan the ward console on the dais.",
	"nave_port": "The port door at the crossing is open. {map}: map.",
	"hold_crates": "Supply canisters break under any weapon. The Order's white crates do not.",
	"hold_wave1": "Hold {lock} to lock on and keep moving. {jump} while strafing: dash.",
	"hold_wave2": "Hold {fire} to charge a shot. A charged shot pulls in what a foe drops.",
	"hold_wave3": "The sentry's plate turns the beam. {missile}: missile. The arms locker reloads you.",
	"hold_out": "Lockdown lifted. The forward door is open.",
	"crawl_ball": "{ball}: ball form. The conduit is too tight for a suit.",
	"crawl_bomb": "{fire} in ball form: ball bomb. The grate is bolted from the far side.",
	"crawl_jump": "Lay a bomb and ride the blast: a bomb jump clears the step.",
	"crawl_stand": "{ball}: stand up.",
	"breach_swing": "From the end of the catwalk: {jump}, then hold {lock} on the anchor. Let go to drop.",
	"breach_heat": "Superheated plasma. Thermal plating holds: walk through.",
	"reactor_boss": "Shoot the vents while they stand open. Missiles count for more. Arms locker: forward bay.",
	"spine_shutter": "The shutter is seized. {missile}: missile.",
	"spine_swing": "{jump} from the catwalk, then hold {lock} on the anchor.",
	"spine_jam": "{ball}: ball form. Under the jammed door.",
	"escape_run": "Get back to the hangar. Your ship is on its pad.",
	"flue_down": "The smoke in this flue goes down. Follow it.",
	"sanctum_watch": "{scan}: scan visor. Read what is done here.",
	"sanctum_fire": "{fire}: fire.",
	"wake_heavy": "The armour is heavy under water. {move}: walk.",
}

## Short lines on the visor (hud.message).
const NOTES := {
	"seal_lifted": "FINDER'S SEAL: LIFTED",
	"contain": "REACTOR CONTAINMENT LOST",
	"timer": "HULL BREAKUP",
	"lost": "THE PALMER BROKE UP",
	"stripped": "SUIT INTEGRITY: CRITICAL",
	"end": "END OF THE PROLOGUE",
}
## What the fire takes, in the order the suit reports it (power key, text).
const STRIPPED := [
	["grapple", "GRAPPLE LINE: LOST"],
	["missile", "MISSILE LAUNCHER: LOST"],
	["bomb", "BALL BOMBS: LOST"],
	["morph", "BALL FORM: LOST"],
	["varia", "THERMAL PLATING: LOST"],
]

static func keyed(text: String, pad: bool) -> String:
	var out := text
	for k: String in KEYS:
		out = out.replace("{" + k + "}", KEYS[k][0 if pad else 1])
	return out

static func tip(id: String, pad := true) -> String:
	return keyed(TIPS.get(id, ""), pad)

## The logbook's copy of the contract ("Bounty Ledger").
static func ledger_entry(lines: Array) -> Dictionary:
	return {"cat": "Bounty Ledger", "title": "Contract 7781", "text": "\n".join(PackedStringArray(lines.slice(1)))}
