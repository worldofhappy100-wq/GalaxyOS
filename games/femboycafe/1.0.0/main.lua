local require,module=...
local C=module("logic.lua")()
local View=require("gui.view")
local Files=require("core.files")
local Game={logic=C}
local App={}
App.__index=App
local path="/galaxy/users/cafe.json"
local sections={"Cafe","Orders","Kitchen","Shop","Staff","Wardrobe","Statistics"}

function Game.mount(host)
    local ok,data=pcall(function() return textutils.unserializeJSON(Files.read(path,30000)) end)
    return setmetatable({host=host,d=host.d,data=ok and data or C.new(),page="Cafe",offset=0},App)
end
function App:keepBest() end
function App:frame(now)
    self.phase=math.floor(now)%2
    return false
end
function App:act(success)
    if not success then self.d:notify("Unavailable: stock, cash, or pending orders"); return end
    Files.replace(path,textutils.serializeJSON(self.data),false,true)
    self.d.audio:play("tilesMerge")
end
function App:pages(v)
    local items={}
    for _,name in ipairs(sections) do
        items[#items+1]={name,function() self.page,self.offset=name,0 end}
    end
    items[#items+1]={"Full screen",function() if self.host.window then self.d.wm:fullscreen(self.host.window) end end}
    items[#items+1]={"Games",function() self.host:home() end}
    self.d:menu(v.x,v.y+1,items)
end

local cats={
    "C.......C",".CC...CC.","CCCCCCCCC","CAACCAACC","CCACCCACC","CCCCACCCC",
    ".CCCCCCC.","..AAAAA..",".AAAAAAA.","..AAAAA..",
}
local drink={"AAAAAA.","CCCCC.A","CCCCC.A","CCCCC.A","AAAAAA."}
local cake={"..CCC..",".AAAAA.","CCCCCCC","AAAAAAA"}
function App:draw(v)
    local s,p=self.data,v.p
    v:label(1,1,(self.page.."  Day "..s.day.."   $"..s.cash.."   Rep "..s.rep):sub(1,v.w),p.accent)
    if self.page=="Cafe" then
        if v.h>=7 then
            local w=v.w*2
            v:pixel(1,7,w,math.max(1,(v.h-4)*3),p.panel)
            v:pixel(1,12,w,2,p.warning)
            if w>=24 then
                v:sprite(6,7,drink,{A=p.accent,C=p.warning})
                v:sprite(w-10,8,cake,{A=p.warning,C=p.danger})
                for n=1,math.min(4,math.max(1,#s.orders),math.floor(w/11)) do
                    local x=math.floor((n-.5)*w/math.min(4,math.max(1,#s.orders),math.floor(w/11)))-4
                    v:sprite(x,14+(self.phase or 0),cats,{A=({p.accent,p.warning,p.danger,p.logo})[s.outfit],C=p.warning})
                end
                for n=1,s.furniture do v:pixel(2+n*5,8,2,2,p.danger) end
            end
        end
        v:label(1,2,tostring(s.event):sub(1,v.w),p.quiet)
        v:bar(v.h,{{"Sections",function() self:pages(v) end},{"New day",function() self:act(C.nextDay(s)) end},
            {"Order",function() self:act(C.order(s)) end}})
        return
    end
    local labels,actions={},{}
    local function row(label,action) labels[#labels+1]=label; actions[#labels]=action end
    if self.page=="Orders" or self.page=="Kitchen" then
        local cooking=self.page=="Kitchen"
        row(cooking and "Ingredients: "..s.stock or "Accept a visitor",not cooking and function() self:act(C.order(s)) end or nil)
        for i,order in ipairs(s.orders) do
            row((order.ready and "Ready: " or "Order: ")..C.menu[order.item],function()
                if cooking then self:act(C.cook(s,i)) else self:act(C.serve(s,i)) end
            end)
        end
    elseif self.page=="Shop" then
        row("Ingredients +8 $7",function() self:act(C.buy(s,"stock")) end)
        if s.menu<#C.menu then row("Unlock "..C.menu[s.menu+1].." $"..(8+s.menu*2),function() self:act(C.buy(s,"menu")) end) end
        if s.furniture<#C.furniture then
            row(C.furniture[s.furniture+1].." $"..(12+s.furniture*5),function() self:act(C.buy(s,"furniture")) end)
        end
        if s.wardrobe<#C.outfits then row(C.outfits[s.wardrobe+1].." $"..(9+s.wardrobe*3),function() self:act(C.buy(s,"wardrobe")) end) end
    elseif self.page=="Staff" then
        row("Staff: "..s.staff.." (more visitors per day)")
        if s.staff<3 then row("Hire $"..(18+s.staff*8),function() self:act(C.buy(s,"staff")) end) end
    elseif self.page=="Wardrobe" then
        for i=1,s.wardrobe do row((i==s.outfit and "* " or "  ")..C.outfits[i],function() s.outfit=i; self:act(true) end) end
    else
        row("Prepared: "..s.prepared); row("Served: "..s.served); row("Reputation: "..s.rep); row("Cash: $"..s.cash)
    end
    v:page(2,labels,self,function(i) if actions[i] then actions[i]() end end,{"Sections",function() self:pages(v) end})
end
function App:input(input) View.scroll(self,input) end
return Game
