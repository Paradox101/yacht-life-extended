-- The other one of the two aboard while you play alone. The game then keeps the real one somewhere far above the map;
-- who walks here is a double of our own. The real one is the game's, and is never touched.
local N=vise.native.call
local F=require("yl_fleet")
local I=require("yl_interior")
local G=require("yl_guest")
local Seats=require("yl_seats")
local M={}
local STANDING={0x240964F6,0xA98783F1,0x68AA60CB}
local PARKED=1000 -- above this the game has put the real one away
local COME,GO=38,60 -- this near to the yacht to appear, this far to go
local me=nil -- {ped, model}
local coming=nil -- asked for: {model, x, y, z, u, v, w (on the yacht), start, before}
local since,said=nil,nil -- since when something is not right, and what was logged about it
local look,again=0,0
local function log(s) vise.log("[Leonida Yachts] partner"..s) end
local function modelOf(p) return N("ENTITY::GET_ENTITY_MODEL","h->u64",p) end
local function real(p) return p==N("PLAYER::PLAYER_PED_ID","->h") or p==N("PLAYER::_GET_PARTNER_PED","->h") end
function M.get() return me and me.ped or nil end
local function leave()
    since=nil
    local m=me
    me=nil
    if not m then return end
    if Seats.busy(m.ped) then Seats.stand(m.ped) end
    if F.matches(m.ped,m.model) and not real(m.ped) and N("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",m.ped) then
        N("PED::DELETE_PED","buf->",buffer.fromstring(m.ped))
    end
end
-- Called off while the partner was still being made: whoever comes then, goes again at once.
local function sweep()
    local c=coming
    for a in F.people(c.x,c.y,c.z,2.1) or {} do
        if c.before[a] or real(a) or not F.live(a,c.model) or not N("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",a) then continue end
        N("PED::DELETE_PED","buf->",buffer.fromstring(a))
        coming=nil
        return
    end
end
function M.clear()
    leave()
    if coming then coming.gone=true sweep() end
end
local function collect(h,now)
    local c=coming
    if not c then return end
    if c.gone then
        sweep()
        if coming and now-c.start>5 then coming=nil end
        return
    end
    for a in F.people(c.x,c.y,c.z,2.1) or {} do
        if c.before[a] or real(a) or not F.live(a,c.model) then continue end
        local x,y=F.at(a)
        if F.distance(x,y,c.x,c.y)>.75 then continue end
        N("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",a,true,false)
        me,coming={ped=a,model=c.model},nil
        N("ENTITY::SET_ENTITY_VISIBLE","h,b->",a,true)
        if F.speed(h)>.65 then -- fastened at once, or the yacht sails away from under them
            Seats.deck(h,a,STANDING,now,{x=c.u,y=c.v,floor=c.w-1})
            log(" comes aboard under way")
        else G.hold(a) end
        return
    end
    if now-c.start>5 then coming=nil end
end
-- Why nobody should be here, and after how many seconds that counts (nil: whoever is aboard stays).
local function objection(h,p,q)
    local mine=modelOf(p)
    local x,y=F.at(h)
    local a,b=F.at(p)
    if F.distance(x,y,a,b)>(if me then GO else COME) then return "you are away from the yacht",10 end
    if me and me.model==mine then return "you play this character",0 end
    if not q then return "no story partner" end
    if G.together(p,q) then return "the real partner is with you",0 end
    if modelOf(q)==mine then return "you play this character",0 end
    local c,d,z=F.at(q)
    local why=if N("ENTITY::IS_ENTITY_VISIBLE","h->b",q) then "the real partner is in the world"
        elseif not N("ENTITY::_IS_ENTITY_FROZEN","h->b",q) then "the real partner is active"
        elseif z<PARKED then "the real partner is not parked" else nil
    return why,if why and z<PARKED and F.distance(c,d,x,y)<150 then 3 else nil
end
local function ask(h,id,p,q,now)
    local plan=I.layout[id]
    local at=plan.guest
    if not I.surface(h,p,at[1],at[2],plan.floor,.83) then return end
    local x,y,z=F.offset(h,at[1],at[2],at[3])
    local before=F.people(x,y,z,2.1)
    if not before then return end
    local kind=modelOf(q)
    for a in before do
        local u,v=F.at(a)
        if F.distance(x,y,u,v)<.86 or F.matches(a,kind) then return end
    end
    if N("VISE::_CREATE_PED","u64,v3,f32->i32",kind,x,y,z,F.heading(h)+at[4])==1 then
        coming={before=before,model=kind,x=x,y=y,z=z,u=at[1],v=at[2],w=at[3],start=now}
    end
end
-- who: whom you play, nil when you cannot do anything now. home: the yacht is where you live.
function M.tick(h,id,p,who,home,now,allow)
    if not coming and who and home and now<look then return end
    look=now+.25
    if not h then
        leave()
        if coming then coming.gone=true collect(nil,now) end
        return
    end
    collect(h,now)
    local q=if who and home then G.actor(p,who) else nil
    local why,after=objection(h,p,q)
    if me and why~=said then
        said=why
        if why then log(": "..why..(if after then "" else ", stays aboard")) end
    end
    if me and not F.live(me.ped,me.model) then
        log(" lost, comes back")
        leave()
        again=now+3
        return
    end
    if why then
        -- The game loses the real one now and then for a moment; that is no reason to go.
        if not me or not after then since=nil return end
        since=since or now
        if now-since>=after then
            log(" leaves the yacht: "..why)
            leave()
        end
        return
    end
    since=nil
    if me and me.model==modelOf(q) then return end
    leave()
    if not allow or coming or now<again or not (F.aboard(h,p) or Seats.busy(p)) then return end
    again=now+7
    ask(h,id,p,q,now)
end
return M
