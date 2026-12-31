class_name Palette
extends RefCounted
## 색 표(docs/ART.md). 그림은 모두 코드로 그린 도형이다.

const SKY := Color("0E1730")
const SEA_DARK := Color("14213D")
const SEA_MID := Color("1B2F55")
const SEA_LIGHT := Color("2E4A78")
const FOAM := Color("6F93C4")
const EDGE := Color("0B1020")
const ISLAND_DARK := Color("2B3350")
const ISLAND_RIDGE := Color("3A4468")
const ISLAND_GREEN := Color("5FA777")
const ISLAND_GREEN_DARK := Color("3F7F5C")
const WINDOW_YELLOW := Color("E8C987")
const CREAM := Color("F2EAD8")
const RED_ROOF := Color("D9534F")
const LIGHT := Color("FFE9A8")
const TEXT := Color("D8E0F0")
const QUEST_DONE := Color("C8F2DA")  # 섬 위 "완료" 표시: "의뢰"(SPICA)보다 조금 초록
const SPICA := Color("C4DCFF")  # 스피카 등불: 청색 별빛(BLUE)과 달리 흰빛에 가깝게
const GOLD := Color("FFD24A")
const BLUE := Color("5CC8FF")
const PINK := Color("FF6B8A")
const SILVER := Color("D8E0F0")
const BTN_HOVER := Color("2E4A78")
const BTN_DISABLED := Color("151D33")
const TEXT_DISABLED := Color("A0ACC6")
const TEXT_DIM := Color("9FB3D1")
const PANEL := Color(0.055, 0.09, 0.19, 1.0)

## 별빛 색 번호(청 0·금 1·홍 2·은 3)로 찾는다.
const LIGHT_COLORS: Array[Color] = [BLUE, GOLD, PINK, SILVER]
const LENS_COLORS: Dictionary = {
	&"gather": CREAM, &"amplify": LIGHT, &"split": FOAM, &"filter_blue": BLUE,
}
