local require,module=...
local Art=module("art.lua")()
local UI={}
local tutorialTargets={
    [1]="invite", [2]="orders", [3]="accept", [4]="check", [5]="brew",
    [6]="dessert", [7]="serve", [8]="pay", [9]="buy", [10]="endday",
}
local activeSection={
    [1]="cafe",[2]="orders",[3]="orders",[4]="kitchen",[5]="kitchen",
    [6]="kitchen",[7]="orders",[8]="orders",[9]="shop",[10]="cafe",
}

local function center(v,y,text,fg)
    text=text:sub(1,v.w)
    v:label(math.floor((v.w-#text)/2)+1,y,text,fg)
end

local function button(v,x,y,width,text,action,active)
    local c=Art.colors(v.p)
    local bg=active and c.rose or action and c.board or c.wall
    local fg=active and (v.p.colors[c.rose]>0x888888 and c.outline or c.cream) or action and v.p.ink or v.p.quiet
    v:fill(x,y,width,1,bg)
    text=text:sub(1,width)
    v:label(x+math.floor((width-#text)/2),y,text,fg,bg)
    if action then v:hit(x,y,width,1,action) end
end

local function footer(v,y,items)
    local gap=v.w>=22 and 1 or 0
    local total=v.w-gap*(#items-1)
    for i,entry in ipairs(items) do
        local left,right=math.floor((i-1)*total/#items),math.floor(i*total/#items)
        button(v,1+left+(i-1)*gap,y,right-left,entry[1],entry[2],entry[3])
    end
end

local function nav(app,target,label)
    return { app.t(label or target),function() app:screen(target) end,activeSection[app.lesson]==target }
end

local function chooseFocus(app,v,items,heading,detail,logo)
    app.menuButtons=items
    app.focus=math.min(app.focus,#items)
    local gap=v.h>=16 and 2 or 1
    local start=v.h-(#items-1)*gap
    if start<3 then
        local labels={}
        for i,item in ipairs(items) do labels[i]=item[1] end
        v:page(2,labels,app,function(index)
            local handler=items[index][2]
            if handler then handler() end
        end)
        center(v,1,heading,v.p.accent)
        return
    end
    local c=Art.colors(v.p)
    local titleRow=start-1
    if logo then
        if titleRow>=7 and v.w>=15 then Art.cup(v,v.w-12,(titleRow-1)*3-18+1,false,false)
        elseif titleRow>=4 and v.w>=9 then Art.cup(v,v.w-7,(titleRow-1)*3-8+1,false,true) end
    elseif detail and titleRow>=3 then center(v,titleRow-1,heading,c.rose) end
    center(v,titleRow,not logo and detail and titleRow>=3 and detail or heading,detail and titleRow>=3 and v.p.quiet or c.rose)
    local width=math.min(v.w-2,math.max(18,math.floor(v.w*.82)))
    local x=math.floor((v.w-width)/2)+1
    for i,item in ipairs(items) do
        button(v,x,start+(i-1)*gap,width,item[1],item[2],i==app.focus and item[2]~=nil)
    end
end

function UI.title(app,v)
    chooseFocus(app,v,{
        {app.t("continue"),app.saved and function() app:resume() end or nil},
        {app.t("new"),function() app:newGame() end},
        {app.t("tutorial"),function() app:startTutorial() end},
        {app.t("settings"),function() app.returnPage="title"; app:screen("settings") end},
        {app.t("backGames"),function() app.host:home() end},
    },app.t("title"),nil,true)
end

function UI.offer(app,v)
    chooseFocus(app,v,{
        {app.t("startTutorial"),function() app:startTutorial() end},
        {app.t("skip"),function() app:resume() end},
    },app.t("askTutorial"),app.t("tutorialSafe"))
end

function UI.complete(app,v)
    chooseFocus(app,v,{
        {app.t("continue"),app.saved and function() app:resume() end or nil},
        {app.t("main"),function() app:screen("title") end},
    },app.t("completed"),app.t(app.saved and "completedInfo" or "tutorialSafe"))
end

function UI.settings(app,v)
    local t=app.t
    chooseFocus(app,v,{
        {t("audio",t(app.opts.sound and "on" or "off")),function() app:toggle("sound") end},
        {t("motion",t(app.opts.reduce and "on" or "off")),function() app:toggle("reduce") end},
        {t("control"),function() app.d:info(t("control"),{t("controlA"),t("controlB"),t("controlC")}) end},
        {t("full"),function() app:full() end},
        {t(app.returnPage=="title" and "main" or "back"),function() app:screen(app.returnPage or "title") end},
    },t("settings"),t("soundNote"))
end

local function panel(app,v,label)
    local t,s=app.t,app.data
    local c=Art.colors(v.p)
    local totals=t("day",s.day).."  $"..s.cash.."  "..t("rep",s.rep)
    v:fill(1,1,v.w,1,c.board)
    v:label(1,1,t(label):sub(1,v.w),c.rose,c.board)
    if #totals+#t(label)+1<=v.w then v:label(v.w-#totals+1,1,totals,v.p.ink,c.board) end
    if v.h>=3 then
        local advice = app.lesson and (app.lesson.."/10 "..app:notice()) or app:notice()
        v:label(1,2,advice:sub(1,v.w),app.lesson and c.rose or v.p.ink)
    end
    if v.h>=5 then v:label(1,3,(app.message or t(s.event)):sub(1,v.w),app.message and v.p.accent or v.p.quiet) end
end

function UI.cafe(app,v,Cafe)
    local t,s=app.t,app.data
    panel(app,v,"cafe")
    local selected=app:selected()
    local guests={selected}
    for _,order in ipairs(s.orders) do if order~=selected then guests[2]=order; break end end
    local walk=app.walk and {id=app.walk.id,
        progress=math.max(0,math.min(1,(app.now-app.walk.from)/(app.walk.ends-app.walk.from)))}
    local rendered
    v.b:withClip(v.x,v.y+3,v.w,math.max(0,v.h-5),function()
        rendered=Art.room(v,4,v.h-2,{
            guests=guests,staff=s.staff,outfit=s.outfit,furniture=s.furniture,walk=walk,
            blink=app:motion() and math.floor(app.now)%7==6,steam=app:motion() and math.floor(app.now*3)%2==0,
            payment=app.paid~=nil,
        },function(id,arg) app:object(id,arg) end)
    end)
    if not rendered and v.h>=7 then v:label(1,4,t("small"):sub(1,v.w),v.p.quiet) end
    if v.h>=5 then footer(v,v.h-1,{
        {t("invite"),function() app:invite() end,app.lesson==1 or not app.lesson and #s.orders==0 and s.visitors<5+s.staff},
        nav(app,"orders"),nav(app,"kitchen"),
    }) end
    footer(v,v.h,{
        {t("sections"),function() app:sections(v) end},
        v.h>=5 and nav(app,"shop") or {t("invite"),function() app:invite() end,app.lesson==1},
        {t("endday"),function() app:endDay() end,app.lesson==10 or not app.lesson and Cafe.canEnd(s)},
    })
end

local function activeOrder(app)
    local order=app:selected()
    return order
end

function UI.orders(app,v,Cafe)
    panel(app,v,"orders")
    local t,s=app.t,app.data
    local active=activeOrder(app)
    if v.h>=6 then
        if not active then
            v:label(1,4,t("empty"):sub(1,v.w),v.p.quiet)
        else
            local last=math.min(#s.orders,math.max(1,v.h-7))
            local first=1
            if last<#s.orders then
                for index,order in ipairs(s.orders) do
                    if order==active then first=math.min(index,#s.orders-last+1); break end
                end
            end
            for i=1,last do
                local order=s.orders[first+i-1]
                local row=3+i
                local badge=order==active and "> " or "  "
                local title=("%s#%d %s | %s"):format(badge,order.id,Cafe.guests[order.guest],t(order.stage))
                local bg=order==active and v.p.raised or v.p.panel
                v:fill(1,row,v.w,1,bg)
                v:label(1,row,title:sub(1,v.w),order==active and v.p.accent or v.p.ink,bg)
                v:hit(1,row,v.w,1,function() app:selectTicket(order.id) end)
            end
            if v.h>=9 then
                local row=last+4
                v:label(1,row,t("active",active.id):sub(1,v.w),v.p.accent)
                for i,item in ipairs(active.items) do
                    if row+i<v.h-1 then
                        v:label(2,row+i,((item.done and "+ " or "- ")..t(Cafe.recipes[item.recipe].key)):sub(1,v.w-1),v.p.ink)
                    end
                end
            end
        end
    end
    local task=active and ({waiting="accept",ready="serve",served="pay"})[active.stage]
    if task and v.h>=2 then
        footer(v,v.h-1,{{t(task),function() app:ticketAction() end,not app.lesson or tutorialTargets[app.lesson]==task}})
    end
    footer(v,v.h,{nav(app,"cafe","backCafe"),nav(app,"kitchen")})
end

function UI.kitchen(app,v,Cafe)
    panel(app,v,"kitchen")
    local t,s=app.t,app.data
    local order=activeOrder(app)
    local item=order and order.items[app.item]
    local itemId=order and (order.cooking and order.items[order.cooking].recipe or item and item.recipe)
    local recipe=itemId and Cafe.recipes[itemId]
    if v.h>=6 and not recipe then v:label(1,4,t("empty"):sub(1,v.w),v.p.quiet) end
    if v.h>=7 and recipe then
        local summary=t("active",order.id).." | "..t(order.stage)
        v:label(1,4,summary:sub(1,v.w),v.p.accent)
        local wide=v.w>=29
        local width=wide and v.w-11 or v.w
        for i,piece in ipairs(order.items) do
            local entry=Cafe.recipes[piece.recipe]
            local flag=piece.done and "+ " or i==app.item and "> " or "  "
            local row=4+i
            v:button(1,row,flag..t(entry.key),function() app.item=i end,width,i==app.item)
        end
        local row=5+#order.items
        if row < v.h-1 then v:label(1,row,t("recipe",t(recipe.key)):sub(1,width),v.p.accent) end
        for i,need in ipairs(recipe.needs) do
            if row+i < v.h-1 then
                v:label(1,row+i,("%s %d/%d"):format(t(need[1]),s.stock[need[1]],need[2]):sub(1,width),
                    s.stock[need[1]]>=need[2] and v.p.ink or v.p.danger)
            end
        end
        if wide and v.h>=10 then
            Art.dish(v,2*v.w-18,13,itemId,app:motion() and math.floor(app.now*6)%2==0)
            if app.cooking then
                local progress=math.max(0,math.min(14,math.floor((1-(app.cooking.ends-app.now)/0.9)*14)))
                v:pixel(2*v.w-18,24,14,2,v.p.raised)
                if progress>0 then v:pixel(2*v.w-18,24,progress,2,v.p.accent) end
            end
        end
    end
    if v.h>=5 then
        local canCook=recipe and order.stage=="accepted" and item and not item.done
        local canFinish=recipe and order.stage=="preparing" and not app.cooking
        local enough=recipe and Cafe.hasIngredients(s,recipe)
        local matches=recipe and tutorialTargets[app.lesson]==(recipe.drink and "brew" or "dessert")
        footer(v,v.h-1,{
            {t("check"),function() app:checkStock() end,app.lesson==4},
            {recipe and t(canFinish and "finish" or "cook",t(recipe.key)) or t("pickDish"),
                (canCook or canFinish) and function() app:prepare() end,
                canCook and (matches or not app.lesson and enough) or canFinish},
        })
    end
    footer(v,v.h,{nav(app,"cafe","backCafe"),nav(app,"orders"),nav(app,"shop")})
end

local function market(app,v,Cafe,kinds)
    local s,t=app.data,app.t
    local rows,options={},{}
    local activeIndex=1
    for _,kind in ipairs(kinds) do
        local price,quantity,label=Cafe.offer(s,kind)
        if price then
            local name=t(label or kind)
            if kind=="menu" then name=t("unlock",name)
            elseif kind=="furniture" then name=t("decorated",name) end
            local offer={kind=kind,name=name,price=price,quantity=quantity}
            options[#options+1]=offer
            if kind==app.offer then activeIndex=#options end
            local stock = s.stock[kind] and ("  ["..s.stock[kind].."]") or ""
            rows[#rows+1]=("%s +%d  $%d%s"):format(name,quantity,price,stock)
        end
    end
    local height=math.max(0,v.h-7)
    if height>0 then
        app.offset,app.maximum=v:rows(4,height,rows,app.offset,activeIndex,function(i) app.offer=options[i].kind end)
    end
    local offer=options[activeIndex]
    if v.h>=7 and offer then
        local summary=offer.name.."   +"..offer.quantity.."   $"..offer.price
        v:label(1,v.h-3,summary:sub(1,v.w),v.p.accent)
    end
    if v.h>=6 then footer(v,v.h-2,{
        {"<",app.offset>0 and function() app.offset=app.offset-1 end},
        {t("shopHint"),nil},
        {">",app.offset<(app.maximum or 0) and function() app.offset=app.offset+1 end},
    }) end
    if v.h>=5 then
        footer(v,v.h-1,{
            {t("buy"),offer and function() app:buy(offer.kind) end,
                offer and (app.lesson==9 and offer.kind=="bundle" or not app.lesson and s.cash>=offer.price)},
        })
    end
end

function UI.shop(app,v,Cafe)
    panel(app,v,"shop")
    market(app,v,Cafe,{"bundle","tea","beans","milk","flour","sugar","menu","furniture","wardrobe"})
    footer(v,v.h,{nav(app,"cafe","backCafe"),nav(app,"kitchen"),nav(app,"wardrobe")})
end

function UI.staff(app,v,Cafe)
    panel(app,v,"staff")
    local t,s=app.t,app.data
    if v.h>=7 then v:label(1,4,t("staffHint"):sub(1,v.w),v.p.quiet) end
    if v.h>=8 then
        local preview=app.staffPreview or math.min(s.staff+1,#Cafe.staff)
        local width=v.w>=30 and math.floor(v.w*.53) or v.w
        for i,name in ipairs(Cafe.staff) do
            if 4+i<v.h-1 then
                local label=name.."  "..t(i<=s.staff and "working" or "candidate")
                v:button(1,4+i,label,function() app.staffPreview=i end,width,i==preview)
            end
        end
        if v.w>=30 then Art.portrait(v,5,v.h-2,preview+1,false,math.floor(v.w*1.54),preview+1) end
    end
    local price,_,name=Cafe.offer(s,"staff")
    if v.h>=5 then footer(v,v.h-1,{
        {price and (t("hire").." "..name.." $"..price) or t("soldOut"),price and function() app:buy("staff") end,
            price and s.cash>=price and not app.lesson},
    }) end
    footer(v,v.h,{nav(app,"cafe","backCafe"),nav(app,"shop")})
end

function UI.wardrobe(app,v,Cafe)
    panel(app,v,"wardrobe")
    local t,s=app.t,app.data
    local preview=app.preview or s.outfit
    if v.h>=7 then
        local left=v.w>=30 and math.floor(v.w*.53) or v.w
        for i,name in ipairs(Cafe.outfits) do
            if i+3<v.h-1 then
                local badge=i==s.outfit and "* " or i>s.wardrobe and "# " or "  "
                v:button(1,i+3,badge..t(name),function() app.preview=i end,left,i==preview)
            end
        end
        if v.w>=30 then Art.portrait(v,4,v.h-2,preview,app:motion() and math.floor(app.now)%7==6,math.floor(v.w*1.54)) end
    end
    if v.h>=5 then
        footer(v,v.h-1,{
            {t(preview==s.outfit and "equipped" or preview>s.wardrobe and "outfitLocked" or "equip"),
                preview~=s.outfit and preview<=s.wardrobe and function() app:wear(preview) end,
                preview~=s.outfit and preview<=s.wardrobe},
        })
    end
    footer(v,v.h,{nav(app,"cafe","backCafe"),nav(app,"shop")})
end

function UI.stats(app,v)
    panel(app,v,"stats")
    local s,t=app.data,app.t
    local rows={t("statServed",s.served),t("statMeals",s.prepared),t("statRevenue",s.revenue),
        t("statSpent",s.spent),t("statToday",s.paidToday),t("rep",s.rep)}
    if v.h>=6 then
        app.offset,app.maximum=v:rows(4,v.h-5,rows,app.offset)
        footer(v,v.h-1,{{"<",app.offset>0 and function() app.offset=app.offset-1 end},
            {">",app.offset<(app.maximum or 0) and function() app.offset=app.offset+1 end}})
    end
    footer(v,v.h,{nav(app,"cafe","backCafe")})
end

function UI.draw(app,v,Cafe)
    v:fill(1,1,v.w,v.h,v.p.background)
    UI[app.page](app,v,Cafe)
    if app.message and (app.page=="title" or app.page=="offer" or app.page=="complete" or app.page=="settings") then
        v:label(1,1,app.message:sub(1,v.w),v.p.danger)
    end
end

return UI
