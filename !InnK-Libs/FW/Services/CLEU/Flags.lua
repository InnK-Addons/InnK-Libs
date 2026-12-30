local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

ns.CLEU.flags = {
	MINE = 0x1,
	PARTY = 0x2,
	RAID = 0x4,
	GROUP = 0x7,
	OUTSIDER = 0x8,
	FRIENDLY = 0x10,
	NEUTRAL = 0x20,
	HOSTILE = 0x40,
	PLAYER = 0x400,
	NPC = 0x800,
	PET = 0x1000,
	GUARDIAN = 0x2000,
	HOSTILE_NPC = 0x840,
}
