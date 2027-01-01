--!nonstrict
-- The menu: a panel on the left, so the yacht stays in view.
local M = {}
local CREAM, CORAL, PLUM = { 253, 240, 217, 1 }, { 224, 64, 95, 1 }, { 30, 13, 26, 0.88 }
local function soft(c, a) return { c[1], c[2], c[3], a } end
-- o: shop, now(), bank(), buy(), leave()
function M.open(UI, o)
	local D, I, S = UI.draw, UI.input, o.shop
	local V = { blur = false, sel = 1, t = 0, note = nil, note_at = 0 }
	function V.say(s) V.note, V.note_at = s, V.t end
	function V.update(self, dt)
		self.t += dt
		if o.closed() then return false end
		if S.closing or self.t < 0.3 then return true end
		local r = S.rows[self.sel]
		if I.pressed("up") then self.sel = (self.sel - 2) % #S.rows + 1
		elseif I.pressed("down") then self.sel = self.sel % #S.rows + 1
		elseif I.pressed("left") then r.note = nil S.pick(r, -1, o.now())
		elseif I.pressed("right") then r.note = nil S.pick(r, 1, o.now())
		elseif I.pressed("accept") then o.buy()
		elseif I.pressed("alt") then S.revert(o.now())
		elseif I.pressed("back") then o.leave() end
		return true
	end
	function V.draw(self)
		local x, y, w = 60, 70, 600
		local h = 150 + #S.rows * 64 + 150
		D.round_rect(x, y, w, h, 16, PLUM)
		D.text("Mod Shop", x + 30, y + 22, { size = 50, color = CREAM, face = "condensed" })
		D.text("Yacht " .. (o.name or "Dibnah"), x + 30, y + 84, { size = 24, color = soft(CREAM, 0.7) })
		D.rect(x + 30, y + 122, 80, 4, CORAL)
		local ry = y + 142
		for i, r in ipairs(S.rows) do
			local on = i == self.sel
			if on then D.round_rect(x + 14, ry, w - 28, 58, 10, soft(CORAL, 0.9)) end
			D.text(r.title, x + 30, ry + 6, { size = 20, color = soft(CREAM, if on then 0.95 else 0.65) })
			D.text(if r.note then r.note else S.name(r), x + 30, ry + 27, { size = 25, color = CREAM, face = "bold", max_width = w - 220 })
			local side = if S.changed(r) then "$" .. r.price else nil
			if side then D.text(side, x + w - 30, ry + 6, { size = 20, color = CREAM, align = "right", face = "bold" }) end
			if on then D.text(string.format("<  %d / %d  >", r.index, #r.items), x + w - 30, ry + 30, { size = 20, color = CREAM, align = "right" }) end
			ry += 64
		end
		local sum = S.total()
		D.rect(x + 30, ry + 8, w - 60, 2, soft(CREAM, 0.25))
		D.text("Total $" .. sum, x + 30, ry + 22, { size = 30, color = CREAM, face = "bold" })
		local cash = o.bank()
		if cash then D.text("Bank $" .. cash, x + w - 30, ry + 26, { size = 24, color = soft(CREAM, 0.7), align = "right" }) end
		local pad = I.device() == "pad"
		local hint = if self.note and self.t - self.note_at < 4 then self.note
			elseif S.closing then "Putting your old look back..."
			elseif pad then "A  Buy    X  Undo    B  Leave" else "Enter  Buy    Space  Undo    Backspace  Leave"
		D.text(hint, x + 30, ry + 78, { size = 23, color = soft(CREAM, 0.9), face = "bold", max_width = w - 60 })
	end
	UI.focus(V)
	return V
end
-- The button hint at the bottom right: the game does not draw its own for this key at the helm.
function M.hint(UI, pad)
	local D = UI.draw
	local right, y = D.width() - 70, 790
	if pad and D.has_icon("btn_dpad_down") then
		local w, h = D.button_size("btn_dpad_down", 40)
		D.icon("btn_dpad_down", right - 19 - w / 2, y + 19 - h / 2, w, h)
	else
		-- A key with a solid arrow. Only straight bars: the game turns slanted ones the wrong way.
		local ink, x = { 28, 28, 33, 1 }, right - 19
		D.round_rect(right - 38, y, 38, 38, 8, { 249, 249, 249, 1 })
		D.rect(x - 2.5, y + 8, 5, 12, ink)
		for i = 0, 4 do D.rect(x - 10 + 2 * i, y + 19 + 2 * i, 20 - 4 * i, 2.5, ink) end
	end
	for _, o in { { 2, 2 }, { 0, 0 } } do
		D.text("Mod Shop", right - 52 + o[1], y + 4 + o[2], { size = 28, face = "bold", align = "right", color = if o[1] > 0 then { 0, 0, 0, 0.8 } else { 249, 249, 249, 1 } })
	end
end
return M
