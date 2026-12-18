extends SceneTree
## Rebuild after re-exporting nael_seated.glb. Only keep the skeleton tracks
## used by nael_animation.gd. The source character and textures stay in the GLB.
const SOURCE := "res://assets/characters/nael_seated.glb"
const TARGET := "res://assets/characters/nael_seated_clips.res"

func _initialize() -> void:
	var model := (load(SOURCE) as PackedScene).instantiate()
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clips := AnimationLibrary.new()
	for clip in player.get_animation_list():
		if not clip.begins_with("Nael_"): continue
		var name := "Nael_Seated_Idle_Loop" if clip == "Nael_Seated_Idle" else clip
		var motion := player.get_animation(clip).duplicate() as Animation
		clips.add_animation(name, motion)
		print(name, " tracks=", motion.get_track_count(), " seconds=", motion.length)
	model.free()
	for key in ["Nael_Sit_Down", "Nael_Seated_Pose", "Nael_Seated_Idle_Loop", "Nael_Stand_Up"]:
		if not clips.has_animation(key):
			push_error("Missing clip " + key)
			quit(1)
			return
	var result := ResourceSaver.save(clips, TARGET, ResourceSaver.FLAG_COMPRESS)
	quit(0 if result == OK else 1)
