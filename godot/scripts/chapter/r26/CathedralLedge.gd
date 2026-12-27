extends RefCounted

## Когда герой идёт от гнёзд к лебёдке и обратно, те же доски видны
## в увеличенном поле Adventure. Грузам больше никто не даёт ход.
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const SCALE := SceneUiContract.VIEW_RECT.size/SceneUiContract.ARENA_RECT.size
const CORNER := SceneUiContract.ARENA_RECT.position
const RIGHT := [951,251,284,220,"R","К Хозяйке",85,[1114,363]]
const LEFT := [30,164,258,375,"L","Назад к лебёдке",-90,[188,361]]
const ROUTES := {
	"d06/A4":{
		"d06/lift":LEFT,
		"d06/A5":[952,208,275,302,"R","К самой верхней балке",86,[1102,348]],
		"d06/mould":[952,208,275,302,"R","К кружалу у противовесов",86,[1102,348]]},
	"d06/A5":{
		"d06/A4":[30,164,258,375,"L","К противовесам",-90,[188,361]],
		"d06/nest":RIGHT,
		"d06/rose":[709,0,383,193,"TR","К верхним рёбрам",37,[893,56]]}
}
var source: GDScript


static func local(p:Vector2) -> Vector2:
	return (p-CORNER)*SCALE


func _board(c,part:Rect2,at:Vector2,extent:Vector2,angle:=0.,shadow:=8.) -> void:
	var point := local(at)
	if shadow>0:
		Surf.paint(c,source.WOOD,part,point+Vector2(-.63,1)*shadow,extent*SCALE,Color("170d1682"),angle)
	Surf.paint(c,source.WOOD,part,point,extent*SCALE,Color.WHITE,angle)


func draw(c,high:bool,t:float) -> void:
	if not source: source = load("res://scripts/chapter/r26/combat/Vault.gd")
	var weights := [Vector2(584,353)] if high else [Vector2(429,157),Vector2(745,574)]
	for p in weights:
		_board(c,source.ROPE,Vector2(p.x,366),Vector2(676,16),PI*.5,0)
	for deck: Rect2 in source.BOARDS:
		var long := deck.size.x>deck.size.y*2
		_board(c,source.BEAM if long else source.SQUARE,deck.get_center(),deck.size)
	for p in weights:
		var size := Vector2.ONE*(80 if high else 139)
		_board(c,source.LOAD,p,size,.019*sin(t*2.7))
	if not high: return
	var pier: Vector2 = source.PIER
	_board(c,source.NEST,pier,Vector2.ONE*128)
	var head := local(pier)+Vector2(24,16)
	var wing: Rect2 = source.BIRD[3]
	var extent := wing.size*154/wing.size.y*SCALE
	var turn := -.84+.044*sin(t*2.7)
	Surf.paint(c,source.SWIFTS,wing,head+Vector2(-6,10),extent,Color("19152c9a"),turn)
	Surf.paint(c,source.SWIFTS,wing,head,extent,Color.WHITE,turn)
	if c.host.step("L6/G1"):
		var end := Vector2(903,48)
		Surf.glow(c,end,Vector2(373,172),Color("7dc3ff",.43+.2*sin(t*3.1)),.42)
		Surf.glow(c,end,Vector2(88,63),Color("e5ffff",.72))
