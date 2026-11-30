-- tests/test-fixed-length.lua: CC 30 fixed length — a plain tap toggles
-- fixedLengthRecording via engine.SetUserSetting, holding it for 6 timer ticks
-- opens the grid selector (bar length row 5, record launch row 2, clip record
-- to row 3, record arm row 4), release closes it again, Shift + CC 30 keeps
-- cycling the automation filter, a missing engine degrades with exactly one
-- log, and the fader menus / tempo page take precedence over the selector.
package.path = "./tests/?.lua;" .. package.path
local mock = require("mock-mpc")
_G.mpc = mock.mpc
_G.dev = mock.dev
_G.LaunchpadProMK3 = mock.dev
dofile(os.getenv("LPP3_LUA") or "script/LaunchpadProMK3.lua")
local L = LaunchpadProMK3

local function assert_eq(a, b, msg)
	if a ~= b then
		error((msg or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
	end
end

-- capture the script's log output so the log strings can be asserted
local logs = {}
local realPrint = print
_G.print = function(msg)
	logs[#logs + 1] = tostring(msg)
end

local function lastLog()
	return logs[#logs] or ""
end

local function logCount(prefix)
	local n = 0
	for _, l in ipairs(logs) do
		if l:sub(1, #prefix) == prefix then
			n = n + 1
		end
	end
	return n
end

local function ledIs(idx, r, g, b, msg)
	local led = mock.leds[idx]
	assert_eq(led and led[1], r, msg .. " (r)")
	assert_eq(led and led[2], g, msg .. " (g)")
	assert_eq(led and led[3], b, msg .. " (b)")
end

L.OnLoad()

-- 1) plain tap toggles fixed length recording on, then off.
mock.reset()
L.HandleMIDICC(0, 30, 127)
L.HandleMIDICC(0, 30, 0)
assert_eq(mock.count("SetUserSetting"), 1, "tap on: one SetUserSetting")
local sets = mock.find("SetUserSetting")
assert_eq(sets[1].args[1], "fixedLengthRecording", "tap on key")
assert_eq(sets[1].args[2], 1, "tap on value 1")
assert_eq(lastLog(), "LaunchpadProMK3: fixed length: on", "tap on logged")
assert_eq(L.STATE().fixedLength.on, true, "STATE on after tap on")
ledIs(30, 0, 127, 0, "LED 30 green while on")
L.HandleMIDICC(0, 30, 127)
L.HandleMIDICC(0, 30, 0)
sets = mock.find("SetUserSetting")
assert_eq(#sets, 2, "tap off: second SetUserSetting")
assert_eq(sets[2].args[1], "fixedLengthRecording", "tap off key")
assert_eq(sets[2].args[2], 0, "tap off value 0")
assert_eq(lastLog(), "LaunchpadProMK3: fixed length: off", "tap off logged")
assert_eq(L.STATE().fixedLength.on, false, "STATE off after tap off")
ledIs(30, 12, 12, 12, "LED 30 dim while off")

-- 2) hold: 6 timer ticks (50 ms each) open the selector on the grid.
local setsBefore = mock.count("SetUserSetting")
L.HandleMIDICC(0, 30, 127)
for _ = 1, 5 do
	L.HandleTimer()
end
assert_eq(L.STATE().fixedLength.held, false, "5 ticks: selector not open yet")
L.HandleTimer()
assert_eq(L.STATE().fixedLength.held, true, "6 ticks: selector open")
assert_eq(mock.count("SetUserSetting"), setsBefore, "hold sends no SetUserSetting")
-- default bars = 4: notes 31-34 (row 5, cols 0-3) orange, 35-38 dim
for col = 0, 3 do
	ledIs(31 + col, 127, 60, 0, "bars col " .. col .. " orange")
end
for col = 4, 7 do
	ledIs(31 + col, 12, 12, 12, "bars col " .. col .. " dim")
end
ledIs(61, 0, 127, 127, "record launch col 0 cyan")

-- 3) selector presses set the MPC settings and STATE mirrors them.
-- note 34 = row 5 col 3: bars 4; picking bars also switches the toggle on.
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 34, 100)
sets = mock.find("SetUserSetting")
assert_eq(#sets, setsBefore + 2, "bar press sends two settings")
assert_eq(sets[setsBefore + 1].args[1], "NewClip.DefaultLengthBars", "bar press key")
assert_eq(sets[setsBefore + 1].args[2], 4, "bar press value 4")
assert_eq(sets[setsBefore + 2].args[1], "fixedLengthRecording", "bar press toggles on")
assert_eq(sets[setsBefore + 2].args[2], 1, "bar press toggle value 1")
assert_eq(L.STATE().fixedLength.bars, 4, "STATE bars 4")
assert_eq(L.STATE().fixedLength.on, true, "STATE on after bar press")
-- note 64 = row 2 col 3: clipRecordLaunch = 3
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 64, 100)
sets = mock.find("SetUserSetting")
assert_eq(#sets, setsBefore + 1, "launch press sends one setting")
assert_eq(sets[setsBefore + 1].args[1], "clipRecordLaunch", "launch press key")
assert_eq(sets[setsBefore + 1].args[2], 3, "launch press value 3")
assert_eq(L.STATE().fixedLength.launch, 3, "STATE launch 3")
ledIs(64, 0, 127, 127, "launch col 3 lit cyan")
ledIs(61, 12, 12, 12, "launch col 0 dim after moving to col 3")
-- note 52 = row 3 col 1: clipRecordTo = 1 (row 3 only binds cols 0-1)
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 52, 100)
sets = mock.find("SetUserSetting")
assert_eq(#sets, setsBefore + 1, "record-to press sends one setting")
assert_eq(sets[setsBefore + 1].args[1], "clipRecordTo", "record-to press key")
assert_eq(sets[setsBefore + 1].args[2], 1, "record-to press value 1")
assert_eq(L.STATE().fixedLength.to, 1, "STATE to 1")
ledIs(52, 0, 127, 0, "record-to col 1 lit green")
ledIs(51, 12, 12, 12, "record-to col 0 dim after moving to col 1")
-- note 53 = row 3 col 2 lies outside the 2-column row: a no-op
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 53, 100)
assert_eq(mock.count("SetUserSetting"), setsBefore, "row 3 col 2 is a dead zone")
assert_eq(L.STATE().fixedLength.to, 1, "STATE to unchanged by the dead zone")
-- note 41 = row 4 col 0: recArmMode = 0
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 41, 100)
sets = mock.find("SetUserSetting")
assert_eq(#sets, setsBefore + 1, "arm press sends one setting")
assert_eq(sets[setsBefore + 1].args[1], "recArmMode", "arm press key")
assert_eq(sets[setsBefore + 1].args[2], 0, "arm press value 0")
assert_eq(L.STATE().fixedLength.arm, 0, "STATE arm 0")
-- note 42 = row 4 col 1: recArmMode = 1
L.HandleMIDINoteOn(0, 42, 100)
sets = mock.find("SetUserSetting")
assert_eq(sets[#sets].args[1], "recArmMode", "arm col 1 key")
assert_eq(sets[#sets].args[2], 1, "arm col 1 value 1")
assert_eq(L.STATE().fixedLength.arm, 1, "STATE arm 1")
ledIs(42, 127, 0, 127, "arm col 1 lit magenta")
ledIs(41, 12, 12, 12, "arm col 0 dim after moving to col 1")

-- 4) releasing CC 30 closes the selector and repaints the clip grid.
L.HandleMIDICC(0, 30, 0)
assert_eq(L.STATE().fixedLength.held, false, "release clears held")
ledIs(31, 127, 0, 0, "clip grid repainted: stopped slot red")
ledIs(61, 127, 0, 0, "clip grid repainted on row 2")

-- 5) Shift + CC 30 still cycles the automation filter (no toggle).
setsBefore = mock.count("SetUserSetting")
L.HandleMIDICC(0, 90, 127)
L.HandleMIDICC(0, 30, 127)
L.HandleMIDICC(0, 30, 0)
L.HandleMIDICC(0, 90, 0)
assert_eq(mock.count("SetUserSetting"), setsBefore, "Shift + CC 30 never calls SetUserSetting")
assert_eq(mock.count("AdvanceGlobalAutomationFilterType"), 1, "Shift + CC 30 cycles the filter")
assert_eq(lastLog(), "LaunchpadProMK3: automation filter: cycled", "filter cycle logged")

-- 6) degrade: missing engine.SetUserSetting logs once and never crashes.
local savedEngine = mock.mpc.engine
mock.mpc.engine = nil
setsBefore = mock.count("SetUserSetting")
L.HandleMIDICC(0, 30, 127)
L.HandleMIDICC(0, 30, 0)
assert_eq(mock.count("SetUserSetting"), setsBefore, "no SetUserSetting without engine")
assert_eq(
	logCount("LaunchpadProMK3: fixed length unavailable: engine.SetUserSetting missing"),
	1,
	"degrade logged exactly once"
)
assert_eq(L.STATE().fixedLength.held, false, "degrade leaves the selector closed")
mock.mpc.engine = savedEngine

-- 7) precedence: the volume menu keeps the grid even while CC 30 is held.
L.HandleMIDICC(0, 30, 127)
L.HandleMIDICC(0, 4, 127)
for _ = 1, 6 do
	L.HandleTimer()
end
assert_eq(L.STATE().fixedLength.held, true, "hold while the volume menu is open")
assert_eq(L.STATE().adjustMode, "volume", "volume menu open")
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 34, 100) -- row 5 col 3 would be "4 bars" in the selector
assert_eq(mock.count("SetUserSetting"), setsBefore, "volume menu pad sends no fixed-length setting")
assert_eq(lastLog(), "LaunchpadProMK3: Volume track 3 = 0.224", "pad went to the fader path")
assert_eq(mock.tracks[3].Volume.value, 10 ^ ((-20 - 6) / 40), "volume fader value from row 5")
L.HandleMIDICC(0, 30, 0)
assert_eq(L.STATE().fixedLength.held, false, "release after the volume-menu hold")
L.HandleMIDICC(0, 4, 127) -- close the volume menu
assert_eq(L.STATE().adjustMode, nil, "volume menu closed")

-- 8) precedence: the tempo page (Shift + CC 7) also outranks the selector.
L.HandleMIDICC(0, 30, 127)
L.HandleMIDICC(0, 90, 127)
L.HandleMIDICC(0, 7, 127)
for _ = 1, 6 do
	L.HandleTimer()
end
assert_eq(L.STATE().tempoMode, true, "tempo page open")
assert_eq(L.STATE().fixedLength.held, true, "hold while the tempo page is open")
setsBefore = mock.count("SetUserSetting")
L.HandleMIDINoteOn(0, 34, 100)
assert_eq(mock.count("SetUserSetting"), setsBefore, "tempo page pad sends no fixed-length setting")
assert_eq(L.STATE().fixedLength.bars, 4, "bars unchanged by the tempo-page pad press")
L.HandleMIDICC(0, 90, 0)
L.HandleMIDICC(0, 30, 0)
assert_eq(L.STATE().fixedLength.held, false, "release after the tempo-page hold")

L.OnUnload()
_G.print = realPrint
print("test-fixed-length: PASS")
