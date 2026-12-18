extends RefCounted
## Only for test teardown. The mixer still runs on wall time when a test
## advances simulated time by hundreds of frames per second.
static func drain(tree: SceneTree) -> void:
	tree.root.get_node("MusicManager").stop_music()
	for i in 20:
		OS.delay_msec(8)
		await tree.process_frame
