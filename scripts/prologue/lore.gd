extends RefCounted
## Every scan text of the prologue that goes in the logbook, by id.
## ALL OF THIS IS A CLAUDE PROPOSAL (draft for Tom to edit), written on Tom's
## canon and the story bible v2 names: the Order of the Plain Word (others say
## "Iconoclasts"), its Readers, Brother Cade the Finder, Warden Oss, First
## Reader Sere, the Crusader troopship Palmer, the Lit Door, the Last Word.
## The Hunter never speaks: the only voice the Hunter has is the suit's bounty
## ledger (category "Bounty Ledger", written by scripts/prologue/director.gd).
## LoreDB (scripts/lore_db.gd) reads this table too.

const ENTRIES := {
	# ---- the hangar ----
	"hunter_lamp": {"cat": "Research", "title": "Clay Lamp",
		"text": "Lamp, fired clay. Reservoir: empty. Flame: present. Kept on a shelf inside the gunship's hatch and registered to this vessel for four generations as: heirloom, do not stow. No one in the family remembers why it is kept lit. The visor has never been pointed at it before."},
	"palmer_helm": {"cat": "Crusader Records", "title": "Watch Officer's Helm",
		"text": "Crusader deck helm, left on the watch dais. The post was not abandoned in a hurry: the chin strap is buckled and the helm is set down square. Last order on its recorder: all watch crew to the bridge deck for the Reading, by request of the ship's chaplains."},
	"palmer_bay_log": {"cat": "Crusader Records", "title": "Bay Log: Troopship Palmer",
		"text": "Day 41 out. Took aboard one courier of the Order of the Plain Word, eleven Readers, and forty sealed crates for the reliquary hold. Day 44. One brother of the Order came across from the planet alone, in a lighter with a burned-out drive, and asked for sanctuary. Day 44, later. The Readers have asked that the bay hatch stay shut until their brother is 'counselled'. Day 45. One bounty vessel cleared to dock, on the Order's contract."},
	"order_courier": {"cat": "Iconoclast Logs", "title": "Courier of the Order",
		"text": "Fast courier, black iron, no name, no number, no emblem. The Order holds that nothing made by hands deserves a mark. Drive warm. Flight plan filed for one hour from now, with one more passenger than it arrived with."},
	# ---- the nave ----
	"sleeper_pod": {"cat": "Crusader Records", "title": "Sleeper Berth 0417",
		"text": "Crusader line infantry, cold sleep, day 45 of 60. Vital signs steady. One of two thousand in this nave. Personal effects inspected by the ward chaplain. Removed: one painted wooden token, palm-sized, 'an image'. The soldier was not woken to be told."},
	"painted_door": {"cat": "Research", "title": "The Lit Door, Painted Out",
		"text": "The Crusader emblem: a tall plain doorway with one small flame set in its lintel. This one has been painted over in white, recently and carefully. Half the emblems aboard have been. The work order is signed by the ship's chaplains: 'so that soldiers salute the cause and not a picture'."},
	"nave_ward_log": {"cat": "Crusader Records", "title": "Ward Master's Log",
		"text": "Someone has put the ship in lockdown from the sanctuary, with a Finder's seal I did not know existed. Main bus is down to berth power. The Readers are furious and will not say why. They tried the sanctuary bulkhead and it would not have them. I have been told to join the watch on the bridge deck for a Reading. I am leaving the ward console standing by: one look from any authorised visor will bring the bus back."},
	"nave_bulkhead": {"cat": "Research", "title": "Sanctuary Bulkhead",
		"text": "Blast bulkhead between the nave and the sanctuary, shut. Lockdown set from the far side under a Finder's seal of the Order. Petitions to open, last eleven hours: fourteen, all from the ship's chaplains, all refused. It does not open from this side. There will be a service way around."},
	"captain_log": {"cat": "Crusader Records", "title": "Captain's Log: The Guest",
		"text": "The brother who came aboard says his name is Cade and that he is a Finder: one of those who find the old shrines so the Order can clear them. He says he has seen where the cleared things go, and he will tell it only to High Command. He is frightened of the Readers and not of me. I gave him the sanctuary. He will not say it over a transmitter, and I think he is right not to. So I will carry him to High Command myself, asleep with the regiment."},
	"pocket_icon": {"cat": "Research", "title": "Soldier's Locker",
		"text": "Standard berth locker, inspected and resealed by the ward chaplain. Behind the lining, missed: a square of painted wood wrapped in a sock. Lamp-black and gilt. The wrapping is worn thin where a thumb has rubbed it. The visor declines to log it as contraband."},
	# ---- the hold ----
	"hold_manifest": {"cat": "Crusader Records", "title": "Manifest: Reliquary Hold",
		"text": "Forty crates, property of the Order of the Plain Word, sealed at origin. Contents declared as: cleared material, for disposal. Inspection waived at the Order's request. Entry for each crate, in a Reader's hand: WEIGHT LOGGED, and a figure. Carrier for three earlier lots of the same: one licensed bounty vessel, paid in full, no questions logged."},
	"reliquary_crate": {"cat": "Iconoclast Logs", "title": "Sealed Crate of the Order",
		"text": "White crate under an Order seal. Stencilled on every side: WEIGHT LOGGED. The tag gives a figure and nothing else. The Order teaches that nothing made by hands is holy, and so it never writes down what it takes: only how much there was. Through the vent slots: lamp oil, beeswax, old wood."},
	"hold_open_crate": {"cat": "Research", "title": "Opened Crate",
		"text": "Order seal broken from outside, by hand, without tools. The packing inside is cut-up vestments. One fitted space is empty: something flat, the size of a roof tile, lifted out carefully. Residue on the lid: ash, gilt, and skin. Whoever opened this burned his hand doing it, or had burned it already."},
	"hold_fauna": {"cat": "Crusader Records", "title": "Handler's Note",
		"text": "Pests in hold two. They came up in the white crates and they eat ash, of which those crates are full. Requested fumigation. Refused by the chaplains: the crates are not to be opened, gassed, moved or looked at. Sentry guns set to standby as a compromise."},
	# ---- the undercroft ----
	"crawl_note": {"cat": "Crusader Records", "title": "Maintenance Tag",
		"text": "Undercroft conduit 3, between hold two and the port compartments. Too tight for a suit. Crew crawl it on their bellies. Grates are bolted from the far side to keep the pests out of the berths: knock them out and rebolt after. Mind the step where the conduit climbs the frame."},
	"crawl_niche": {"cat": "Research", "title": "Hidden Niche",
		"text": "A cable locker, emptied and swept. On its back wall, one small painted board on a nail: a doorway of light standing in dark water. Under it a tallow stub in a jar lid, and a pinch of incense resin on a bolt head. The candle has been lit often and never for long. Somebody on the watch crew comes here to be unobserved."},
	# ---- the wound ----
	"breach_charge": {"cat": "Iconoclast Logs", "title": "Breaching Frame",
		"text": "Shaped-charge frame of the Order's make, spent. It was set against the pressure hull from inside this compartment eleven hours ago, to cut a way around the sanctuary lockdown. It opened the compartment to space instead. Two censer engines and one Reader went out with the air. The emergency field has held since."},
	"breach_view": {"cat": "Research", "title": "The Planet Below",
		"text": "One crater basin the width of a continent, ringed by mountains, with a sea in the middle of it that is far too round. Deserts, green on the terraces, white on the heights. No lights on the night side except one: a single steady glow on an island in the centre of the sea. Every transmitter down there has been silent for as long as records go back."},
	# ---- the sanctuary ----
	"chapel_stripped": {"cat": "Research", "title": "Empty Niches",
		"text": "The Palmer's sanctuary. Twelve niches in the wall, each with a shelf, a lamp bracket and a cleaner patch of steel where something hung. The Readers cleared them on day 41. The lamp brackets were left: a lamp, they say, is only a lamp."},
	"reader_orders": {"cat": "Iconoclast Logs", "title": "Sealed Orders: Readers Aboard",
		"text": "Read, then unread. The Finder Cade has taken what was not his from the fire and has run to the soldiers. He must not speak at their High Command. A hunter has been hired through Warden Oss, who knows nothing, to open what Cade has shut. When Cade is in hand, bring him down to the Head Reader. Leave the Palmer no log, no wake and no witness. The loss will be laid at the door of the Zenith Courts. The Voice has said it."},
	"cade_testimony": {"cat": "Crusader Records", "title": "Recording: For High Command",
		"text": "My name is Cade. I was a Finder of the Order of the Plain Word. I found the old shrines of this world so that they could be cleared, and I was good at it. I believed we burned those things because they were nothing. I have now stood at the place where they are burned. It is not a kiln. Something is fed there, and it is growing, and the Head Reader speaks to it and it [recording ends: lockdown]"},
	"brand_tablet": {"cat": "Research", "title": "Burned Tablet",
		"text": "Half of a fired clay tablet, palm-wide, pulled out of a furnace by hand: the glaze has run and there is skin fused to one edge. What survives of the painting: a small flame, and around it water that the flame has not put out. He has set one candle in front of it. The visor finds no heat in the tablet and no reason it should feel warm."},
	"cade": {"cat": "Bounty Ledger", "title": "Quarry: Brother Cade",
		"text": "Finder of the Order of the Plain Word. Unarmed. Right hand bound in cloth, burned through, days old and untreated. Heart rate: slow. He is not hiding and he has not tried to run. He is looking at the armour as if he has seen it somewhere before."},
	# ---- the crossing ----
	"reactor_core": {"cat": "Crusader Records", "title": "Reactor Watch",
		"text": "The Crossing: main reactor well, where the Palmer's four frames meet. Containment is being held open from inside the well by a machine that is not on the ship's books. Sleeper hold separation charges: armed, and waiting on a stable bus that the machine will not allow."},
	"thurible": {"cat": "Iconoclast Logs", "title": "The Thurible",
		"text": "War censer of the Order, the size of a gunship, hung on the reactor's own lifting chains. The Order's Readers swing small censers to cleanse a room. This one cleanses ships. Its bronze shell turns beam fire. It breathes through three vents, and they open when it does."},
	# ---- the spine ----
	"spine_evac": {"cat": "Crusader Records", "title": "Bridge Channel",
		"text": "Automatic. Reactor containment lost. All hands to the sleeper hold or the boats. Bridge deck: no response. Bridge deck: no response. Sleeper hold: separation in progress. Bridge deck: door sealed from outside by ship's chaplains."},
	"spine_window": {"cat": "Research", "title": "Starboard Port",
		"text": "The planet fills the port. The hull is already glowing along the keel. A second, smaller fire is falling ahead of the ship and to the north, steady and unbroken, toward the mountains: the sleeper hold, away clean."},
	# ---- Whitewall ----
	"flue_whitewall": {"cat": "Research", "title": "Whitewall",
		"text": "The Order's citadel: a white fortress on a drowned temple mount, alone in the middle of the round sea. The white is limewash over much older stone. Every carved face on the old walls has been chiselled flat, and the chisel marks have been painted over too."},
	"flue_feed": {"cat": "Iconoclast Logs", "title": "Furnace Feed",
		"text": "A chute into the fire, fed from a hopper by Hearers who do not look at what they shovel. In the hopper: painted boards, carved panels, lamp stands, a child's clay whistle, bone caskets, forty white crates' worth and more. The tally slate beside it has one column. It says: weight."},
	"flue_cast": {"cat": "Iconoclast Logs", "title": "Founder's Slate",
		"text": "Casting record for 'the Last Word'. Metal: lamp bronze, door bronze, bell bronze, chalice silver, from one hundred and six cleared worlds. Melted together so that none of it can be told apart. Poured in one piece in the shaft where it hangs. Head Reader's note: it is to be rung once, at Almagest, with the fleets of both our friends beneath it."},
	"last_word": {"cat": "Research", "title": "The Last Word",
		"text": "A bell. It is the height of a cathedral tower and it hangs mouth-down in the furnace shaft, above the fire. There is no clapper and no rope. The visor cannot find its resonant frequency: every figure it tries, the bell is lower. Nothing this size is built to be heard. It is built to be felt, once, by a whole world."},
	"sanctum_circle": {"cat": "Iconoclast Logs", "title": "The Circle",
		"text": "Twelve Readers of the inner circle, unarmed, standing where an older floor has twelve worn places for standing. They are not praying. They are reporting: tallies, worlds, weights. The fire in the pit rises at each figure, the way a thing leans toward its food."},
	"sere": {"cat": "Iconoclast Logs", "title": "Head Reader Sere",
		"text": "Head of the Order of the Plain Word on this world. An old man with a clear voice who has preached for forty years that no made thing can hold anything holy. He is speaking to the fire, by name, and waiting for its answer. He does not look afraid. He looks like a man who has been proved right."},
	"sanctum_fire": {"cat": "Research", "title": "The Fire in the Pit",
		"text": "No fuel reading. No oxygen draw. Temperature: the visor returns a number, then withdraws it. There is a shape in the smoke that holds still when the smoke moves. It is not finished. It is being built, out of what is burned here, by something that has no body yet and badly wants one."},
	# ---- the sea bed (stand-in for the world design's Spillway Foot) ----
	"seabed_lamp": {"cat": "Research", "title": "Clay Lamp, Under Water",
		"text": "Lamp, fired clay, standing on a flat stone on the sea bed. Reservoir: empty. Flame: present. The visor checks the depth twice and the flame once more. It is the same make as the one on the shelf inside the gunship's hatch. The stone under it has been swept clear of sand, and not long ago."},
}
