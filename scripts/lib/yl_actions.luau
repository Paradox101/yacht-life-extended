-- Our own lines at the lower right, in the game's look: {button, text} each. Whoever shows them passes a table, and
-- what belongs to it is kept there. The texts go under names of our own; those of the game stay as they are.
local N=vise.native.call
local ui=vise.gameui
local Lang=require("yl_lang")
local A={accept=0x5181713D,cancel=0x308588E6,sleep=0xE3BF959B,context=0xD51B784F,up=0x6319DB71,down=0x05CA7C52,left=0xA65EBAB4,right=0xDEB34313}
local LABEL=0x594C3200
-- t.actions: {name, made=the HUD it was made in, rows={{key, label, prompt}}}
function A.clear(t)
    local shown=t.actions
    t.actions=nil
    for _,row in shown and shown.rows or {} do
        -- After the game has rebuilt its HUD the number can be somebody else's.
        if row.prompt and shown.made==ui.generation() and N("HUD::_UI_PROMPT_IS_VALID","i32->b",row.prompt) then N("HUD::_UI_PROMPT_DELETE","i32->",row.prompt) end
        if row.label then ui.text_clear(row.label) end
    end
end
local function line(row,label,text)
    if not ui.text_set(label,Lang.t(text)) then return false end
    row.label=label
    local id=N("HUD::_UI_PROMPT_REGISTER_BEGIN","->i32")
    if not id or id==0 then return false end
    row.prompt=id
    for _,kind in {7,17} do N("HUD::_UI_PROMPT_SET_TYPE","i32,i32->",id,kind) end
    N("HUD::_UI_PROMPT_SET_CONTROL_ACTION","i32,u32->i32",id,row.key)
    N("HUD::_UI_PROMPT_SET_STANDARD_MODE","i32,i32->",id,0)
    N("HUD::UI_PROMPT_SET_TEXT","i32,i32->",id,label)
    N("HUD::_UI_PROMPT_END_REGISTRATION","i32->",id)
    return true
end
-- name: the same as last time means nothing has changed. False when the game cannot show them.
function A.show(t,name,list)
    if not (ui.text_set and ui.generation) then return false end
    local now=ui.generation()
    local shown=t.actions
    if shown and shown.name==name and shown.made==now then return true end
    A.clear(t)
    shown={name=name,made=now,rows={}}
    t.actions=shown
    for i,q in list do
        local row={key=q[1]}
        shown.rows[i]=row
        if not line(row,LABEL+i,q[2]) then A.clear(t) return false end
    end
    return true
end
function A.pressed(t,key)
    for _,row in t.actions and t.actions.rows or {} do
        if row.key==key then return N("HUD::_UI_PROMPT_IS_JUST_PRESSED","i32->b",row.prompt) end
    end
    return false
end
return A
