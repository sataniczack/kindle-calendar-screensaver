local Device = require("device")
local UIManager = require("ui/uimanager")
local ImageWidget = require("ui/widget/imagewidget")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InfoMessage = require("ui/widget/infomessage")
local Screensaver = require("ui/screensaver")
local Screen = Device.screen
local lfs = require("libs/libkoreader-lfs")
local Plugin = WidgetContainer:extend{name="calendardatecontrol"}
local root="/mnt/us/koreader/plugins/calendardatecontrol.koplugin/"
local pack="/mnt/us/extensions/calendar-native-control/date-pack-ten/"
local native="/tmp/z-calendar-native-control-v4/on"
local legacy="/tmp/z-calendar-native-control-v1/on"
local dual="/tmp/z-calendar-native-control-v4/dual-ready-v17"
local base="/mnt/us/extensions/calendar-native-control/"
local wakealarm="/sys/class/rtc/rtc0/wakealarm"
local function isdir(path) return lfs.attributes(path,"mode")=="directory" end
local ownership="/tmp/z-calendar-ko-owner-v171"
local actual_light="/sys/class/backlight/bl/actual_brightness"
local function lineAt(path)
    local f=io.open(path,"r")
    if not f then return nil end
    local value=f:read("*l")
    f:close()
    return value
end
local process_identity
local function claimKO()
    if not process_identity then
        local stat=lineAt("/proc/self/stat")
        if not stat then return false end
        local pid,tail=stat:match("^(%d+) %(.+%) (.+)$")
        if not pid then return false end
        local fields={}
        for word in tail:gmatch("%S+") do fields[#fields+1]=word end
        if not fields[20] or not fields[20]:match("^%d+$") then return false end
        process_identity={pid=pid, token=pid.." "..fields[20]}
    end
    if lineAt(ownership)==process_identity.token then return true end
    local temp=ownership.."."..process_identity.pid
    local f=io.open(temp,"wb")
    if not f then return false end
    local ok=f:write(process_identity.token.."\n")
    local closed=f:close()
    if ok and closed and os.rename(temp,ownership) then return true end
    os.remove(temp)
    return false
end
local ko_claimed=false
local function autoRequested()
    return isdir(base.."native-at-boot") and isdir(base.."native-use-direct")
end
local function autoActive()
    return autoRequested() and isdir(native) and isdir(dual) and not isdir(legacy) and ko_claimed
end
local function hardwareAlarm()
    local f=io.open(wakealarm,"r")
    if not f then return nil end
    local value=f:read("*l") or ""
    f:close()
    if value=="" then return 0 end
    if value:match("^%d+$") then return tonumber(value) end
end
local function nativeActive()
    return isdir(legacy) or (isdir(native) and not autoActive())
end
local index_sha="578833e2162b903904a577cfee9070a62a97f549fb6b86bbd44e37146eed0423"

-- The loader reuses this module while creating a new widget for each view.
-- Session flags are restored only from an explicit, exact opt-in marker.
local session_enabled=false
local owner=nil
local daily_enabled=false
local function calendarEnabled() return session_enabled or autoActive() end
local function dailyEnabled() return (session_enabled and daily_enabled) or autoActive() end
local pref=root.."remember-daily"
local pref_value="calendar-daily-v1\n"
local function remembered()
    local f=io.open(pref,"rb")
    if not f then return false end
    local value=f:read(#pref_value+1)
    f:close()
    return value==pref_value
end
local function remember(on)
    if not on then
        local ok,_,code=os.remove(pref)
        return ok or code==2
    end
    local temp=pref..".tmp"
    local f=io.open(temp,"wb")
    if not f then return false end
    local wrote=f:write(pref_value)
    local closed=f:close()
    if wrote and closed and os.rename(temp,pref) then return true end
    os.remove(temp)
    return false
end

local function log(k,v)
    local f=io.open(root.."result.txt","a")
    if f then f:write(os.date("!%Y-%m-%dT%H:%M:%SZ")," ",k,"=",tostring(v),"\n");f:close() end
end
local function notice(s)
    UIManager:show(InfoMessage:new{text=s,timeout=3})
end
local function checksum(path)
    local h=io.popen("timeout 2 sha256sum < '"..path.."' 2>/dev/null","r")
    if not h then return nil end
    local out=h:read("*l") or ""
    h:close()
    local value=out:match("^([0-9a-f]+)%s")
    if value and #value==64 then return value end
end
local function choose(epoch)
    local day=os.date("!%Y-%m-%d",(epoch or os.time())+28800)
    if day<"2026-12-01" then return nil,"day_before_pack" end
    local name=day>"2036-11-30" and "expiry.png" or day..".png"
    local index=pack.."files.sha256"
    if checksum(index)~=index_sha then return nil,"invalid_index" end
    local f=io.open(index,"r")
    if not f then return nil,"no_index" end
    local wanted=nil
    for line in f:lines() do
        local hash, file=line:match("^([a-f0-9]+)%s+([a-z0-9%.%-]+)$")
        if file==name then wanted=hash;break end
    end
    f:close()
    local path=pack..name
    if not wanted or checksum(path)~=wanted then return nil,"image_missing_or_bad" end
    return path,name
end
local function locked(power,stage,wake)
    local state_ok,state=pcall(power.getPowerdState,power)
    local light_ok,light
    if autoActive() then
        -- LIPC may return the saved reading intensity while the panel LEDs are off.
        light=tonumber(lineAt(actual_light))
        light_ok=light~=nil
    else
        light_ok,light=pcall(power.frontlightIntensityHW,power)
    end
    local state_allowed
    if wake then
        state_allowed=Device.screen_saver_mode==true and
            (state=="screenSaver" or state=="suspended" or state=="readyToSuspend")
    else
        state_allowed=state=="screenSaver" or state=="readyToSuspend"
    end
    local safe=state_ok and state_allowed and light_ok and light==0
    if stage=="before_draw" or not safe then
        local lock_mode=Device.screen_saver_mode
        log("power_check",stage.." state="..(state_ok and tostring(state):gsub("[%c%s]","_"):sub(1,48) or "read_error")
            .." frontlight="..(light_ok and type(light)=="number" and tostring(light) or (light_ok and type(light) or "read_error"))
            .." koreader_lock="..(type(lock_mode)=="boolean" and tostring(lock_mode) or "unknown"))
    end
    return safe
end
function Plugin:init()
    self.enabled=false
    self.pending=false
    if owner then owner:detach() end
    owner=self
    if autoRequested() then
        ko_claimed=claimKO()
        if not ko_claimed then log("skip","handoff_claim_failed") end
    end
    if self.ui and self.ui.menu then self.ui.menu:registerToMainMenu(self) end
    if session_enabled then
        if self:attach() then log("control","session_restored_in_view") end
    elseif remembered() and self:dailyManager() and self:compatible() and self:attach() then
        session_enabled=true
        daily_enabled=true
        log("control","remembered_daily_restored")
    elseif autoRequested() then
        -- Install passive hooks even while the worker is completing its boot mount.
        if self:attach() then log("control","native_auto_handoff") end
    end
end
function Plugin:addToMainMenu(menu)
    menu.calendar_date_control={
        text="日历屏保",sorting_hint="tools",
        sub_item_table={
            {text="本次启用",callback=function() self:enable() end},
            {text="关闭并恢复原屏保",callback=function() self:disable(true) end},
            {text="每天北京时间 00:00 换图",checked_func=dailyEnabled,
             callback=function() self:toggleDaily() end},
            {text="长期启用（重启后记住）",checked_func=function() return remembered() or autoActive() end,
             callback=function() self:enableRemembered() end}
        }
    }
end
local function dailyTarget(now)
    local shift=28800
    return (math.floor((now+shift)/86400)+1)*86400-shift
end
function Plugin:toggleDaily()
    if autoActive() then return notice("自动交接模式的零点换图由 KUAL 日历屏保统一控制。") end
    if owner~=self or not self.enabled then return notice("请先在此菜单启用日历。") end
    if daily_enabled then
        if not remember(false) then return notice("无法清除长期启用设置，未作修改。") end
        daily_enabled=false
        self:cancelDaily("menu_off")
        log("daily","off")
        return notice("已关闭跨日自动换图，普通锁屏仍显示当天日历。")
    end
    if not self:dailyManager() then return notice("此设备的定时唤醒不可用。") end
    daily_enabled=true
    log("daily","on_session_only")
    notice("本次已启用北京时间零点换图。")
end
function Plugin:dailyManager()
    local mgr=Device.wakeup_mgr
    local ok,rtc=pcall(require,"device/kindle/mockrtc")
    if ok and mgr and mgr.rtc==rtc and not mgr.dodgy_rtc and type(mgr._task_queue)=="table" and
        type(mgr.addTask)=="function" and type(mgr.removeTasks)=="function" then return mgr end
end
function Plugin:cancelDaily(reason)
    local task=self.daily_task
    self.daily_task=nil
    if not task then return end
    local mgr=task.mgr
    local ok=pcall(mgr.removeTasks,mgr,nil,task.callback)
    -- Clear only our now-unowned cached deadline. Never reset a foreign task
    -- or write a raw alarm; Kindle may still perform an already programmed wake.
    if ok and #mgr._task_queue==0 and mgr.rtc:getWakeupAlarmEpoch()==task.alarm_epoch then
        mgr.rtc:unsetWakeupAlarm()
    end
    log("daily_cancel",reason..(ok and "" or "_remove_error"))
end
function Plugin:armDaily(finishing)
    if owner~=self or not self.enabled or not dailyEnabled() or self.daily_task or
        Device.screen_saver_mode~=true or nativeActive() then return end
    local mgr=self:dailyManager()
    if not mgr then return log("daily_skip","manager_unavailable") end
    local queue=mgr._task_queue
    if #queue>0 and not (finishing and #queue==1 and queue[1].callback==finishing.callback) then
        return log("daily_skip","other_wakeup_pending")
    end
    local power=Device:getPowerDevice()
    local capacity=power:getCapacityHW()
    if type(capacity)~="number" or capacity<15 or not locked(power,"daily_arm",finishing~=nil) then
        return log("daily_skip","not_safe_to_arm")
    end
    local target=dailyTarget(os.time())
    local target_day=os.date("!%Y-%m-%d",target+28800)
    if target_day<"2026-12-01" or target_day>"2036-11-30" then
        return log("daily_skip","date_pack_outside_range")
    end
    if not choose(target) then return log("daily_skip","target_image_unverified") end
    -- The native listener is passive while KOReader owns the lock. An earlier
    -- Linux alarm may still be programmed: do not replace or clear it here.
    if autoActive() then
        local current=hardwareAlarm()
        if current==nil or (current~=0 and not(finishing and current==finishing.alarm_epoch)) then
            return log("daily_skip","hardware_alarm_busy_or_unreadable")
        end
    end
    local scheduled_at=os.time()
    -- Keep the civil midnight separate from a slightly later hardware alarm
    -- when lock happens too close to midnight for the existing wake margin.
    local delay=math.max(20,target-scheduled_at)
    local task={mgr=mgr,target=target,alarm_epoch=scheduled_at+delay}
    task.callback=function()
        if self.daily_task~=task then return end
        self.daily_task=nil
        local now=os.time()
        if owner~=self or not self.enabled or not dailyEnabled() or nativeActive() or not Device.screen_saver_mode or
            now<task.target or now>task.target+60 then return log("daily_skip","wake_not_ours_or_unlocked") end
        local ok,drawn=pcall(self.draw,self,task.target,true)
        log("daily_wake",ok and (drawn and "today_drawn" or "draw_skipped") or "draw_error")
        if ok and drawn then
            local armed=pcall(self.armDaily,self,task)
            if not armed then self:cancelDaily("rearm_error") end
        end
    end
    self.daily_task=task
    if not pcall(mgr.addTask,mgr,delay,task.callback) then
        self:cancelDaily("add_error")
        return
    end
    log("daily_queued_beijing",os.date("!%Y-%m-%d %H:%M",target+28800))
end
function Plugin:attach()
    if owner~=self or type(Device.readyToSuspend)~="function" or
        type(Device.intoScreenSaver)~="function" or type(Screensaver.setup)~="function" then return false end
    local into=Device.intoScreenSaver
    local enter
    enter=function(device,source)
        if autoRequested() then ko_claimed=claimKO() end
        if self.enter~=enter or not self.enabled or not calendarEnabled() or device.screen_saver_mode or
            not device:supportsScreensaver() or nativeActive() then
            return into(device,source)
        end
        local power=device:getPowerDevice()
        local capacity=power:getCapacityHW()
        local w,h=Screen:getWidth(),Screen:getHeight()
        local r=Screen:getRotationMode()
        -- KOReader's own image screensaver temporarily rotates landscape to portrait.
        local portrait=(w==1072 and h==1448 and (r==0 or r==2))
        local landscape=(w==1448 and h==1072 and (r==1 or r==3))
        if type(capacity)~="number" or capacity<15 or not (portrait or landscape) then
            log("skip","first_frame_screen_or_battery")
            return into(device,source)
        end
        local checked,path,name=pcall(choose)
        if not checked or not path then
            log("skip",checked and name or "date_validation_error")
            return into(device,source)
        end
        -- Use KOReader’s stock lock widget for the first frame and normal
        -- restore. Scope substitution to this single ordinary lock event.
        local setup=Screensaver.setup
        local applied=false
        Screensaver.setup=function(ss,event,message)
            setup(ss,event,message)
            if event or not ss.ui then return end
            if ss.image then ss.image:free(); ss.image=nil end
            ss.screensaver_type="random_image"
            ss.image_file=path
            ss.show_message=false
            ss.overlay_message=nil
            applied=true
        end
        local ok,err=pcall(into,device,source)
        Screensaver.setup=setup
        if not ok then error(err) end
        if applied and device.screen_saver_mode then
            self.pending=false
            self.first_epoch=os.time()
            log("lock_first_frame",name)
        elseif autoActive() then
            log("skip","first_frame_stock_setup_not_applied")
        end
    end
    local original=Device.readyToSuspend
    local wrapper
    wrapper=function(device,delay)
        if self.wrapper==wrapper and self.enabled and dailyEnabled() and (self.pending or Device.screen_saver_mode==true) then
            if autoActive() and self.daily_task then
                local current=hardwareAlarm()
                if current==nil or (current~=0 and current~=self.daily_task.alarm_epoch) then
                    self:cancelDaily("foreign_hardware_alarm")
                end
            end
            local ok=pcall(self.armDaily,self)
            if not ok then self:cancelDaily("arm_error") end
        end
        original(device,delay)
        if self.wrapper~=wrapper or not self.enabled or not calendarEnabled() then return end
        log("event","ready pending="..tostring(self.pending).." delay="..(type(delay)=="number" and tostring(delay) or "unknown"))
        local crossed=self.first_epoch and os.date("!%Y-%m-%d",self.first_epoch+28800)~=os.date("!%Y-%m-%d",os.time()+28800)
        if not self.pending and not crossed then return end
        self.pending=false
        self.first_epoch=nil
        local ok,drawn=pcall(self.draw,self)
        if not ok then log("error",tostring(drawn):sub(1,160)) end
        if ok and not drawn and autoActive() and Device.screen_saver_mode and (self.retry_count or 0)<3 then
            self.retry_count=(self.retry_count or 0)+1
            self.pending=true
        end
    end
    self.originalInto=into
    self.enter=enter
    Device.intoScreenSaver=enter
    self.original=original
    self.wrapper=wrapper
    Device.readyToSuspend=wrapper
    self.enabled=true
    return true
end
function Plugin:compatible()
    if nativeActive() then return false end
    local power=Device:getPowerDevice()
    return type(Device.readyToSuspend)=="function" and power and
        type(power.getPowerdState)=="function" and type(power.frontlightIntensityHW)=="function" and
        type(power.getCapacityHW)=="function" and checksum(pack.."files.sha256")==index_sha
end
function Plugin:enableRemembered()
    if owner~=self then return end
    if autoRequested() then return notice(autoActive() and "系统与 KOReader 已启用自动交接，无需单独设置。" or "系统日历尚未就绪，请回 KUAL 检查。") end
    if not self:dailyManager() or not self:compatible() then
        return notice("日历不可用，或原生锁屏日历正在运行。未保存设置。")
    end
    local already=self.enabled
    if not already and not self:attach() then return end
    if not remember(true) then
        if not already then self:detach() end
        return notice("无法保存日历设置。")
    end
    session_enabled=true
    daily_enabled=true
    log("control","remembered_daily_enabled")
    notice("已长期启用，重启打开 KOReader 后生效。")
end
function Plugin:enable()
    if owner~=self then return end
    if autoActive() or session_enabled then return notice("日历已启用。") end
    if autoRequested() then return notice("系统日历尚未就绪，请回 KUAL 检查。") end
    if nativeActive() then return notice("请先关闭原生锁屏日历。") end
    local power=Device:getPowerDevice()
    if type(Device.readyToSuspend)~="function" or not power or
       type(power.getPowerdState)~="function" or type(power.frontlightIntensityHW)~="function" or
       type(power.getCapacityHW)~="function" then return notice("设备电源接口不兼容，未启用。") end
    if checksum(pack.."files.sha256")~=index_sha then return notice("日期包未通过检查，未启用。") end
    if not self.enabled and not self:attach() then return end
    session_enabled=true
    log("control","enabled_session_only")
    notice("本次已启用日历，未开启跨日定时。")
end
function Plugin:detach()
    self.first_epoch=nil
    self:cancelDaily("view_or_disable")
    self.enabled=false
    self.pending=false
    if Device.readyToSuspend==self.wrapper and self.original then Device.readyToSuspend=self.original end
    self.wrapper=nil
    self.original=nil
    if Device.intoScreenSaver==self.enter and self.originalInto then Device.intoScreenSaver=self.originalInto end
    self.enter=nil
    self.originalInto=nil
end
function Plugin:disable(show)
    if owner~=self then return end
    if autoRequested() then return notice("请退出 KOReader，在 KUAL → 日历屏保 → 关闭并恢复原屏保。") end
    session_enabled=false
    daily_enabled=false
    self:detach()
    local erased=remember(false)
    log("control",erased and "disabled" or "disabled_in_session_saved_preference_not_cleared")
    if show then
        notice(erased and "已关闭，下次锁屏恢复原屏保。" or
            "本次已关闭，但未能清除长期启用设置。")
    end
end
function Plugin:onSuspend()
    self.retry_count=0
    self.pending=self.enabled and calendarEnabled()
    if self.enabled then log("event","suspend") end
end
function Plugin:onResume()
    self.first_epoch=nil
    self:cancelDaily("user_resume")
    self.pending=false
    if self.enabled then log("event","resume") end
end
function Plugin:onCloseWidget()
    local was_enabled=self.enabled
    self:detach()
    if owner==self then owner=nil end
    if was_enabled then log("control","view_closed") end
end
function Plugin:draw(epoch,wake)
    if not calendarEnabled() or nativeActive() then return log("skip","calendar_not_owner") end
    local power=Device:getPowerDevice()
    local capacity=power:getCapacityHW()
    if type(capacity)~="number" or capacity<15 then return log("skip","battery_unknown_or_low") end
    if not locked(power,"before_draw",wake) then return log("skip","not_locked_or_lit") end
    local w,h=Screen:getWidth(),Screen:getHeight()
    if w~=1072 or h~=1448 or (Screen:getRotationMode()~=0 and Screen:getRotationMode()~=2) then
        return log("skip","screen_not_upright")
    end
    local path,name=choose(epoch)
    if not path then return log("skip",name) end
    local widget=ImageWidget:new{file=path,file_do_cache=false,width=w,height=h}
    local ok,err=pcall(function()
        widget:getSize()
        if widget:getOriginalWidth()~=w or widget:getOriginalHeight()~=h then return log("skip","decoded_size_mismatch") end
        if not self.enabled or not calendarEnabled() or not locked(power,"before_paint",wake) or nativeActive() then
            return log("skip","state_changed")
        end
        widget:paintTo(Screen.bb,0,0)
        Screen:refreshFull(0,0,w,h)
        log("drawn",name)
        log("frontlight_after",power:frontlightIntensityHW())
        return true
    end)
    widget:free()
    if not ok then error(err) end
    return err
end
return Plugin
