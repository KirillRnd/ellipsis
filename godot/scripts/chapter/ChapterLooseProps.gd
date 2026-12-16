extends RefCounted
## Removable objects in the establishing shots. Placement, lighting, focus
## and picking share the same anchors in the unscaled painting.
const ROOT := "res://chapter/loose/"
# x, y = displacement from the authored contact. z = longest dimension
# including any transparent border. w = rotation in radians.
const MOUNTS := {
	"lev.06": Vector4(2,-9,41,0),
	"stores.02": Vector4(-1,0,70,0),
	"port.02": Vector4(2,-7,63,-.58),
	"song.05": Vector4(-2,-6,53,-.23),
	"district.05": Vector4(3,0,45,0),
	"river.04": Vector4(-20,-23,29,0),
	"river.05": Vector4(-5,-17,55,-.24),
	"war.04": Vector4(-14,-12,39,.32),
	"war.05": Vector4(-12,-9,56,.14),
	"cat.03": Vector4(0,0,58,0),
	"cat.05": Vector4(2,0,53,0),
	"line.06": Vector4(-12,-21,68,1.10),
	"battle.02": Vector4(0,4,58,.04),
	"after.02": Vector4(5,-10,103,0)
}
const CUTS := ["stores.02","cat.03","cat.05","district.05","river.04","after.02"]
# The last-song portraits each move the mooring to a different part of
# the frame. Keep the cork attached to a rail, the rope or the quay.
const MOORINGS := {"11":Vector2(314,617),"12":Vector2(929,535),"13":Vector2(370,545)}


static func handles(id: String) -> bool:
	return MOUNTS.has(id)


static func center(c, x: Dictionary) -> Vector2:
	if x.id == "song.05" and MOORINGS.has(c.outcome):
		return MOORINGS[c.outcome]
	var mount: Vector4 = MOUNTS[x.id]
	var p: Vector2 = c.point(x.target) + Vector2(mount.x, mount.y)
	if x.id == "lev.06" and c.outcome == "08":
		p.y += 6 # Left pan moves with the entire balance.
	return p


static func present(c, x: Dictionary) -> bool:
	var m = c.host.model
	if m.taken(x.name):
		return false
	if x.id in ["war.04","war.05","song.05","line.06"] and c.visible_speech():
		return false
	match x.id:
		"lev.06": return m.did("lev.01")
		"after.02": return m.s.results.get("line") == "23"
		"stores.02": return m.s.results.get("lev") == "09"
	return true


static func _texture(c, x: Dictionary) -> Texture2D:
	if x.id in CUTS:
		return c.texture(ROOT + x.id + ".png")
	return c.texture(c.art.items[x.name])


static func target(c, point: Vector2) -> String:
	for x in c.rm.items:
		if not handles(x.id) or not present(c, x): continue
		var mount: Vector4 = MOUNTS[x.id]
		var local := (point - center(c, x)).rotated(-mount.w)
		if maxf(absf(local.x), absf(local.y)) > mount.z * .5 + 4:
			continue
		var image_size := _texture(c,x).get_size()
		var size := image_size * (mount.z / maxf(image_size.x, image_size.y))
		# Allow a little slack for the tip of the compass. The original
		# contact is still available for observations after collection.
		if Rect2(-size * .5,size).grow(4).has_point(local): return x.id
	return ""


static func _backing(c) -> void:
	# Hand-painted clean areas, masked precisely under the original objects.
	# In the golden cathedral both items are already missing from the plate.
	match c.rm.id:
		"district":
			c.draw_texture_rect(c.texture(ROOT+"district.png"), c.scaled([336,656,138,138]), false)
		"cat":
			if c.outcome != "31":
				var patch := "cat32" if c.outcome == "32" else "cat"
				c.draw_texture_rect(c.texture(ROOT+patch+".png"), c.scaled([888,723,300,150]), false)
		"river":
			var chalk: Dictionary = c.host.model._point("river.04")
			if c.host.model.taken(chalk.name):
				c.icon(c.texture(ROOT+"nail.png"),center(c,chalk),Vector2.ONE * MOUNTS["river.04"].z)
		"stores":
			c.draw_texture_rect(c.texture(ROOT+"stores.png"), Rect2(540,323,200,158), false)


static func paint(c) -> void:
	_backing(c)
	for x in c.rm.items:
		if not handles(x.id): continue
		# The unopened roll is visible on the bale before the merchant
		# writes it out. The actual choice hands it over automatically.
		var blank: bool = x.id == "stores.02" and not c.host.model.taken(x.name) and not c.host.model.s.results.has("lev")
		if not present(c, x) and not blank: continue
		var mount: Vector4 = MOUNTS[x.id]
		var p: Vector2 = center(c, x) + c.kick(x.id)
		var image := _texture(c, x)
		var size := Vector2.ONE * mount.z
		# Use the alpha silhouette for both occlusion and cast shadow, with
		# a short falloff onto the surface. Avoid round shadows under cloth.
		var shadow := Vector2(2.0,2.4)
		if x.id in ["district.05","cat.03","cat.05","line.06","stores.02","after.02"]:
			shadow = Vector2(4,1.4)
		c.icon(image,p+shadow,size,mount.w,Color("2c1b2c5e"))
		c.icon(image,p+shadow*.4,size,mount.w,Color("1e162357"))
		if blank:
			c.icon(image,p,size,mount.w)
		else:
			c.focus.icon(x.id,image,p,size,mount.w)
