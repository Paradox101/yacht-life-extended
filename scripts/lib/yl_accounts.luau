-- Paying and writing down what you own belong together: both, or neither.
local A={}
local ACCOUNT=0x545AA73A
-- Changes the balance and returns what it is then; nil when the bank does not answer.
local function bank(change)
    local ok,left=pcall(vise.native.call,"VISE::_ADD_CASH","u32,i64->i64",ACCOUNT,change)
    return if ok and type(left)=="number" and left>=0 then left else nil
end
function A.afford(cost)
    local has=bank(0)
    if not has then return false,"Bank unavailable." end
    return has>=cost,if has>=cost then has else "Insufficient funds."
end
function A.write(profile)
    local ok,done=pcall(vise.storage.set,"berth",profile)
    return ok and done
end
-- cost below zero: money for you. Returns true, or false and why.
function A.transaction(profile,cost)
    local ok,before=A.afford(cost)
    if not ok then return false,before end
    local after=bank(-cost)
    local paid=after==before-cost
    if paid and A.write(profile) then return true end
    local back=after==nil or after==before or bank(before-after)==before
    if not back then
        vise.log("[Leonida Yachts] the money could not be put back")
        return false,"Check your bank balance."
    end
    return false,if paid then "Could not save. Payment reversed." else "Payment failed."
end
return A
