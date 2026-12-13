@tool
extends RefCounted
## Builds and caches mipmapped Texture2DArray resources for ground PBR shaders.
## Uses WeakRef caching so GPU textures are shared across materials while active
## and released cleanly when the scene unloads or the engine exits.

static var _cache: Dictionary = {}

static func get_rgba_array(key: String, paths: Array[String]) -> Texture2DArray:
	if _cache.has(key):
		var ref := _cache[key] as WeakRef
		if ref != null:
			var existing := ref.get_ref() as Texture2DArray
			if existing != null:
				return existing
	var images: Array[Image] = []
	# Load after the cache check. The shader only needs the array, so release
	# the individual GPU textures once their images have been copied.
	for path in paths:
		var tex := load(path) as Texture2D
		if tex == null:
			push_error("GroundReliefArray: null texture in array '%s'" % key)
			return null
		var img := tex.get_image()
		if img == null:
			push_error("GroundReliefArray: unable to read image in array '%s'" % key)
			return null
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if not img.has_mipmaps():
			img.generate_mipmaps()
		images.append(img)
	var arr := Texture2DArray.new()
	var err := arr.create_from_images(images)
	if err != OK:
		push_error("GroundReliefArray: create_from_images failed for '%s' (err=%d)" % [key, err])
		return null
	_cache[key] = weakref(arr)
	return arr
