--!nonstrict
-- Startscherm in de stijl van Homestead: kaarten met foto's, crème, koraalrood en pruim.
local M = {}
local CREAM, CORAL, PLUM = { 253, 240, 217, 1 }, { 224, 64, 95, 1 }, { 30, 13, 26 }
local CW, CH, GAP = 420, 240, 34
local function soft(c, a) return { c[1], c[2], c[3], a } end

-- Homes from Homestead's own list next to ours. What is not a home with a place and a name does not count.
function M.aanvullen(huizen, lijst)
	if type(lijst) ~= "table" then return end
	for _, h in lijst do
		if type(h) == "table" and type(h.id) == "string" and type(h.naam) == "string" and type(h.x) == "number" and type(h.y) == "number" and type(h.z) == "number" then
			huizen[h.id] = { x = h.x, y = h.y, z = h.z, naam = h.naam }
		end
	end
end

-- De rij kaarten: laatste slaapplek, jacht, eigen huizen, blijf hier. Geeft ook de standaardkeuze.
-- kamp: je kamp (Immersive Camping) staat waar het spel je neerzet; ergens anders beginnen pakt het in.
function M.keuzes(spot, hier, huizen, eigen, jacht, kamp)
	local rij, sel, thuis = {}, nil, nil
	local function bij(q)
		for id, h in huizen do if math.sqrt((h.x - q.x) ^ 2 + (h.y - q.y) ^ 2) < 40 then return id, h.naam end end
	end
	if spot and spot.camper then
		if not kamp then
			table.insert(rij, { id = "slaap", naam = "Your camper", label = "Last slept", beeld = "slaap", q = spot, uitleg = "You start beside your camper." })
			sel = 1
		end
	elseif spot and not spot.jacht then
		local id, naam = bij(spot)
		thuis = id
		table.insert(rij, { id = "slaap", naam = naam or "Last place you slept", label = "Last slept", beeld = id or "slaap", q = spot,
			uitleg = if naam then "You wake up next to your bed at " .. naam .. "." else "You start where you last slept." })
		sel = 1
	end
	if jacht then
		table.insert(rij, { id = "jacht", naam = "Yacht " .. jacht, beeld = "jacht", label = if spot and spot.jacht then "Last slept" else nil,
			uitleg = "You start aboard your yacht." })
		if spot and spot.jacht then sel = #rij end
	end
	for _, id in eigen do
		local h = huizen[id]
		if h and id ~= thuis then table.insert(rij, { id = id, naam = h.naam, beeld = id, q = h, uitleg = "You start at the entrance of " .. h.naam .. "." }) end
	end
	if kamp then
		table.insert(rij, { id = "hier", naam = "Your camp", beeld = "hier", label = if spot and spot.camper then "Last slept" else nil,
			uitleg = "You stay at your camper. Starting somewhere else packs up the camp." })
		return rij, #rij
	end
	table.insert(rij, { id = "hier", naam = "Stay here", beeld = "hier", uitleg = "You stay where the game has placed you." })
	return rij, sel or #rij
end

-- UI: ui_kit. keuzes: { { id, naam, uitleg, beeld } }, sel: eerste keuze, klaar(keuze) bij kiezen.
function M.open(UI, keuzes, sel, seconden, klaar)
	local D, I = UI.draw, UI.input
	local V = { blur = false, sel = sel, pos = sel, t = 0, left = seconden, total = seconden, alpha = 0 }
	local pics = {}
	local function pic(n)
		if pics[n] == nil then pics[n] = D.picture("slaapplek_beelden/" .. n .. ".png") or false end
		return pics[n]
	end
	local function done(k)
		if V.klaar then return end
		V.klaar = true
		klaar(k)
	end
	function V.update(self, dt)
		self.t += dt
		self.alpha = math.min(1, self.t / 0.35)
		local n = self.sel
		if I.pressed("left") then n -= 1 elseif I.pressed("right") then n += 1 end
		if n ~= self.sel then
			self.left = nil -- zelf aan het kiezen: niet meer aftellen
			self.sel = math.clamp(n, 1, #keuzes)
		end
		self.pos += (self.sel - self.pos) * math.min(1, dt * 12)
		if self.t > 0.4 then
			if I.pressed("accept") or I.pressed("alt") then done(keuzes[self.sel]) return false end
			if I.pressed("back") then done(nil) return false end
		end
		if self.left then
			self.left -= dt
			if self.left <= 0 then done(keuzes[self.sel]) return false end
		end
		return true
	end
	function V.draw(self)
		local W, H = D.width(), 1080
		D.set_alpha(self.alpha)
		D.rect(0, 0, W, H, soft(PLUM, 0.72))
		D.shape("fade_down", 0, 0, W, 420, soft(PLUM, 0.85))
		local logo, keys = pic("logo"), pic("sleutels")
		if logo then D.image(logo, 96, 72, 390, 120) end
		if keys then D.image(keys, W - 96 - 144, 56, 144, 190) end
		D.text("Where do you want to start?", 96, 262, { size = 62, color = CREAM, face = "condensed" })
		D.rect(98, 346, 96, 5, CORAL)
		-- Kaarten: links uitgelijnd zolang alles past, anders schuift de rij mee.
		local step = CW + GAP
		local fit = math.max(1, math.floor((W - 192 + GAP) / step))
		local first = math.clamp(self.pos - (fit + 1) / 2, 0, math.max(0, #keuzes - fit))
		local y = 430
		for i, k in ipairs(keuzes) do
			local near = math.max(0, 1 - math.abs(i - self.pos))
			local x = 96 + (i - 1 - first) * step
			if x > -CW and x < W then
				local g = 10 * near
				local px, py, pw, ph = x - g, y - g * CH / CW, CW + 2 * g, CH + 2 * g * CH / CW
				local img = pic(k.beeld)
				if img then D.image(img, px, py, pw, ph, { 255, 255, 255, 0.55 + 0.45 * near })
				else D.round_rect(px, py, pw, ph, 14, { 74, 34, 58, 0.95 }) end
				local rand = pic("rand")
				if near > 0.05 and rand then
					local m = pw / 640 * 24
					D.image(rand, px - m, py - m, pw + 2 * m, ph + 2 * m, { 255, 255, 255, near })
				end
				D.text(k.naam, px + 22, py + ph - 46, { size = 30, color = soft(CREAM, 0.7 + 0.3 * near), face = "bold", max_width = pw - 44 })
				if k.label then
					local w = D.measure(k.label, 20, "bold") + 28
					D.round_rect(px + 16, py + 16, w, 34, 17, CORAL)
					D.text(k.label, px + 30, py + 21, { size = 20, color = CREAM, face = "bold" })
				end
			end
		end
		local k = keuzes[self.sel]
		D.text(k.uitleg, 96, 736, { size = 30, color = CREAM, max_width = W - 192 })
		if self.left then
			D.text(string.format("Starts automatically in %d s", math.max(1, math.ceil(self.left))), 96, 800, { size = 24, color = soft(CREAM, 0.7) })
			D.round_rect(96, 842, 420, 8, 4, soft(CREAM, 0.18))
			D.round_rect(96, 842, math.max(8, 420 * self.left / self.total), 8, 4, CORAL)
		end
		D.rect(96, 962, W - 192, 2, soft(CREAM, 0.2))
		local pad = I.device() == "pad"
		D.text(if pad then "D-pad  Choose      A  Start here      B  Stay here" else "Arrows  Choose      Enter  Start here      Backspace  Stay here",
			96, 988, { size = 26, color = soft(CREAM, 0.85), face = "bold" })
	end
	function V.stop() for n, p in pics do if p and vise.gameui.picture_release then pcall(vise.gameui.picture_release, p.key) end end end
	UI.focus(V)
	return V
end
return M
