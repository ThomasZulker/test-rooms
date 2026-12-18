extends RefCounted
## The prologue's logbook entries, by id (v3, after Tom's playtest of v29).
## ALL OF THIS IS A CLAUDE PROPOSAL for Tom to edit.
##
## TOM'S RULES (2026-12-18): one logbook, a FEW entries, and each one moves
## the story on. An entry never describes the room it is found in, never
## teaches a control, and nobody speaks to the player. The faction names are
## loose placeholders: this is a war between armies in space, so the entries
## are written by a ship's crew, not by a church.
##
## The story the four ship entries tell, in the order the player meets them:
## the transport was carrying forty sealed crates, its escort left it, it was
## boarded, only the crates were taken, and a machine was left in the reactor.
## The crew took the boarders for the enemy. What the player learns later on
## the planet (Tom's canon: the crates are icons, the "allies" took them and
## blamed the enemy) is seeded here only by facts that do not add up: the
## escort that left, the door codes, the fresh paint.
## LoreDB (scripts/lore_db.gd) reads this table too.

const ENTRIES := {
	# ---- hangar (optional) ----
	"gunship": {"cat": "Research", "title": "Gunship",
		"text": "Your ship. Hull sound, drive warm, hatch sealed. It will wait."},
	# ---- cryo deck ----
	"log_watch": {"cat": "Crusader Records", "title": "Watch Log: Day 44",
		"text": "Transport Palmer, holding orbit. Forty sealed crates aboard, lifted off the border worlds ahead of the fighting. Our escort broke off at the last jump and told us to wait here for the handover. Nobody has told us who we are handing over to."},
	# ---- cargo hold ----
	"log_cargo": {"cat": "Crusader Records", "title": "Cargo Log: Hold Two",
		"text": "Boarders in the hold. They walked past the munitions and the fuel. They are taking the crates, all forty, and nothing else. They knew which hold, and they had our door codes."},
	# ---- hull breach ----
	"log_damage": {"cat": "Crusader Records", "title": "Damage Report: Frame Nine",
		"text": "A cutter clamped on at frame nine and burned through the hull in under a minute. Their machines came in first and their crews after. Enemy markings on the cutter, in fresh paint. The escort has not answered since."},
	# ---- armory ----
	"log_last": {"cat": "Crusader Records", "title": "Last Entry",
		"text": "Six of us left. They have what they came for and they are gone. They left a machine in the reactor and it is draining the core. I have lit the beacon. Whoever answers: kill it, then run. The ship will not hold once it lets go."},
	# ---- the sea bed (stand-in for the world design's waking place) ----
	"seabed_lamp": {"cat": "Research", "title": "Clay Lamp, Under Water",
		"text": "A lamp of fired clay on a flat stone on the sea bed. Reservoir: empty. Flame: present. The visor checks the depth twice, and the flame once more."},
}

## What the scan lens says about the things that fight back (not story:
## these go under Creatures).
const FOES := {
	"mite": ["HULL MITE", "Scavenger that rides in on wreckage and eats scorched metal. It charges anything that moves. Any beam will do."],
	"drone": ["PICKET DRONE", "A boarders' machine, left on guard. It flies one circuit and rams whatever enters it. Three beam hits break it."],
	"sentry": ["DECK SENTRY", "The ship's own gun, rewired by the boarders. Its armour turns beam fire. Missiles break it."],
	"boss": ["CORE LEECH", "Siege machine clamped into the reactor well, draining the core. The armour turns everything. The eye does not."],
}
