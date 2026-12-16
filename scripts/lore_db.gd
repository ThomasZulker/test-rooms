class_name LoreDB
## Every written lore entry in the game, by id. Scannable objects carry a
## lore_id; scanning one adds the entry to the logbook. PLACEHOLDER TEXT until
## the story bible's lore is written in.
## Categories show in the logbook in this order.

const CATEGORIES := ["Pre-Flood Journals", "Iconoclast Logs", "Martyrs", "Creatures", "Research"]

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
	"martyr_1": {"cat": "Martyrs", "title": "Tomb of the First Watcher",
		"text": "[PLACEHOLDER] Here rests one who stayed behind to keep watch over the gift, and gave their life rather than surrender it."},
	"defaced_icon_1": {"cat": "Research", "title": "Defaced Icon",
		"text": "[PLACEHOLDER] An icon scraped from its board. Soot and tool marks. Whoever did this was thorough, and not in a hurry."},
}

static func has(id: String) -> bool:
	return ENTRIES.has(id)

static func entry(id: String) -> Dictionary:
	return ENTRIES.get(id, {})
