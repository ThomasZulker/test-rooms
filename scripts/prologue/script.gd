extends RefCounted
## THE PROLOGUE'S WORDS, all of them, in one place (v3, after Tom's playtest
## of v29). ALL OF THIS IS A CLAUDE PROPOSAL for Tom to edit.
##
## TOM'S RULES for this text (2026-12-18):
##  * Nobody talks to the player. No radio, no unseen voice, no dialogue box,
##    no narration. Scenes are silent.
##  * The tutorial is short prompts on the screen and nothing else: one line,
##    one idea, the button first ("Press Y for ball form"). A prompt never
##    hints at a puzzle in story words. The game SHOWS the thing (it lights
##    up, the camera looks at it) and the prompt names the button.
##  * The story is in the logbook entries (scripts/prologue/lore.gd), a few of
##    them, and never in a prompt.
##
## In a prompt {fire} {jump} {lock} ... stand for a button and are filled in
## for the pad or the keyboard (KEYS).

## [pad, keyboard]
const KEYS := {
	"move": ["Left stick", "W A S D"], "fire": ["A", "Left mouse"], "jump": ["B", "Space"], "ball": ["Y", "C"],
	"missile": ["X", "Q"], "lock": ["LT", "Right mouse"], "aim": ["RT", "F"], "scan": ["D-pad left", "V"],
	"combat": ["D-pad up", "B"], "map": ["RB", "M"],
}

# ---------------------------------------------------------------- prompts
## One at a time, in the box at the bottom of the visor (hud.tip). Each goes
## away the moment the player has done the thing (director.gd, _want_tip).
const TIPS := {
	# hangar: move, scan mode, scan, lock on and fire
	"bay_move": "{move}: move",
	"bay_scan_mode": "Press {scan} for scan mode",
	"bay_scan": "Hold {lock} on the terminal to scan it",
	"bay_locks": "Hold {lock} to target a lock. Press {fire} to fire",
	# cryo deck: the same two again, then a door
	"scan_mode": "Press {scan} for scan mode",
	"scan_hold": "Hold {lock} to scan",
	"door": "Fire at a door to open it",
	# cargo hold
	"charge": "Hold {fire} to charge a shot. Let go to fire",
	# crawlway
	"ball": "Press {ball} for ball form",
	"bomb": "Press {fire} to lay a bomb",
	"stand": "Press {ball} to stand up",
	# hull breach
	# (engine v31: the line fires the moment the lock takes the anchor, from
	# where you stand. No jump and no stepping off.)
	"grapple": "Hold {lock} on the anchor to swing",
	"grapple_drop": "Let go of {lock} to jump off",
	# armory
	"missile": "Press {missile} to fire a missile",
	"restock": "Step into the light for missiles",
	"save": "Step into the light to save",
	# the way out (only after standing stuck at the shutter with none left)
	"locker": "Walk up to the locker for missiles",
}

## Short lines on the visor: the suit's own status readouts, never a voice.
const NOTES := {
	"timer": "HULL BREAKUP",
	"lost": "HULL LOST",
	"stripped": "SUIT DAMAGE",
	"end": "END OF THE PROLOGUE",
}
## What the blast takes, in the order the suit reports it (power key, text).
## Tom, 2026-12-18: like Prime's "Varia Suit lost". The game never explains
## what each thing was. You see that you have lost it, and that is all.
const STRIPPED := [
	["grapple", "GRAPPLE LINE LOST"],
	["missile", "MISSILE LAUNCHER LOST"],
	["bomb", "BALL BOMBS LOST"],
	["morph", "BALL FORM LOST"],
	["varia", "THERMAL PLATING LOST"],
]

static func keyed(text: String, pad: bool) -> String:
	var out := text
	for k: String in KEYS:
		out = out.replace("{" + k + "}", KEYS[k][0 if pad else 1])
	return out

static func tip(id: String, pad := true) -> String:
	return keyed(TIPS.get(id, ""), pad)
