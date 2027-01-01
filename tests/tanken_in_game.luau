--!nonstrict
local K = require("jacht_tanken_kern")
local w, rows = nil, {}
local function make(o)
	w = { car = true, anchor = true, pump = true, model = "dibnah", wheel = "ped", v = 0, press = false, tank = 20, cap = 100, text = nil, now = 0, cash = 1000, sets = 0, hits = 0 }
	for k, v in o or {} do w[k] = v end
	w.S = K.new({ valid = function(h) return h ~= nil end, boat = function(m) return if m == "dibnah" then { full = 500, yacht = true, range = 35 } elseif m == "speedboat" then { range = 15 } else nil end, unit = 2, pumps = { pump = true }, seconds = 5,
		log = function() end, say = function(s) w.said = s end, found = function(q) w.hits += 1 w.at = q end, tank = function() return w.cap, w.tank end,
		bank = function(d) if w.broken and d ~= 0 then return nil end w.cash += d return w.cash end,
		prompt = function(t) w.text = t local d = t ~= nil and w.press if d then w.press = false end return d end,
		N = function(n, _, ...)
			local a, b = ...
			if n == "ENTITY::DOES_ENTITY_EXIST" then return true elseif n == "ENTITY::GET_ENTITY_COORDS" then return (if a == "boat" then w.bx or 7 else 7), 8, 9 elseif n == "ITEMSETS::CREATE_ITEMSET" then w.sets += 1 return 1 elseif n == "ITEMSETS::DESTROY_ITEMSET" then w.sets -= 1
			elseif n == "ITEMSETS::IS_ITEMSET_VALID" then return true elseif n == "ITEMSETS::GET_ITEMSET_SIZE" then return if w.pump then 2 else 1
			elseif n == "ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET" then return a elseif n == "MISC::_GET_OBJECT_FROM_INDEXED_ITEM" then return if a == 1 then "p" else "chair"
			elseif n == "PED::IS_PED_IN_ANY_VEHICLE" then return w.car elseif n == "PED::GET_VEHICLE_PED_IS_USING" then return "boat"
			elseif n == "ENTITY::GET_ENTITY_MODEL" then return if a == "p" then "pump" elseif a == "chair" then "chair" else w.model
			elseif n == "VEHICLE::GET_PED_IN_VEHICLE_SEAT" then return w.wheel elseif n == "VEHICLE::IS_BOAT_ANCHORED" then return w.anchor elseif n == "ENTITY::GET_ENTITY_SPEED" then return w.v
			elseif n == "VEHICLE::_SET_PETROL_LEVEL_FRACTION" then if not w.stuck then w.tank = b * w.cap end end
			return nil
		end })
end
local function run(s) for _ = 1, s * 10 do w.now += 0.1 w.S.tick("ped", w.now) end end
local function c(n, ok) table.insert(rows, (ok and "OK   " or "FAIL ") .. n) end
make({ tank = 50, wheel = "captain", car = false }) run(2) c("captain at the helm: no prompt", w.text == nil)
w.S.fill("boat", w.now) run(12) c("captain fills up, paid from the bank", w.tank >= 98 and w.cash == 750 and w.text == nil and not w.S.ordered())
make({ tank = 50, car = false, pump = false }) w.S.fill("boat", w.now) run(30) c("captain, no pump: says so once", w.tank == 50 and w.cash == 1000 and string.find(w.said, "can't get fuel") ~= nil and not w.S.ordered())
make({ tank = 99, car = false }) w.S.fill("boat", w.now) run(3) c("captain, tank full: pays nothing", w.cash == 1000 and not w.S.ordered())
make({ tank = 50, car = false, cash = 0 }) w.S.fill("boat", w.now) run(3) c("captain, no money", w.tank == 50 and not w.S.ordered())
make({ tank = 20, car = false }) w.S.fill("boat", w.now) run(4) w.v = 5 run(2) c("captain sails off halfway: pays what came in", w.cash < 1000 and w.cash > 600 and not w.S.ordered())
make() run(1) c("80% missing costs $400", w.text == "Refuel ($400)") c("station reported with position", w.hits > 0 and w.at.x == 7 and w.at.y == 8)
w.press = true run(1) c("fills gradually with stop prompt", string.find(w.text or "","Stop refueling",1,true)==1 and w.tank > 25 and w.tank < 60 and w.cash == 1000) run(8) c("full, paid once, no prompt", w.tank > 99 and w.cash == 600 and w.text == nil)
make({ tank = 0 }) run(1) c("empty costs $500", w.text == "Refuel ($500)")
make({ tank = 50 }) run(1) c("half costs $250", w.text == "Refuel ($250)") w.tank = 40 run(2) c("price follows the tank", w.text == "Refuel ($300)")
make({ tank = 99 }) run(2) c("full tank: no prompt", w.text == nil)
make({ cap = 0, tank = 0 }) run(2) c("unreadable tank: no prompt", w.text == nil)
make({ pump = false }) run(3) c("no pump", w.text == nil and w.hits == 0) w.pump = true run(2) c("pump appears later", w.text ~= nil)
w.pump = false run(3) c("missed scan keeps the prompt", w.text ~= nil) w.bx = 60 run(3) c("too far from the pump", w.text == nil)
make({ anchor = false }) run(2) c("not docked", w.text == nil)
make({ model = "speedboat", anchor = false }) run(2) c("small boat needs no anchor", w.text == "Refuel ($160)") w.model = "car" run(2) c("not a boat", w.text == nil)
make({ wheel = "other" }) run(2) c("not at the helm", w.text == nil)
make({ car = false }) run(2) c("on foot", w.text == nil)
make() run(1) w.press = true run(2) w.anchor = false run(1) c("leaving: pay only what went in", w.tank > 40 and w.tank < 80 and 1000 - w.cash == math.ceil((w.tank - 20) * 5 - 0.001))
make() run(1) w.press = true run(2) w.press = true run(1) c("stop button", w.tank > 40 and w.tank < 80 and 1000 - w.cash == math.ceil((w.tank - 20) * 5 - 0.001))
make({ cash = 100 }) run(1) w.press = true run(9) c("fills up to your balance", w.tank > 39 and w.tank <= 40.01 and w.cash >= 0 and w.cash <= 2)
make({ cash = 0 }) run(1) w.press = true run(8) c("no money", w.tank == 20 and w.cash == 0)
make({ stuck = true }) run(1) w.press = true run(8) c("tank does not fill: free", w.cash == 1000)
make({ broken = true }) run(1) w.press = true run(8) c("payment failed: tank goes back", math.abs(w.tank - 20) < 0.01 and w.cash == 1000) c("lists cleaned up", w.sets == 0)
local l = {} c("station list", K.add(l, { x = 0, y = 0 }, 60) and not K.add(l, { x = 30, y = 0 }, 60) and K.add(l, { x = 100, y = 0 }, 60) and #l == 2)
c("nearest station", K.nearest(l, 90, 0) == 10 and K.nearest({}, 0, 0) == nil)
local wr = K.warner({ 0.2, 0.1 })
c("warnings once each", wr("a", 0.5) == nil and wr("a", 0.19) == 0.2 and wr("a", 0.18) == nil and wr("a", 0.09) == 0.1 and wr("a", 0.08) == nil and wr("a", 1) == nil and wr("a", 0.2) == 0.2 and wr("b", 0.05) == 0.1)
do
	local lv, saves, sv = { h1 = 60, h2 = 100, h3 = 100 }, 0, {}
	local cur
	local kp = K.keeper({ valid = function() return true end, tank = function(h) cur = h return 100, lv[h] end, log = function() end, save = function() saves += 1 end,
		N = function(_, _, h, f) lv[h] = f * 100 end }, sv, 0.1)
	local own = { dibnah = true }
	kp("dibnah", "h1", own, 0) kp("dibnah", "h1", own, 3) c("tank saved", sv.dibnah == 0.6 and saves == 1)
	lv.h1 = 40 kp("dibnah", "h1", own, 6) kp("dibnah", "h1", own, 9) c("saved only on change", sv.dibnah == 0.4 and saves == 2)
	kp("dibnah", nil, own, 12) kp("dibnah", "h2", own, 15) c("new hull is not saved over", sv.dibnah == 0.4)
	kp("dibnah", "h2", own, 18) c("new hull restored", math.abs(lv.h2 - 40) < 0.01)
	lv.h2 = 1 kp("dibnah", "h2", own, 21) kp("dibnah", "h3", own, 24) kp("dibnah", "h3", own, 27) c("reserve after empty", math.abs(lv.h3 - 10) < 0.01)
	kp(nil, nil, {}, 30) c("sold: forgotten", sv.dibnah == nil)
end
do
	local lv = 90
	local sv = K.saver({ tank = function() return 100, lv end, N = function(_, _, _, f) lv = f * 100 end }, 1 / 3)
	sv("h") for _ = 1, 30 do lv -= 0.3 sv("h") end c("one third consumption", math.abs(lv - 87) < 0.01)
	lv -= 20 sv("h") c("big drop left alone", math.abs(lv - 67) < 0.01)
	lv = 80 sv("h") c("refill left alone", lv == 80)
	sv("h", true) lv = 79.7 sv("h") c("paused while refueling", lv == 79.7)
	lv = 50 sv("other") c("other boat starts fresh", lv == 50)
	sv(nil) lv = 0 sv("h") sv("h") c("empty stays empty", lv == 0)
end
local i = 1
vise.on_tick(function() for _ = 1, 10 do if rows[i] then vise.log("[tanktest] " .. rows[i]) i += 1 end end end)
