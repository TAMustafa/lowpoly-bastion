extends RefCounted
## Map 1: Meadow Crossing.
## Legend: . build  H high ground (build, +range)  P path  S spawn  E exit  T trees  R rock  W water

const ID := "meadow"
const NAME := "Meadow Crossing"
const START_GOLD := 220

const LAYOUT := [
	"TT..........TT..WWWW",
	"SPPPPPP.......T..WWW",
	"......P..H.........W",
	".T....P..HH...PPPP..",
	"......P.......P..P..",
	"..R...PPPPPPPPP..P..",
	"...........H.....P.T",
	".TT.......HH.....P..",
	"....PPPPPPPPPPPPPP..",
	"....P..........R....",
	"....P...T..H........",
	"R...PPPPPPPPPPPPPPPE",
	"..T......H.......TT.",
	"TT....R.......TTTTTT",
]

## Each wave is a list of groups spawned one after another.
## delay = pause before the group starts, interval = gap between units.
const WAVES := [
	[{"type": "grunt", "count": 6, "interval": 1.2}],
	[{"type": "grunt", "count": 10, "interval": 0.9}],
	[{"type": "runner", "count": 8, "interval": 0.6}, {"type": "grunt", "count": 6, "interval": 1.0, "delay": 2.0}],
	[{"type": "grunt", "count": 12, "interval": 0.7}, {"type": "runner", "count": 6, "interval": 0.5, "delay": 1.0}],
	[{"type": "brute", "count": 3, "interval": 3.0}, {"type": "grunt", "count": 8, "interval": 0.8, "delay": 1.0}],
	[{"type": "runner", "count": 16, "interval": 0.35}],
	[{"type": "brute", "count": 5, "interval": 2.2}, {"type": "runner", "count": 10, "interval": 0.4, "delay": 4.0}],
	[{"type": "grunt", "count": 20, "interval": 0.45}, {"type": "brute", "count": 4, "interval": 2.5, "delay": 3.0}],
	[{"type": "runner", "count": 20, "interval": 0.3}, {"type": "brute", "count": 6, "interval": 1.8, "delay": 2.0}],
	[{"type": "brute", "count": 10, "interval": 1.4}, {"type": "grunt", "count": 20, "interval": 0.4, "delay": 1.0}, {"type": "runner", "count": 20, "interval": 0.3, "delay": 6.0}],
]
