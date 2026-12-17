class_name LoreDB
## Every written lore entry in the game, by id. Scannable objects carry a
## lore_id; scanning one adds the entry to the logbook. PLACEHOLDER TEXT until
## the story bible's lore is written in.
## Categories show in the logbook in this order.

const CATEGORIES := ["Bounty Ledger", "Pre-Flood Journals", "Iconoclast Logs", "Crusader Records", "Martyrs", "Creatures", "Research"]

const ENTRIES := {
	"journal_believer_1": {"cat": "Pre-Flood Journals", "title": "Journal: The Lamp-Keeper",
		"text": "[PLACEHOLDER] A believer's entry. The rains have not come yet, but we are told to make ready. My neighbours laugh at the vessel in our yard."},
	"journal_naysayer_1": {"cat": "Pre-Flood Journals", "title": "Journal: The Magistrate",
		"text": "[PLACEHOLDER] A sceptic's entry. Another preacher of doom at the city gate. The furnaces of the high temple burn day and night, and the city has never been richer."},
	"journal_ignorant_1": {"cat": "Pre-Flood Journals", "title": "Journal: The Merchant",
		"text": "[PLACEHOLDER] An indifferent entry. Prices are up, the festival is next week, and someone has been building a boat in the desert. Strange times."},
	"icon_log_1": {"cat": "Iconoclast Logs", "title": "Order Log: Cleansing of the Lower Ruins",
		"text": "[PLACEHOLDER] Pious in tone. Images removed and given to the fire, as we were commanded. The brothers sang as they worked."},
	"icon_log_2": {"cat": "Iconoclast Logs", "title": "Order Log: Furnace Quotas",
		"text": "[PLACEHOLDER] The Hierarch asks for more, always more. Brother Caddoc questions why the furnaces must never go out."},
	# Prologue ship (Claude drafts, for Tom to edit).
	"crusader_manifest": {"cat": "Crusader Records", "title": "Cargo Manifest: Hold Two",
		"text": "[DRAFT] Live specimens, six cages, bound for the Crusader research station. Handling note: keep the cages locked and the lights low. Amended in a chaplain's hand: cages to be inspected by the Order before departure."},
	"crusader_log_1": {"cat": "Crusader Records", "title": "Captain's Log: The Refugee",
		"text": "[DRAFT] A brother of the Order came aboard at the last supply stop and asked for sanctuary. He says he has something the High Command must hear, and that he will say it to no one else. Our chaplains want him handed over. I have told them he stays in my custody until we reach port."},
	"icon_orders_1": {"cat": "Iconoclast Logs", "title": "Sealed Orders: Ship's Chaplains",
		"text": "[DRAFT] Brother Caddoc must not reach port. A hunter has been engaged to bring him back to us quietly. If the hunter fails, the vessel is to be given to the fire with everyone aboard, and the loss laid at the door of our common enemy. The Hierarch thanks you for your faithfulness."},
	"martyr_1": {"cat": "Martyrs", "title": "Tomb of the First Watcher",
		"text": "[PLACEHOLDER] Here rests one who stayed behind to keep watch over the gift, and gave their life rather than surrender it."},
	"defaced_icon_1": {"cat": "Research", "title": "Defaced Icon",
		"text": "[PLACEHOLDER] An icon scraped from its board. Soot and tool marks. Whoever did this was thorough, and not in a hurry."},
}

## The prologue's entries live with the prologue (scripts/prologue/lore.gd).
const ProLore := preload("res://scripts/prologue/lore.gd")

static func has(id: String) -> bool:
	return ENTRIES.has(id) or ProLore.ENTRIES.has(id)

static func entry(id: String) -> Dictionary:
	return ENTRIES.get(id, ProLore.ENTRIES.get(id, {}))
