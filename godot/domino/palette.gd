extends RefCounted
## Fixed table colours (ux.md section 11), the same in both hub themes.

const Wood := preload("res://shared/wood/wood.gd")

# On the wood every word is on paper and every action a painted block (DESIGN.md, "A mesa de madeira").
const TILE_FACE := Color("fbf9f3")
const TILE_EDGE := Color("cbbf9f")
const TILE_INK := Color("352e3d")
const BACK := Color("5a469a")
const BACK_LINE := Color("faf6ea")
const BACK_TINT := Color("6b57ab") # the back is the same picture, tinted
const BACK_MARK := Color("faf6ea")
const BLACK_LINE := Color("f9f8f6", 0.75) # the middle of a black tile: its pips' white, a little softer
const PIN := Color("9a7b3c") # the brass of the middle, lit
const CHOICE := Wood.CHOICE # what can be chosen, whose turn it is here, your win
const LAST := Color("c5480f")
const INK := Wood.INK
const SOFT := Wood.SOFT_INK
const SHADOW := Color("3e2a1c", 0.55)
