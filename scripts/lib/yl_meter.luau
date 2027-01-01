-- Which script causes the hitches? The game times them all; this writes down the peaks now and then.
local M={EVERY=300,PEAK=12}
function M.new(perf,log)
    local at,from
    return function(now)
        if not perf then return end
        if not at then
            pcall(perf.reset) -- loading itself does not count
            at,from=now+60,now
            return
        end
        if now<at then return end
        local ok,err=pcall(function()
            local list={}
            for _,s in perf.stats().scripts do if s.max_ms>=M.PEAK then table.insert(list,s) end end
            table.sort(list,function(a,b) return a.max_ms>b.max_ms end)
            local words={}
            for i=1,math.min(4,#list) do words[i]=string.format("%s %.0f (usually %.2f)",tostring(list[i].name),list[i].max_ms,list[i].avg_ms) end
            if #words>0 then log(string.format("peaks in %.0f s, in ms: %s",now-from,table.concat(words,", "))) end
            perf.reset()
        end)
        if not ok then perf=nil log("no times per script: "..tostring(err)) end
        at,from=now+M.EVERY,now
    end
end
return M
