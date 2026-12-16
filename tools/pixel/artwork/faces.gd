extends RefCounted
## 26×26 头部像素原画。首行留空，以鼻尖和鬓角区分前、侧、后三组姿势。
## 右前和右侧分别参照待机和行走。转身提供后脑的发缝，正面和右后补齐等距视角。
const PALETTE := {
	"#": Color("1e1e1e"), "A": Color("282728"), "B": Color("363533"),
	"C": Color("454345"), "D": Color("505050"), "E": Color("5f595b"),
	"F": Color("858080"), "G": Color("7d7d7d"),
	"n": Color("623027"), "m": Color("7f4038"), "s": Color("cf918a"),
	"v": Color("f5d7d3"), "p": Color("fdf2ee"),
	"a": Color("8b650d"), "b": Color("a09d80"), "y": Color("d5b634"),
	"g": Color("ffe258"), "w": Color("ffffff"),
}
const SOUTH := [
	"........#########.........",
	"......##DDCCDDCDC##.......",
	".....#BBBCCC####CCC##.....",
	"....#BBCCCCBB##BCCCCB#....",
	"...#BCBBBCCBBBBBCCCCCC#...",
	"..#CCFECCCCCCCCCCCCCEE#...",
	"..#BCEFCACCAEECCCCEEEFE#..",
	".#BBBCBACCCAFFEEEEEEEBC#..",
	".#BBBBABCCABDFFFFEEEBBB#..",
	".#BBBBABBBABBABBBABBBBBB#.",
	".#BBBABBB#BBBAABBABBBBBB#.",
	"#BBBA#BB#BBBsABBBAEEBBAB#.",
	"#BBB#BB#BEBsEEBBBEEE#BBBA#",
	"#BBA#BE#BvpvAEEEAspv#EBBA#",
	"#BBB#EE#pBBBAEEEABBp#EEBA#",
	"#BB#BE#vBbwaAEEAawbB#EEBB#",
	"#AB#BE#vawygAEBpgywav#EBB#",
	"#AB#BG#AvvvADApppvvvA#GB#.",
	".##BBG##vvvppppppvvv##GB#.",
	"..#BBG#BmsppppppppsmB#GB#.",
	"..#BBG#B#mvppppppvm#B#B##.",
	"..#AB#BB##smmmmmmss#B#B#..",
	"...#B#B##..nssssn..###B#..",
	"....##.#....nnnn......##..",
]
const SOUTH_EAST := [
	".........#########........",
	".......##DDCDDDCDC##......",
	"......#BBCCB####CCCC#.....",
	".....#BBCCBBB##BCCCCB#....",
	"....#CBBBCCBBBBCCCCCCE#...",
	"...#CFECCCCCCCCCCCCCCEE#..",
	"...#CEFCACCAEECCCCCEEEE#..",
	"..#BBBCACCCAFFEEEEEEEEE#..",
	"..#BBBABCCABDFFFFEEEEFBB#.",
	"..#BBBABBBABBBABBBBABBBB#.",
	"..#BB#BBBBABBBABBBEABBBB#.",
	".#BBB#BBB#BBBsABBBEAEBBB#.",
	".#BBB#BBB#BDsEEBBEEAEEBBA#",
	".#BBB#BEB#DvpvAEEEAsAEBBA#",
	".#BBA#BEE#pBBBAEEEAAABBBA#",
	".#AB##BEE#BbwaAEEAawDBB#A#",
	"#AAB##BBE#awgyAEApywaBG#A#",
	"##AA##BBvvBvvADAppvvmBG###",
	"..#BBD#B#vBvvpppppvvmBG#..",
	"..#BBE#BB#sppppppppmBBG#..",
	"..##BEE#B##mvpppppm.BGB#..",
	"...#B##E###nsmmmmm..BG#...",
	"...#B#E##E#nsssn....#B#...",
	"....##.###.nnnn......##...",
]
const EAST := [
	".........##########.......",
	".......##CDDCDDDCDC#......",
	"......#BBCCCB####CCC#.....",
	".....#BBCCCBBB##BCCCC#....",
	"....##CBBBCCBBBBCCCCCC#...",
	"...#BCFECCCCCCCCCCCCCCE#..",
	"...#BCBEFCACCEECCCCEEEF#..",
	"..#BBBBBCACCCEEEEFFEEEBB#.",
	"..#CBBBBABCCAEFFFFEEEBBB#.",
	".#BBCBBBABBBABBBABBBABBBB#",
	".#BBBCC#BBBBABBBABBBABBBB#",
	".#BBBBB#BBB#BBBsABBAEBBBB#",
	".#BBBBB#BBB#BDsEEBBAEEBCB#",
	"#BBBBBB#BEB#BvpvAEEEAEBCB#",
	"#BBBBBB#BEE#pBBBAEEEABBAB#",
	"#BBBBBB#BEE#BbwaAEEAmBBAB#",
	".#BBB#B#BBE#awgyAEApmB#A#.",
	".#BB#BB#BBvvBvvADAppvsA##.",
	".###BBB#EE#vBvvpppppvm#.#.",
	"..#BBBB#EEB#spppppppmB#.#.",
	"..#BBBB#EE##mvpppppmBB#...",
	"..#BBBB##E##ssmmmmmGB#....",
	"..##BB#####nsssn..B#......",
	"..#.###.....nnnn..##......",
]
const NORTH_EAST := [
	".........#########........",
	".......##CCDDDDCCC##......",
	".....##BBCCCB###BBBC#.....",
	"....#BBBCCBCB###BBCBB#....",
	"...#CBCCCCCCCBBBBBCCCB#...",
	"..#CECCCCCCCCCCCCCCCCCB#..",
	"..#CEEFCCCCCCCCCCCCCEEC#..",
	".#BBCEEECCCCCCCCCEEEEBBB#.",
	".#BBBCDEEEEEFFFFEEEABBBB#.",
	".#BBBBBBBCBBBBBBAAABBBBB#.",
	".#BBBBBBBBBBBBBAABBBABBBB#",
	".#BBBBBBBBBBBBBABBBBABBBB#",
	"#BAAAAABBBBBBBABBBB#BBBCB#",
	"#BAAAAAABBBBBAABBB#BEBBCB#",
	"#CAAABAAABAAAABBBB#BEBBAB#",
	"#CAAACAAAAAAAABBBB#BEEBAB#",
	"#CBAAECBAAAAA#BABB#BEEB##.",
	".#BAAEECAAAAB#BAAB#BBEB##.",
	".#CAAAEEBAAAB#BAAB#vBA#.#.",
	".#CAAA#EBAAAB#BAABB#B#B#..",
	"..#BCA#BA#AAA#BAABB#B#B#..",
	"..#BCA#BA#AAAB#AAAB##B#...",
	"..##BA###A#AAB#AABB#.#....",
	"....##..###A##.##B##......",
]
const NORTH := [
	".........########.........",
	".......##BBBDDDCC##.......",
	".....##BBBBBDDDCCCC#......",
	"....#CCBBCBCBAABBCCCB#....",
	"...#ECCCBCCCAAABBCCEE#....",
	"..#EECCCCCCCCCCCCCCEEB#...",
	"..#EEECCCCCCCCCCCCEEBBB#..",
	".#BFFEECCCCCCCCCCEEBBBB#..",
	".#BBGFEEEEEFFEEEEBBBBBB#..",
	".#BBBBABBBBBBBBBBBBBBBB#..",
	".#BBA#BBBBBBBBBBBBBBBBB#..",
	".##AAAABBBBBBBBBBBBBBBB#..",
	".#AAAAAAABBBBBBBBBBBAAAA#.",
	".#AAAAAAAABBBBBBAAAAAAAA#.",
	".#AAAAAAAAAABBBBA#AAABAA#.",
	".#CAAAAEAAAAAAAAA#CABBAA#.",
	".#CAAAAEAAAAAAAAA#CCBBAA#.",
	".#CCAAAEDAAAAAAAA#CCBBB#..",
	"..#CAAA#EBAAA#AAA#CCDBB#..",
	"..#CAAA#EEAAA#AAAA#DCBB#..",
	"..#CAAA##E#AA#AAAA#CD#BB#.",
	"...#CAA##E#AAA#AAAC###BB#.",
	"...#CAA####AAA#AAAC##.###.",
	"...##AA#..#####AA##.......",
]
const ROWS := [SOUTH, SOUTH_EAST, EAST, NORTH_EAST, NORTH]
const EYES := [
	[Rect2i(8, 15, 4, 3), Rect2i(16, 15, 4, 3)],
	[Rect2i(10, 15, 4, 3), Rect2i(18, 15, 3, 3)],
	[Rect2i(12, 15, 4, 3)],
]


static func draw(row: int, blink: bool = false) -> Image:
	var frame := Image.create_empty(26, 26, false, Image.FORMAT_RGBA8)
	for y in ROWS[row].size():
		var scan: String = ROWS[row][y]
		for x in scan.length():
			if scan[x] != ".":
				frame.set_pixel(x, y + 1, PALETTE[scan[x]])
	if blink and row < EYES.size():
		for area: Rect2i in EYES[row]:
			frame.fill_rect(area, PALETTE.v)
			frame.fill_rect(Rect2i(area.position + Vector2i(0, 2), Vector2i(area.size.x, 1)), PALETTE.n)
	return frame
