-- The game's own clothes menu, opened aboard. The plugin yacht-wardrobe.asi speaks to it; every question is an event, and
-- the answer comes a moment later.
local F=require("yl_fleet")
local I=require("yl_interior")
local G=require("yl_guest")
local N=vise.native.call
local W={}
local FREE,BUSY=1,2 -- what the plugin says of it
local LOW,HIGH=.74,1.18 -- your middle above the floor, when you stand
local AHEAD,UP=2.712,-.351 -- where its camera stands, seen from you
local open=nil -- {p, h, model, who, id, start, step, at, x, y, z, hd}
local warm=nil -- made ready while you still turn to it: {start, again, said, ready, tries}
local state,heard=nil,0 -- last answer, and how many there have been
local asked={p=nil,again=0}
local quiet=0
local cell=buffer.create(4)
local function bits(v) buffer.writef32(cell,0,v) return buffer.readu32(cell,0) end
local function pair(a,b) return string.format("%X%08X",bits(b),bits(a)) end
local function ask(q) vise.events.emit("yacht_wardrobe",{q=q}) end
if vise.events then
    vise.events.on("yacht_wardrobe_says",function(d)
        if type(d)~="table" then return end
        local good=type(d.r)=="string" and d.r~="no"
        if d.q=="ready" then state,heard=tonumber(d.s),heard+1
        elseif warm and not open and d.q=="prepare" then warm.said=if not good then "no" elseif d.r=="0" then "wait" else "yes"
        elseif open and d.q==open.step then open.said=if not good then "no" elseif d.r=="0" then "wait" else "yes" end
    end)
end
function W.ready(p,now)
    if open or not vise.events or now<quiet or not N("CAMERA::IS_SCREEN_FADED_IN","->b") or not N("PED::IS_PED_ON_FOOT","h->b",p) then return false end
    if asked.p~=p then state=nil end
    if asked.p~=p or now>=asked.again then
        asked.p,asked.again=p,now+.35
        ask("ready")
    end
    return state==FREE
end
-- Who came along with you stays where they are, or they walk into the picture. Not when they are in it already.
function W.waitOutside(p,who,h,id)
    local q=who and G.partner(p,who)
    if not q or not F.aboard(h,q) or not G.ready(p,q) then return end
    local at=I.layout[id].closet
    if not at then return end
    local x,y=I.relative(h,q)
    local inside=F.distance(x,y,at[1],at[2])<1.6 or (id=="dibnah" and y> -5.7 and y< -1.3) or (id=="calder" and y> -3.4 and y<1.34)
    if not inside then G.hold(q) end
end
-- A question can get lost when there is another one; without an answer it is asked again.
local function question(o,q,now)
    o.question,o.again=q,now+.2
    ask(q)
end
local function no(why) vise.log("[Leonida Yachts] wardrobe: stopped, "..why) end
local opening
-- Every tick while you turn. Making it ready takes the game a few tries; this way that costs no extra time.
function W.warm(now)
    warm=warm or {start=now,again=0,tries=0}
    local w=warm
    local said=w.said
    w.said=nil
    if said=="yes" then w.ready=w.ready or now elseif said then w.again=now+.08 end
    if not w.ready and now>=w.again then
        w.again,w.tries=now+.3,w.tries+1
        ask("prepare")
    end
end
-- It is not opened after all.
function W.cool()
    if warm and not open then ask("release") end
    warm=nil
end
local function stopped(why)
    no(why)
    W.cool()
end
function W.open(p,now,h,id,who)
    if open or state~=FREE then return stopped("not ready, state "..tostring(state)) end
    local no=stopped
    if not N("ENTITY::IS_ENTITY_VISIBLE","h->b",h) then return no("the yacht is out of sight") end
    local x,y=I.relative(h,p)
    local floor=I.layout[id].floor
    if not I.surface(h,p,x,y,floor,.62) then return no(string.format("no free floor at %.2f %.2f",x,y)) end
    local _,_,below=F.offset(h,x,y,floor)
    local a,b,c=F.at(p)
    if c-below<LOW or c-below>HIGH then return no(string.format("height %.2f",c-below)) end
    open={p=p,h=h,model=vise.mm3_64(id),who=who,id=id,start=now,stay=now,step="prepare",at=now,x=a,y=b,z=below,hd=F.heading(p)}
    local w=warm
    warm=nil
    open.turned=if w then now-w.start else 0
    if w and w.ready then
        open.tries,open.said=w.tries,"yes"
        opening(open,now)
    else question(open,"prepare",now) end
end
-- First made ready, which can take a few tries, then opened.
function opening(o,now)
    local said=o.said
    o.said=nil
    if said=="yes" and o.step=="prepare" then
        o.step,o.at="open",now
        question(o,string.format("open %s %X %X %X %s %X",pair(o.x,o.y),bits(o.z),bits(o.hd),o.who,pair(0,AHEAD),bits(UP)),now)
    elseif said=="yes" then
        o.step,o.look,o.opened,state="up",now+1.6,now,nil
        o.at=o.look
    elseif said=="wait" and o.step=="prepare" and now-o.start<3 then o.at,o.again=now,now+.08
    elseif said or now-o.at>3 or now-o.start>8 then
        ask("release")
        no("the game does not open it ("..o.step..", "..tostring(said)..")")
        open,quiet=nil,now+2
    elseif now>=o.again then question(o,o.question,now) end
end
-- While it is open. Setting up its camera it clears away what is near, and that can be the yacht.
function W.tick(p,now,h)
    local o=open
    if not o then return false end
    if h~=o.h or p~=o.p or not F.live(h,o.model) then
        if o.step~="up" then ask("release") end
        open=nil
        return false
    end
    if now-o.start<4 and not N("ENTITY::IS_ENTITY_VISIBLE","h->b",h) then N("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true) end
    if now>=o.stay then
        o.stay=now+2.35
        W.waitOutside(p,o.who,h,o.id)
    end
    if o.step~="up" then
        opening(o,now)
        return open~=nil
    end
    -- Once its page is there the game hides you and shows a copy.
    if not o.seen and N("ENTITY::IS_ENTITY_VISIBLE","h->b",p)==false then
        o.seen=true
        vise.log(string.format("[Leonida Yachts] wardrobe: turning %.1f s, made ready %.1f s, page after %.1f s more",o.turned,o.opened-o.start,now-o.opened))
    end
    if now<o.look then return true end
    o.look=now+.2
    if heard~=o.heard then o.heard,o.at=heard,now end
    ask("ready")
    if state==nil and now-o.at<3 then return true end -- no answer yet
    if not o.told then
        o.told=true
        vise.log("[Leonida Yachts] wardrobe: the page is "..(if state==BUSY then "up" else "not up, state "..tostring(state)))
    end
    if state==BUSY and now-o.at<3 then return true end
    vise.log(string.format("[Leonida Yachts] wardrobe: over after %.1f s",now-o.start))
    open,quiet=nil,now+.55
    return false
end
return W
