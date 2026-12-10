extends SceneTree
## Headless verification of FR/EN translation completeness, live UI switching, and persistence.

const Data = preload("res://scripts/translations_data.gd")

func _initialize() -> void:
	run.call_deferred()

func _extract_specifiers(text: String) -> Array[String]:
	var specs: Array[String] = []
	var rx := RegEx.new()
	rx.compile("%(?:[0-9\\.]*[sdif])")
	for m in rx.search_all(text):
		specs.append(m.get_string())
	return specs

func run() -> void:
	print("=== LOCALIZATION TEST SUITE ===")
	var loc = root.get_node("Localization")
	var pause_menu = root.get_node("PauseMenu")
	var inv = root.get_node("Inventory")
	var qm = root.get_node("QuestManager")
	var dm = root.get_node("DialogueManager")
	var save_mgr = root.get_node("SaveManager")
	assert(loc != null, "Localization autoload must exist")

	var original_lang: String = loc.get_language()

	# 1. Verify FR and EN catalogs have identical keys, non-empty values, and matching format specifiers
	var fr: Dictionary = Data.TRANSLATIONS["fr"]
	var en: Dictionary = Data.TRANSLATIONS["en"]
	assert(fr.size() > 150, "FR table should have full game coverage")
	for k in fr.keys():
		assert(en.has(k), "Missing EN translation for key: %s" % k)
		assert(not str(fr[k]).is_empty(), "Empty FR value for key: %s" % k)
		assert(not str(en[k]).is_empty(), "Empty EN value for key: %s" % k)
		var fr_specs := _extract_specifiers(str(fr[k]))
		var en_specs := _extract_specifiers(str(en[k]))
		assert(fr_specs == en_specs, "Format specifier mismatch on key %s: FR=%s EN=%s" % [k, str(fr_specs), str(en_specs)])
	for k in en.keys():
		assert(fr.has(k), "Extra EN key missing in FR: %s" % k)
	print("PASS: Dictionary parity (%d keys verified)" % fr.size())

	# 2. Verify all Inventory ITEMS and RECIPES have translations in both languages
	for item_id in inv.ITEMS.keys():
		assert(fr.has("item.%s.name" % item_id) and en.has("item.%s.name" % item_id), "Missing item name for %s" % item_id)
		assert(fr.has("item.%s.desc" % item_id) and en.has("item.%s.desc" % item_id), "Missing item desc for %s" % item_id)
	for recipe_id in inv.RECIPES.keys():
		assert(fr.has("recipe.%s.name" % recipe_id) and en.has("recipe.%s.name" % recipe_id), "Missing recipe name for %s" % recipe_id)
		assert(fr.has("recipe.%s.verb" % recipe_id) and en.has("recipe.%s.verb" % recipe_id), "Missing recipe verb for %s" % recipe_id)
	print("PASS: Inventory items & recipes fully translated")

	# 3. Switch to French and check live UI
	loc.set_language("fr")
	await process_frame
	assert(pause_menu.continue_button.text == "Continuer")
	assert(pause_menu.options_title_lbl.text == "OPTIONS")
	assert(pause_menu.music_check.text == "Activer la musique")
	assert(pause_menu.controls_button.text == "Commandes / Raccourcis clavier")
	assert(pause_menu.lang_fr_btn.text == "✓  Français")
	assert(pause_menu.lang_en_btn.text == "English")
	assert(inv.ui.page_title.text == "SAC DE VOYAGE")
	assert(inv.ui.inv_btn.text == "I   Sac")
	assert(inv.get_item_name("first_echo") == "Éclat du Premier Écho")
	assert(qm.app_title_lbl.text == "JOURNAL DE QUÊTES")
	assert(qm.quests["echo_depths"].title == "L'Écho des Profondeurs")
	assert(dm.prev_btn.text == "◀  Précédent")
	assert(loc.enemy_name("Matriarche de la Forêt Maléfique") == "Matriarche de la Forêt Maléfique")
	assert(loc.location_name("Forêt des lueurs") == "Forêt des lueurs")
	print("PASS: French UI & data verified")

	# 4. Click English language button inside PauseMenu -> Options
	pause_menu.open()
	pause_menu.show_options_view()
	pause_menu.lang_en_btn.pressed.emit()
	await process_frame

	assert(loc.get_language() == "en", "Language must switch to en")
	assert(TranslationServer.get_locale() == "en", "TranslationServer locale must match")
	assert(pause_menu.continue_button.text == "Continue")
	assert(pause_menu.save_button.text == "Save Game")
	assert(pause_menu.load_button.text == "Load Game")
	assert(pause_menu.quit_button.text == "Quit Game")
	assert(pause_menu.music_check.text == "Enable music")
	assert(pause_menu.sfx_check.text == "Enable sound effects")
	assert(pause_menu.controls_button.text == "Controls / Keybindings")
	assert(pause_menu.controls_back_btn.text == "Back to Options")
	assert(pause_menu.lang_en_btn.text == "✓  English")
	assert(pause_menu.lang_fr_btn.text == "Français")
	assert(inv.ui.page_title.text == "TRAVEL BAG")
	assert(inv.ui.inv_btn.text == "I   Bag")
	assert(inv.ui.character_button.text == "Character")
	assert(inv.ui.close_button.text == "Close  [ I ]")
	assert(inv.get_item_name("first_echo") == "Shard of the First Echo")
	assert(inv.get_item_name("hunter_stew") == "Forest Chicken Stew")
	assert(qm.app_title_lbl.text == "QUEST JOURNAL")
	assert(qm.journal_close_btn.text == "Close  [ J ]")
	assert(qm.quests["echo_depths"].title == "The Echo of the Depths")
	assert(qm.quests["cave_way_in"].title == "A Way into the Cavern")
	assert(dm.prev_btn.text == "◀  Previous")
	assert(dm.next_btn.text == "Next  ▶  [ Space ]")
	assert(loc.enemy_name("Matriarche de la Forêt Maléfique") == "Matriarch of the Cursed Forest")
	assert(loc.enemy_name("Araignée Rôdeuse") == "Prowler Spider")
	assert(loc.location_name("Forêt des lueurs") == "Glimmering Forest")
	assert(save_mgr.get_current_location_name() == "Adventure")
	pause_menu.resume()
	print("PASS: English live UI & data verified")

	# 5. Verify persistence reload
	loc.current_language = "fr"
	loc.load_settings()
	assert(loc.get_language() == "en", "Saved English language must reload from config")
	print("PASS: Persistence verified")

	# 6. Verify MainMenu live language switching
	change_scene_to_file("res://scenes/main_menu.tscn")
	await process_frame
	await process_frame
	var title = current_scene
	assert(title.loading_label.text == "Loading…", "Main menu loading label must be English")
	assert(title.new_button.text == "New Game", "Main menu New Game button must be English")
	assert(title.chapter_label.text == "E C H O   O F   T H E   S T A R S")
	assert(title.location_label.text == "G L I M M E R I N G   F O R E S T")
	loc.set_language("fr")
	await process_frame
	assert(title.new_button.text == "Nouvelle partie", "Main menu must live-update back to French")
	assert(title.chapter_label.text == "L ’ É C H O   D E S   É T O I L E S")
	assert(title.location_label.text == "F O R Ê T   D E S   L U E U R S")
	print("PASS: MainMenu live switching verified")

	# Restore original language cleanly
	loc.set_language(original_lang)
	print("ALL LOCALIZATION TESTS PASSED SUCCESSFULLY!")
	quit(0)
