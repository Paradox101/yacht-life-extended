--!nonstrict
-- Startscherm 1.3: kies na het opstarten waar je begint. Staat uit, tot je het in de app van het jacht aanzet.
local SECONDEN = nil -- aftellen tot de automatische keuze; nil = wachten tot je zelf kiest
local Kern = require("slaapplek_kern")
local Scherm = require("slaapplek_scherm")
local Huizen = require("slaapplek_huizen")
local UI = require("yl_lang").kit(require("ui_kit"))
local Kamp = require("yl_camp")
local Notice = require("yl_notice").new()
local N = vise.native.call
local eigen, jacht = {}, nil
local open, alpha, nadraai = nil, 0, 0
local clips = {}
for _, who in { "jason", "lucia" } do
	local solo = { "bed_rest_idle", "bed_rest_idle_phone", "stand_to_bed_rest_lf", "stand_to_bed_rest_lf_phone" }
	for _, l in { "a", "b", "c", "d", "e", "f", "i", "j" } do
		table.insert(solo, "bed_rest_idle_" .. l)
		table.insert(solo, "bed_rest_idle_" .. l .. "_phone")
	end
	local two = { "couple_rest_base", "pla_rest_bud_sleep_base", "a_pose_base", "a_pose_alt_base", "pla_join_a_pose_lf",
		"pla_join_rest_bud_sleep_lf", "pla_join_bud_rest_lf", "couple_rest_to_a_pose" }
	for mode, list in { solo = solo, partner = two } do
		local names = {}
		for i, id in ipairs(list) do names[i] = id .. "_" .. who end
		for ch = 1, 5 do clips["scripted@safehouse@bed@ch" .. ch .. "_safehouse@" .. mode .. "@" .. who] = names end
	end
end
local previous = vise.hot and vise.hot.take()
local aan = false
do local ok, v = pcall(vise.storage.get, "aan") aan = ok and v == true end
-- Immersive Camping praat met zijn plugin zolang je in de camper ligt: dat is hier te horen.
local camping = -1e9
local S
local function time() return N("MISC::GET_GAME_TIMER", "->i32") / 1000 end
S = Kern.new({
	N = N, valid = vise.native.handle_valid, fresh = previous == nil and aan, aan = function() return aan end,
	camping = function(now) return now - camping < 3 end,
	load = function() local ok, v = pcall(vise.storage.get, "plek") return ok and v or nil end,
	save = function(q) pcall(vise.storage.set, "plek", q) end,
	land = function(camper) pcall(vise.events.emit, "slaapplek_land", { land = true, camper = camper == true }) end,
	vraag = function() pcall(vise.events.emit, "slaapplek_vraag", { vraag = true }) end,
	kies = function(spot, hier)
		local rij, sel = Scherm.keuzes(spot, hier, Huizen, eigen, jacht, Kamp.near(hier.x, hier.y, hier.z))
		if #rij < 2 then return end
		vise.log("[Slaapplek] startscherm met " .. #rij .. " keuzes")
		open = Scherm.open(UI, rij, sel, SECONDEN, function(k)
			open = nil
			vise.log("[Slaapplek] gekozen: " .. (if k then k.naam else "blijf staan"))
			if not k then return end
			if k.id == "jacht" then pcall(vise.events.emit, "slaapplek_naar_jacht", { ga = true })
			elseif k.q then S.naar(N("PLAYER::PLAYER_PED_ID", "->h"), k.q, time()) end
		end)
	end,
	log = function(s) vise.log("[Slaapplek] " .. s) end,
	say = function(s) Notice.show(s) end,
	phone = function() return vise.gameui.phone.is_open() end,
	resting = function(p)
		if not vise.anim then return false end
		for dict, list in clips do
			if vise.anim.has_dict_loaded(dict) then
				for _, c in list do if vise.anim.is_playing(p, dict, c) then return true end end
			end
		end
		return false
	end,
})
if vise.hot then vise.hot.keep(function() return { geladen = true } end) end
vise.events.on("camp_life:scene", function(d) if type(d) == "table" and d.q ~= "running 7" then camping = time() end end)
-- De app vraagt hoe het staat (zonder zet) of zet het om.
vise.events.on("slaapplek_scherm", function(d)
	if type(d) ~= "table" then return end
	if type(d.zet) == "boolean" then
		aan = d.zet
		pcall(vise.storage.set, "aan", aan)
		vise.log("[Slaapplek] startscherm " .. (if aan then "aan" else "uit"))
	end
	vise.events.emit("slaapplek_stand", { aan = aan })
end)
vise.events.on("slaapplek_jacht", function() S.yacht(time()) end)
-- Homestead's own list (from the plugin): homes that a newer Homestead adds come along by themselves.
vise.events.on("slaapplek_lijst", function(d) if type(d) == "table" then Scherm.aanvullen(Huizen, d.lijst) end end)
vise.events.on("slaapplek_huizen", function(d) if type(d) == "table" and type(d.huizen) == "table" then eigen = d.huizen end end)
vise.events.on("slaapplek_jacht_status", function(d) if type(d) == "table" and d.naam then jacht = tostring(d.naam) end end)
-- Zwart beeld tijdens de verplaatsing, zodat je de wereld niet ziet laden.
UI.hud(function(dt)
	alpha += math.clamp((if S.dark() then 1 else 0) - alpha, -dt * 2, dt * 3)
	if alpha > 0 then UI.draw.rect(0, 0, UI.draw.width(), 1080, { 0, 0, 0, alpha }) end
end)
local wait, lastError = 0, nil
vise.on_tick(function(dt)
	if not vise.native.available() then return end
	if open or S.busy() or alpha > 0 then nadraai = 1.5 end
	if nadraai > 0 then
		nadraai -= dt or 0
		pcall(UI.tick, dt)
	end
	if open then return end
	wait -= dt or 0
	if (wait > 0 and not S.busy()) then return end
	wait = 0.25
	local ok, err = pcall(function() S.tick(N("PLAYER::PLAYER_PED_ID", "->h"), time()) end)
	if not ok and tostring(err) ~= lastError then lastError = tostring(err) vise.log("[Slaapplek] fout: " .. lastError) end
end)
vise.on_unload(function() pcall(S.stop) if open then pcall(UI.close_all) end end)
vise.log("[Slaapplek] 1.3 geladen, startscherm " .. (if aan then "aan" else "uit"))
