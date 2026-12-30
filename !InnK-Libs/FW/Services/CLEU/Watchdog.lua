local ns = select(2, ...) or InnKFW._ns
if ns.legacy then return end

local next, InCombatLockdown, IsInInstance = next, InCombatLockdown, IsInInstance
local CLEU = ns.CLEU
local L = ns.L

local PERIOD, STUCK = 5, 15

function CLEU.StartWatchdog(m)
	if not m.db.profile.watchdog then return end
	m.state.seen, m.state.quiet = CLEU.state.n, 0
	m:Every(PERIOD, "Watch")
end

function CLEU.module:Watch()
	local s, n = self.state, CLEU.state.n
	if n ~= s.seen or not next(CLEU.sig.lists) or not InCombatLockdown() or not IsInInstance() then
		s.seen, s.quiet = n, 0
		return
	end
	s.quiet = s.quiet + PERIOD
	if s.quiet >= STUCK then
		s.quiet = 0
		CombatLogClearEntries()
		ns.Log.Add(self, "warn", L["the combat log was stuck, cleared"])
	end
end
