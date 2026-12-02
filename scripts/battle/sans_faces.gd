# sans_faces.gd — Sans's faces in battle (sprites/player/Sans/battle/faces/face_N.png,
# cut whole from SansUTBattle_V1.png, "Faces (Boss)" and the row under it).
#
#   SansFaces.tex("wink")           — one face
#   SansFaces.mood(stamina01, stress) — the face his state gives right now
class_name SansFaces
extends RefCounted

const DIR := "res://sprites/player/Sans/battle/faces/"
const FACE := {
	"normal": 14, "side": 16, "wink": 17, "closed": 18, "nopupils": 19, "worried": 20,
	"worried2": 21, "sleepy": 22, "sleepy2": 23, "hollow": 24, "hurt": 25, "blue_eye": 29,
	"yellow_eye": 30, "serious": 32, "cracked": 33, "dark": 34, "red_eye": 35,
}
# Short looks while nothing happens (in the menu): now and then, for a moment.
const IDLE_LOOKS := ["side", "wink", "closed"]

static var _cache := {}


static func tex(face: String) -> Texture2D:
	var n: int = FACE.get(face, 14)
	if not _cache.has(n):
		_cache[n] = load(DIR + "face_%d.png" % n)
	return _cache[n]


# stamina01: stamina / max (0..1); stress: 0..100.
static func mood(stamina01: float, stress: float) -> String:
	if stress >= 90.0:
		return "dark"
	if stress >= 70.0:
		return "hollow"
	if stamina01 <= 0.1:
		return "sleepy"
	if stamina01 <= 0.34:
		return "closed"
	if stress >= 45.0:
		return "nopupils"
	if GameManager.sans_path == "determination":
		return "red_eye"
	return "normal"
