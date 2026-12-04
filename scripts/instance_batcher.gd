class_name InstanceBatcher
extends RefCounted
## 같은 에셋을 여러 개 놓을 때 MultiMesh 하나로 묶어서 그려요 (폰에서도 가볍게).

var _lib: NatureLibrary
var _batches := {}  # 이름 -> Array[Transform3D]


func _init(lib: NatureLibrary) -> void:
	_lib = lib


func add(asset_name: String, xform: Transform3D) -> void:
	if not _lib.has_asset(asset_name):
		return
	if not _batches.has(asset_name):
		_batches[asset_name] = []
	(_batches[asset_name] as Array).append(xform)


func count() -> int:
	var n := 0
	for k in _batches:
		n += (_batches[k] as Array).size()
	return n


func build(parent: Node3D, shadows := true) -> void:
	for asset_name in _batches:
		var xforms: Array = _batches[asset_name]
		var parts := _lib.get_parts(asset_name)
		for i in parts.size():
			var part: Dictionary = parts[i]
			var part_xform: Transform3D = part["xform"]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part["mesh"]
			mm.instance_count = xforms.size()
			for j in xforms.size():
				var place: Transform3D = xforms[j]
				mm.set_instance_transform(j, place * part_xform)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%d" % [asset_name, i]
			mmi.multimesh = mm
			var mat: Material = part["material"]
			if mat != null:
				mmi.material_override = mat
			if not shadows:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mmi)
	_batches.clear()
