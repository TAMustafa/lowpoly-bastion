extends RefCounted
## Map 1: Meadow Crossing.
## Legend: . build  H high ground (build, +range)  P path  S spawn  E exit  T trees  R rock  W water

const ID := "meadow"
const NAME := "Meadow Crossing"
const START_GOLD := 250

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
	[{"type": "grunt", "count": 8, "interval": 0.9}, {"type": "runner", "count": 5, "interval": 0.6, "delay": 1.5}],
	[{"type": "swarm", "count": 18, "interval": 0.25}, {"type": "grunt", "count": 6, "interval": 0.8, "delay": 1.5}],
	[{"type": "brute", "count": 3, "interval": 3.0}, {"type": "grunt", "count": 8, "interval": 0.8, "delay": 1.0}],
	[{"type": "flyer", "count": 5, "interval": 1.2}, {"type": "runner", "count": 8, "interval": 0.5, "delay": 2.0}],
	[{"type": "shield", "count": 5, "interval": 1.6}, {"type": "healer", "count": 2, "interval": 2.0}, {"type": "grunt", "count": 10, "interval": 0.6, "delay": 1.0}],
	[{"type": "splitter", "count": 6, "interval": 1.6}, {"type": "swarm", "count": 16, "interval": 0.25, "delay": 2.0}],
	[{"type": "ghost", "count": 8, "interval": 1.1}, {"type": "brute", "count": 3, "interval": 2.5, "delay": 1.0}],
	[{"type": "burrower", "count": 8, "interval": 1.0}, {"type": "flyer", "count": 8, "interval": 0.8, "delay": 2.0}],
	[{"type": "brute", "count": 5, "interval": 2.0}, {"type": "healer", "count": 3, "interval": 1.5}, {"type": "shield", "count": 6, "interval": 1.2}, {"type": "runner", "count": 14, "interval": 0.35, "delay": 2.0}],
	[{"type": "ghost", "count": 10, "interval": 0.8}, {"type": "splitter", "count": 8, "interval": 1.0, "delay": 1.0}, {"type": "flyer", "count": 10, "interval": 0.6, "delay": 2.0}],
	[{"type": "brute", "count": 8, "interval": 1.4}, {"type": "healer", "count": 4, "interval": 1.2}, {"type": "burrower", "count": 10, "interval": 0.7, "delay": 1.0}, {"type": "ghost", "count": 10, "interval": 0.6, "delay": 1.0}, {"type": "flyer", "count": 12, "interval": 0.5, "delay": 2.0}],
]
