extends RefCounted
## Shared facts, deliberately independent of discovery order and journal objectives.
const PREFIX := "story/cave_guardian/"
const MET := PREFIX + "met"
const REPELLED := PREFIX + "repelled"
const HINT := PREFIX + "hint"
const RECIPE := PREFIX + "recipe"
const SEDATED := PREFIX + "sedated"
const ENTERED := PREFIX + "entered"
const FERN := "dream_fern"
const DART := "sleep_dart"

static func has_fact(context: Node, fact: String) -> bool:
	var bag := context.get_node("/root/Inventory")
	return bool(bag.collected.get(fact, false))

static func remember(context: Node, fact: String) -> void:
	var bag := context.get_node("/root/Inventory")
	bag.collected[fact] = true
	var journal := context.get_node_or_null("/root/QuestManager")
	if journal:
		if fact == REPELLED: journal.start_guardian_search()
		journal.refresh_journal_ui()

static func passage_open(context: Node) -> bool:
	return has_fact(context, SEDATED) or guardian_home(context)

static func guardian_home(context: Node) -> bool:
	if has_fact(context, ENTERED): return true
	# Older saves only recorded progress inside the cave, not the crossing itself.
	var bag := context.get_node("/root/Inventory")
	var quests := context.get_node("/root/QuestManager")
	return bag.has_fireball_relic() or bag.collected.has("cave/first_echo") or bag.collected.has("cave/echo_chest_open") \
		or quests.is_objective_completed("echo_depths", "defeat_sentinels") \
		or quests.is_objective_completed("echo_depths", "retrieve_echo") or quests.is_quest_completed("echo_depths")

static func journal_note(context: Node) -> String:
	var loc := context.get_node("/root/Localization")
	if guardian_home(context): return loc.t("cave_access.home")
	if not has_fact(context, MET): return ""
	if passage_open(context):
		var guardian := context.get_tree().get_first_node_in_group("cave_guardian")
		if guardian and guardian.state != "sleeping": return loc.t("cave_access.drowsy")
		return loc.t("cave_access.sleeping")
	var note: String = loc.t("cave_access.blocking")
	if has_fact(context, REPELLED): note += loc.t("cave_access.repelled")
	if has_fact(context, HINT): note += loc.t("cave_access.hint")
	return note
