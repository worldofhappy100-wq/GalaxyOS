local require, module = ...
local Cafe = module("logic.lua")()
local UI = module("screens.lua")(require,module)
local Strings = module("strings.lua")()
local Files = require("core.files")
local View = require("gui.view")

local Game = { logic=Cafe }
local App = {}
App.__index = App
local savePath = "/galaxy/users/cafe.json"
local optionPath = "/galaxy/users/cafe-options.json"
local cues = { invite="level", accept="mineFlag", brew="tilesMove", dessert="tilesMove",
    finish="mineReveal", serve="paddle", pay="tilesRecord", buy="bonus" }
local lessons = { "invite","orders","accept","check","brew","dessert","serve","pay","buy","endday" }

local function read(path, convert)
    for _, filename in ipairs({path,path..".galaxy-bak"}) do
        if fs.exists(filename) and not fs.isDir(filename) then
            local ok,state=pcall(function()
                return convert(textutils.unserializeJSON(Files.read(filename,30000)))
            end)
            if ok and state then return state end
        end
    end
end

local function options(value)
    if type(value)=="table" then return { sound=value.sound~=false, reduce=value.reduce==true } end
end

function Game.mount(host)
    local d=host.d
    local saved=read(savePath,Cafe.restore)
    return setmetatable({
        host=host,d=d,t=Strings(d.hooks and d.hooks.options and d.hooks.options.locale),
        saved=saved, hasFile=fs.exists(savePath) or fs.exists(savePath..".galaxy-bak"),
        opts=read(optionPath,options) or {sound=true,reduce=false},
        page="title", focus=saved and 1 or 2, now=os.clock(),
    },App)
end

function App:invalidate()
    if self.d.hooks and self.d.hooks.invalidate then self.d.hooks.invalidate() end
end

function App:write(path,value)
    local ok=pcall(function()
        fs.makeDir(fs.getDir(path))
        Files.replace(path,textutils.serializeJSON(value),false,true)
    end)
    if not ok then self:status("saveFail") end
    return ok
end

function App:keepBest()
    -- Progress is committed as each action succeeds, including when leaving Games.
end

function App:sound(event)
    local cue=cues[event]
    if cue and self.opts.sound and self.d.audio then self.d.audio:play(cue) end
end

function App:motion()
    local prefs=self.d.prefs and self.d.prefs.values
    return not self.opts.reduce and (not prefs or prefs.animations~=false)
end

function App:status(key,...)
    self.message=self.t(key,...)
    self:invalidate()
end

function App:screen(page)
    self.page,self.focus,self.offset,self.maximum=page,1,0,0
    self.message=nil
    if page=="title" and not self.saved then self.focus=2 end
    if page=="orders" and self.lesson==2 then self:advance("orders") end
    self:invalidate()
end

function App:begin()
    local new=Cafe.new()
    if not self:write(savePath,new) then return end
    self.saved,self.hasFile,self.data=new,true,Cafe.restore(new)
    self.ticket,self.item,self.lesson,self.walk,self.cooking,self.paid=nil,1,nil,nil,nil,nil
    self.offer,self.preview=nil,nil
    self:screen("offer")
end

function App:newGame()
    if self.hasFile then self.d:confirm(self.t("sureNew"),function() self:begin() end)
    else self:begin() end
end

function App:resume()
    if not self.saved then return end
    self.data=Cafe.restore(self.saved)
    self.ticket=self.data.orders[1] and self.data.orders[1].id
    self.item,self.lesson,self.walk,self.cooking,self.paid=1,nil,nil,nil,nil
    self:screen("cafe")
end

function App:startTutorial()
    self.data=Cafe.new()
    self.lesson,self.ticket,self.item,self.walk,self.cooking,self.paid=1,nil,1,nil,nil,nil
    self.offer,self.preview=nil,nil
    self:screen("cafe")
end

function App:leaveTutorial()
    self.d:confirm(self.t("sureLeave"),function()
        self.lesson,self.data,self.cooking,self.walk,self.ticket=nil,nil,nil,nil,nil
        self:screen("title")
    end)
end

function App:advance(action)
    if not self.lesson or lessons[self.lesson]~=action then return end
    if self.lesson<#lessons then self.lesson=self.lesson+1; return end
    self.lesson,self.cooking,self.walk,self.ticket,self.data=nil,nil,nil,nil,nil
    self:screen("complete")
end

function App:allowed(action)
    if self.lesson and lessons[self.lesson]~=action then
        self:status("step"..self.lesson)
        return false
    end
    return true
end

function App:change(operation,...)
    local state=Cafe.restore(self.data)
    local result,why,detail=operation(state,...)
    if not result then self:status(why or "saveFail",detail and self.t(detail) or ""); return end
    if not self.lesson then
        if not self:write(savePath,state) then return end
        self.saved,self.hasFile=state,true
    end
    self.data=state
    self.message=nil
    self:invalidate()
    return result
end

function App:selected()
    if self.data then return Cafe.ticket(self.data,self.ticket) or self.data.orders[1] end
end

function App:selectTicket(id)
    self.ticket,self.item=id,1
end

function App:invite()
    if not self:allowed("invite") then return end
    local id=self:change(Cafe.invite,self.lesson~=nil)
    if not id then return end
    self:selectTicket(id)
    local guest=self:selected()
    if self:motion() then local now=os.clock(); self.walk={id=id,from=now,ends=now+0.85} end
    self:sound("invite")
    self:status("guestArrives",Cafe.guests[guest.guest])
    self:advance("invite")
end

function App:ticketAction()
    local order=self:selected()
    if not order then return end
    local action=({waiting="accept",ready="serve",served="pay"})[order.stage]
    if not action or not self:allowed(action) then return end
    local result=self:change(Cafe[action],order.id)
    if not result then return end
    self:sound(action)
    if action=="pay" then
        if self:motion() then self.paid=os.clock()+0.9 end
        self.ticket,self.item=nil,1
        self:status("paid",result)
    end
    self:advance(action)
end

function App:checkStock()
    local contents={}
    for _,name in ipairs(Cafe.pantry) do contents[#contents+1]=self.t(name)..": "..self.data.stock[name] end
    self:advance("check")
    self.d:info(self.t("pantry"),contents)
end

function App:finishRecipe(id,event)
    local order=Cafe.ticket(self.data,id)
    if not order or order.stage~="preparing" then return end
    if not self:change(Cafe.finish,id) then return end
    self.cooking=nil
    local nextItem=self:selected()
    if nextItem then
        for index,item in ipairs(nextItem.items) do
            if not item.done then self.item=index; break end
        end
    end
    self:sound("finish")
    self:advance(event)
end

function App:prepare()
    local order=self:selected()
    if not order then return end
    if order.stage=="preparing" then
        if self.cooking then self:status("alreadyCooking"); return end
        local recipe=Cafe.recipes[order.items[order.cooking].recipe]
        self:finishRecipe(order.id,recipe.drink and "brew" or "dessert")
        return
    end
    local item=order.items[self.item]
    if not item then self:status("needUncooked"); return end
    local event=Cafe.recipes[item.recipe].drink and "brew" or "dessert"
    if not self:allowed(event) then return end
    if self:saveInProgress() then self:status("alreadyCooking"); return end
    if not self:change(Cafe.prepare,order.id,self.item) then return end
    self:sound(event)
    if self:motion() then self.cooking={id=order.id,event=event,ends=os.clock()+0.9}
    else self:finishRecipe(order.id,event) end
end

function App:saveInProgress()
    for _,order in ipairs(self.data.orders) do if order.stage=="preparing" then return true end end
    return false
end

function App:buy(kind)
    if not self:allowed("buy") or self.lesson and kind~="bundle" then return end
    local _,_,label=Cafe.offer(self.data,kind)
    if not self:change(Cafe.buy,kind) then return end
    self:sound("buy")
    self:status("purchased",self.t(label or kind))
    self:advance("buy")
end

function App:wear(index)
    if self.lesson then return end
    if self:change(Cafe.wear,index) then self.preview=index end
end

function App:endDay()
    if not self:allowed("endday") then return end
    local ok,why=Cafe.canEnd(self.data)
    if not ok then self:status(why); return end
    if self:change(Cafe.nextDay) then self:advance("endday") end
end

function App:toggle(key)
    local opts={sound=self.opts.sound,reduce=self.opts.reduce}
    opts[key]=not opts[key]
    if self:write(optionPath,opts) then self.opts=opts end
end

function App:notice()
    if self.lesson then return self.t("step"..self.lesson) end
    local order=self:selected()
    local hints={ waiting="nextAccept",accepted="nextCook",preparing="nextFinish",ready="nextServe",served="nextPay" }
    return self.t(order and hints[order.stage] or self.data.paidToday>0 and "nextDay" or "nextInvite")
end

function App:full()
    if self.host.window then self.d.wm:fullscreen(self.host.window); self:invalidate() end
end

function App:sections(v)
    local choices={}
    for _,id in ipairs({"cafe","orders","kitchen","shop","staff","wardrobe","stats"}) do
        choices[#choices+1]={self.t(id),function() self:screen(id) end}
    end
    choices[#choices+1]={self.t("settings"),function() self.returnPage=self.page; self:screen("settings") end}
    choices[#choices+1]={self.t("full"),function() self:full() end}
    choices[#choices+1]={self.t(self.lesson and "skip" or "main"),function()
        if self.lesson then self:leaveTutorial() else self:screen("title") end
    end}
    self.d:menu(v and v.x or 3,v and v.y+1 or 3,choices)
end

function App:object(id,argument)
    if id=="table" and argument then
        self:selectTicket(argument)
        self:screen("orders")
    elseif id=="door" and (not self.lesson or self.lesson==1) then self:status(id); self:invite(); return
    elseif id=="register" then self:screen("orders")
    elseif id=="machine" then self:screen("kitchen")
    elseif id=="display" then self:screen("shop") end
    self:status(id)
end

function App:frame(now)
    self.now=now
    if self.walk and now>=self.walk.ends then self.walk=nil end
    if self.paid and now>=self.paid then self.paid=nil end
    local cook=self.cooking
    if cook and now>=cook.ends then
        self.cooking=nil
        self:finishRecipe(cook.id,cook.event)
    end
    return self.cooking~=nil or self.page=="cafe" and (self.walk~=nil or self.paid~=nil)
end

function App:draw(v)
    self.menuButtons=nil
    UI.draw(self,v,Cafe)
end

function App:input(event)
    if event.kind=="key" and event.code then
        local key=event.code
        if key==keys.f then self:full(); return end
        if key==keys.g and self.data and self.page~="title" and self.page~="complete" then self:sections(); return end
        if key==keys.escape or key==keys.backspace then
            if self.page=="title" then self.host:home()
            elseif self.page=="settings" then self:screen(self.returnPage or "title")
            elseif self.page=="cafe" and self.lesson then self:leaveTutorial()
            elseif self.page=="cafe" or self.page=="complete" or self.page=="offer" then self:screen("title")
            else self:screen("cafe") end
            return
        end
        if self.menuButtons then
            if key==keys.up then self.focus=(self.focus-2)%#self.menuButtons+1
            elseif key==keys.down then self.focus=self.focus%#self.menuButtons+1
            elseif key==keys.enter and self.menuButtons[self.focus][2] then self.menuButtons[self.focus][2]() end
            return
        end
    end
    View.scroll(self,event)
end

return Game
