-- Messages in the game's own HUD instead of text in the middle. Only when that is not there: as a subtitle.
local M={}
-- What you see or hear anyway needs no words.
local QUIET={"Music off.","Music: ","Fishing rod in hand","Getting the fishing rod","Rested aboard"}
function M.quiet(s) for _,q in QUIET do if string.sub(s,1,#q)==q then return true end end return false end
function M.new()
    local Lang=require("yl_lang")
    local S={}
    local id,sub
    function S.clear()
        if id then pcall(vise.gameui.cancel,id) end
        if sub then pcall(vise.subtitle.clear,sub) end
        id,sub=nil,nil
    end
    function S.show(s,seconds)
        S.clear()
        if not s or M.quiet(s) then return end
        local who,text=string.match(s,"^(Captain): (.+)$")
        text=text or s
        text=Lang.t(text)
        text=string.upper(string.sub(text,1,1))..string.sub(text,2)
        local ui=vise.gameui
        if ui and ui.notice then
            local ok,n=pcall(ui.notice,"tip",if who then Lang.t(who) else "",text,nil,seconds or 4)
            if ok and type(n)=="number" then id=n return end
        end
        sub=vise.subtitle.show(Lang.plain(s),(seconds or 4)*1000)
    end
    return S
end
return M
