local addon, ns = ...
local events = CreateFrame("Frame")

function ns.UI:Sound()
    local sound = ns.sounds[self.opts.sound]
    if not sound or not PlaySound then return end
    local id = (SOUNDKIT and SOUNDKIT[sound.kit]) or sound.id
    pcall(PlaySound, id, "Master")
end

local function received(peer, text, sent)
    local ui, store = ns.ui, ns.store
    local thread = store:Add(peer, text, sent)
    local reading = ui.chat:IsVisible() and store.active == thread
    if not sent and not thread.muted then
        local combat = InCombatLockdown()
        if not (combat and ui.opts.quiet) then ui:Sound() end
        if ui.opts.flash and FlashClientIcon then pcall(FlashClientIcon) end
        local mode = ui.opts.popup
        if not ui.frame:IsShown() and (mode == "always" or mode == "safe" and not combat) then
            ui:ShowThread(thread)
            return
        end
    end
    if reading then ui:RenderMessages(not ui:AtEnd()) end
    if ui.history:IsVisible() then ui:Results() end
    ui:UpdateTabs()
end

local function toggle()
    if not ns.ui then return end
    if ns.ui.frame:IsShown() then ns.ui.frame:Hide() else ns.ui:Open() end
end

iTell_OnAddonCompartmentClick = toggle
SLASH_ITELL1, SLASH_ITELL2 = "/itell", "/it"
SlashCmdList.ITELL = function(input)
    local command = input:match("^%s*(.-)%s*$")
    local ui = ns.ui
    if not ui then return end
    local key = command:lower()
    if key == "" then toggle()
    elseif key == "options" or key == "settings" then ui:ShowOptions()
    elseif key == "history" then ui:ShowHistory()
    elseif key == "new" then ui:NewChat(true)
    elseif key == "reset" then
        ui:ResetAppearance()
        ui:Open()
    else ui:Start(command) end
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(frame, event, ...)
    if event == "ADDON_LOADED" then
        if ... == "Blizzard_Settings" and ns.ui then
            frame:UnregisterEvent(event)
            ns.ui:RegisterSettings()
            return
        end
        if ... ~= addon then return end
        iTellDB = iTellDB or {}
        ns.store = ns.NewStore(iTellDB)
        frame:RegisterEvent("PLAYER_LOGOUT")
        ns.ui = ns.CreateWindow(ns.store)
        frame:RegisterEvent("CHAT_MSG_WHISPER")
        frame:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
        frame:RegisterEvent("CHAT_MSG_BN_WHISPER")
        frame:RegisterEvent("CHAT_MSG_BN_WHISPER_INFORM")
        if ns.ui:RegisterSettings() then frame:UnregisterEvent(event) end
    elseif event == "PLAYER_LOGOUT" then
        ns.store:Save()
    else
        local peer, text, sent = ns.Decode(event, ...)
        if peer then received(peer, text, sent) end
    end
end)
