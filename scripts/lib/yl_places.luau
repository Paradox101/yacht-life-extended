-- Favourite berths. Saved per profile; the captain sails there.
local P={}
P.NAMES={"Home bay","Sunset spot","Party spot","Fishing spot","Beach","City view","Quiet bay","Harbor"}
P.MAX=6
local function num(v,l) return type(v)=="number" and v==v and math.abs(v)<=l end
function P.clean(raw)
    local t={}
    if type(raw)=="table" then for _,q in ipairs(raw) do
        if type(q)=="table" and num(q.x,16000) and num(q.y,16000) and #t<P.MAX then
            local n=if num(q.n,99) then math.floor(q.n) else 1
            table.insert(t,{x=q.x,y=q.y,n=(n-1)%#P.NAMES+1})
        end
    end end
    return t
end
-- A name that is not taken yet.
function P.free(list)
    for n in P.NAMES do
        local used=false
        for _,q in list do if q.n==n then used=true end end
        if not used then return n end
    end
    return 1
end
function P.add(list,x,y)
    if #list>=P.MAX then return "You have six places. Remove one first." end
    for _,q in list do if math.sqrt((q.x-x)^2+(q.y-y)^2)<60 then return "This place is already saved as "..P.NAMES[q.n].."." end end
    table.insert(list,{x=x,y=y,n=P.free(list)})
    return "Saved as "..P.NAMES[list[#list].n].."."
end
-- Beaches with good water off them (places of the game itself); where exactly, the captain sees when he is there.
P.SWIM={{"Ocean Beach",2124,315},{"Crystal Beach",2084,1373},{"Tipsy Palms Beach",586,-2105},{"Wildland Zoo Beach",106,583},{"Catalan Key",43,-1659},
    {"Peacock Bay",-1294,-1640},{"Key Lento",-2179,-5749},{"Key Lento South",-2804,-6301},{"Watson Bay",-4981,-3444}}
function P.swims(x,y,most)
    local t={}
    for _,q in P.SWIM do table.insert(t,{name=q[1],x=q[2],y=q[3],far=math.sqrt((q[2]-x)^2+(q[3]-y)^2)}) end
    table.sort(t,function(a,b) return a.far<b.far end)
    while #t>(most or 5) do table.remove(t) end
    return t
end
-- Where the yacht belongs: the place and the way it lies there.
function P.home(raw)
    if type(raw)=="table" and num(raw.x,16000) and num(raw.y,16000) and num(raw.hd,7) then return {x=raw.x,y=raw.y,hd=raw.hd} end
    return
end
function P.rename(q) q.n=q.n%#P.NAMES+1 end
function P.name(q) return P.NAMES[q.n] end
return P
