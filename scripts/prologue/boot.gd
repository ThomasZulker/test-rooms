extends RefCounted
## How a new game starts (the engine's title menu asks this file):
##   Game.boot = load("res://scripts/prologue/boot.gd").boot()
## TOM'S CANON: the hunter starts with the beam, ball form, missiles, the
## grapple line, ball bombs, thermal plating and the scan visor, and after the
## loss keeps only the beam and the scan visor.
## The game starts in the orbit set (the opening shot of the ship from
## outside); the director moves the player to the hangar when that is over.
## CLAUDE PROPOSAL: the charged shot counts as part of the beam (the world
## design has no separate pick-up for it), so it is on from the start and
## stays. The other beams, the ball boost and the second jump are later gifts.
const P := preload("res://scripts/prologue/pro_rooms.gd")

const KIT := {
	"pulse": true, "charge": true, "scan": true,
	"missile": true, "morph": true, "bomb": true, "grapple": true, "varia": true,
	"arc": false, "frost": false, "ember": false, "boost": false, "deep": false, "double_jump": false,
}
## What is left after the blast at the end.
const KEPT := ["pulse", "charge", "scan"]

static func boot() -> Dictionary:
	return {"room": "pro_orbit", "pos": P.pt("pro_orbit", "orbit_park"), "yaw": 0.0, "powers": KIT.duplicate(),
		"director": "res://scripts/prologue/director.gd"}
