--!nonstrict
-- Test met een nagebootst spel; roept geen enkele spelfunctie aan.
local rijen = {}
local function zeg(t) table.insert(rijen, t) end
local Kern = require("slaapplek_kern")
local bad = 0
local function world(o)
	local w = { x = 0, y = 0, z = 5, clock = 600, frozen = false, inside = 1, floor = true, speed = 0, logs = {}, now = 0, moves = 0, land = 0, rest = false, mission = false }
	for k, v in o or {} do w[k] = v end
	local function N(n, _, ...)
		local a = { ... }
		if n == "ENTITY::GET_ENTITY_COORDS" then return w.x, w.y, w.z end
		if n == "ENTITY::GET_ENTITY_HEADING" then return 1 end
		if n == "CLOCK::GET_CLOCK_HOURS" then return math.floor(w.clock / 60) % 24 end
		if n == "CLOCK::GET_CLOCK_MINUTES" then return math.floor(w.clock) % 60 end
		if n == "ENTITY::SET_ENTITY_COORDS_NO_OFFSET" then w.x, w.y, w.z = a[2], a[3], a[4] w.moves += 1 return end
		if n == "ENTITY::FREEZE_ENTITY_POSITION" then w.frozen = a[2] return end
		if n == "ENTITY::GET_ENTITY_SPEED" then return w.speed end
		if n == "0xA3B96F8F322C9361" then return w.inside end
		if n == "PLAYER::GET_PLAYER_WANTED_LEVEL" then return 0 end
		if n == "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE" then return 1 end
		if n == "SHAPETEST::GET_SHAPE_TEST_RESULT" then buffer.writei32(a[2], 0, w.floor and 1 or 0) return 2 end
		if n == "VISE::_IS_MISSION_ACTIVE" then return w.mission end
		if n == "PED::IS_PED_ON_FOOT" or n == "CAMERA::IS_SCREEN_FADED_IN" or n == "STREAMING::LOAD_SCENE_START_SPHERE" or n == "STREAMING::IS_LOAD_SCENE_LOADED" then return true end
		return false
	end
	w.S = Kern.new({ N = N, valid = function() return true end, fresh = w.fresh ~= false, load = function() return w.saved end, save = function(q) w.saved = q end,
		land = function() w.land += 1 end, vraag = function() end, kies = function(q) w.gekozen = true if q and not q.jacht then w.S.naar("ped", q, w.now) end end, log = function(s) table.insert(w.logs, s) end, say = function() end, phone = function() return false end, resting = function() return w.rest end })
	function w.run(s) for _ = 1, math.floor(s * 4) do w.now += 0.25 w.clock += 0.125 w.S.tick("ped", w.now) end end
	return w
end
local function check(n, ok, w) if not ok then bad += 1 end zeg("[slaaptest] " .. (ok and "OK   " or "FOUT ") .. n .. (ok and "" or " | " .. table.concat(w.logs, "; "))) end
local w = world() w.run(30) w.clock += 480 w.run(5) check("slapen binnen wordt bewaard", w.saved ~= nil and w.saved.x == 0 and w.land == 1, w)
w.speed = 1.2 w.x = 1 w.run(1) check("plek naast het bed", w.saved.x == 1, w)
w = world({ inside = 0 }) w.run(30) w.clock += 480 w.run(5) check("klok verzetten buiten telt niet", w.saved == nil, w)
w = world({ inside = 0, rest = true }) w.run(30) w.clock += 480 w.run(5) check("bed-animatie telt wel", w.saved ~= nil, w)
w = world() w.run(60) check("gewone tijd telt niet", w.saved == nil, w)
w = world() w.run(30) w.mission = true w.run(1) w.clock += 480 w.run(1) w.mission = false w.run(5) check("missie telt niet", w.saved == nil, w)
w = world() w.run(30) w.clock += 480 w.run(1) w.S.yacht(w.now) w.run(8) check("jacht gaat voor", w.saved.jacht == true and w.land == 0, w)
w = world({ saved = { x = 500, y = 50, z = 9, h = 2 } }) w.run(15) check("start op slaapplek", w.x == 500 and w.z == 9 and not w.frozen and w.moves == 1, w)
w.x = 0 w.run(20) check("maar een keer per start", w.x == 0, w)
w = world({ saved = { x = 500, y = 50, z = 9 }, floor = false }) w.run(40) check("geen vloer: terug", w.x == 0 and not w.frozen, w)
w = world({ saved = { x = 500, y = 50, z = 9 }, fresh = false }) w.run(20) check("herladen verplaatst niet", w.x == 0, w)
w = world({ saved = { jacht = true } }) w.run(20) check("jacht: Leonida Yachts regelt het", w.moves == 0, w)
w = world() w.run(20) check("zonder slaapplek toch startscherm", w.gekozen == true and w.moves == 0, w)
local Sch, H = require("slaapplek_scherm"), require("slaapplek_huizen")
local mijn = { "4c4e5260", "ffb7abc1", "7260b9a4" }
local r, s = Sch.keuzes({ x = -1958, y = 7044, z = 48 }, nil, H, mijn, nil)
check("keuzes: slaapplek eerst", #r == 4 and s == 1 and r[1].beeld == "7260b9a4" and r[4].id == "hier", w)
local r2, s2 = Sch.keuzes({ jacht = true }, nil, H, mijn, "Dibnah")
check("keuzes: jacht laatst geslapen", s2 == 1 and r2[1].id == "jacht" and r2[1].label ~= nil, w)
local r3, s3 = Sch.keuzes(nil, nil, H, mijn, nil)
check("keuzes: nooit geslapen = blijf hier", s3 == 4 and r3[4].id == "hier", w)
-- Scherm: nagebootste teken- en invoerlaag; de tekenopdrachten gaan naar het log voor een voorbeeld.
local press, out, dump = {}, nil, false
local I = { pressed = function(a) return press[a] == true end, device = function() return "keyboard" end }
local Dr = setmetatable({}, { __index = function(_, k) return function(...)
	if k == "width" then return 1920 elseif k == "measure" then return #(...) * 10 elseif k == "picture" then return { name = (...), key = "x" } end
	if dump then local a = { ... } if k == "image" then a[1] = a[1].name end table.insert(out, { k, a }) end
	return 0, 0
end end })
local U = { draw = Dr, input = I, focus = function() end }
local got = "-"
local function scherm(rij, sel) got = "-" press = {} return Sch.open(U, rij, sel, 20, function(k) got = k and k.id or "niets" end) end
local v = scherm(r, 1) for _ = 1, 82 do if not v:update(0.25) then break end end check("aftellen kiest slaapplek", got == "slaap", w)
v = scherm(r, 1) v:update(0.5) press = { right = true } v:update(0.1) press = {} for _ = 1, 200 do v:update(0.25) end check("zelf kiezen stopt aftellen", got == "-" and v.sel == 2, w)
press = { accept = true } v:update(0.1) check("bevestigen", got == "4c4e5260", w)
v = scherm(r, 1) v:update(0.5) press = { back = true } check("terug = blijf staan", v:update(0.1) == false and got == "niets", w)
v = scherm(r, 1) v:update(0.5) for _ = 1, 20 do v:update(0.05) end out, dump = {}, true v:draw() dump = false
zeg("[slaaptest] klaar, fouten: " .. bad)
local function js(v) if type(v) == "table" then local t = {} for _, x in ipairs(v) do table.insert(t, js(x)) end if v.size then return string.format('{"size":%d,"face":"%s","color":%s}', v.size, v.face or "plain", js(v.color)) end return "[" .. table.concat(t, ",") .. "]" elseif type(v) == "number" then return string.format("%.3f", v) end return '"' .. tostring(v) .. '"' end
for _, o in out do zeg("[teken] " .. js(o)) end
local i = 0
vise.on_tick(function() for _ = 1, 8 do i += 1 if rijen[i] then vise.log(rijen[i]) end end end)
