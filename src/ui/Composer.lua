local _, ns = ...
local UI = ns.UI

-- A link, including its color wrapper and localized label, is one unit.
-- Don't guess a split point inside incomplete formatting or a pasted control.
local function tokenEnd(text, i)
    local byte = text:byte(i)
    if byte == 124 then
        local kind = text:sub(i+1,i+1)
        if kind == "|" then return i+1 end
        if kind == "H" then
            local _, last = text:find("|H.-|h.-|h",i)
            return last
        end
        if kind == "c" or kind == "T" or kind == "A" then
            local _, last = text:find(kind == "c" and "|r" or kind == "T" and "|t" or "|a", i+2, true)
            return last
        end
        return nil
    end
    if byte < 32 or byte == 127 then return nil end
    if byte < 128 then return i end
    if byte < 194 or byte > 244 then return nil end
    local last = i + (byte < 224 and 1 or byte < 240 and 2 or 3)
    for j = i+1,last do
        local nextByte = text:byte(j)
        if not nextByte or nextByte < 128 or nextByte > 191 then return nil end
        if j == i+1 and ((byte == 224 and nextByte < 160) or (byte == 237 and nextByte > 159)
            or (byte == 240 and nextByte < 144) or (byte == 244 and nextByte > 143)) then return nil end
    end
    return last
end

function ns.SplitDraft(text, prefixBytes)
    if text:find("%c") then return nil, "Send one line at a time." end
    local parts, i, start, space = {}, 1, 1, nil
    local limit = 255 - (prefixBytes or 0)
    while i <= #text do
        local last = tokenEnd(text,i)
        if not last then return nil, "Check the pasted text and links first." end
        if last-start+1 > limit then
            if i == start then return nil, "One link is too long. Shorten this reply." end
            local cut = space and space >= start + limit/2 and space or i-1
            local part = text:sub(start, cut)
            if not part:find("%S") then return nil, "Remove extra spaces before splitting." end
            parts[#parts+1] = part
            start, space, limit = cut+1, nil, 255
        else
            if text:sub(i,last) == " " then space = i end
            i = last+1
        end
    end
    local remainder = text:sub(start)
    if not remainder:find("%S") then return nil, "Remove extra spaces before splitting." end
    parts[#parts+1] = remainder
    return parts
end

local function fail(ui, reason)
    ui.error.label:SetText(ns.L(reason))
    ui.error:Show()
    return true
end

local function prefix(t)
    if not t or not t.replyLine then return "" end
    for _, line in ipairs(t.lines) do
        if line == t.replyLine then return ns.Quote(line.text) end
    end
    t.replyLine = nil
    return ""
end

local function begin(ui)
    local t = ui.store.active
    if not t or not ui:Reveal(t) then return end
    local text = ui.input:GetText()
    if t.split then
        local combined = text .. table.concat(t.split.parts)
        if #combined > 1024 then return fail(ui, "Shorten this part before joining the remaining draft.") end
        t.draftPrivate = t.draftPrivate or t.split.private
        t.split = nil
        ui.input:SetText(combined)
    else
        local parts, err = ns.SplitDraft(text, #prefix(t))
        if not parts then return fail(ui, err) end
        if #parts < 2 then return end
        local private = t.draftPrivate or ui.store:IsPrivate(t) or (t.replyLine and t.replyLine.private)
        t.split = {index=1, count=#parts, parts=parts, private=private}
        t.expanded = true
        ui.input:SetText(table.remove(parts,1))
    end
    ui:UpdateComposer()
    ui.input:SetFocus()
end

-- Only the explicit part button can advance a split. The Enter binding never
-- dispatches a second part, even when held down or used to dismiss a popup.
function UI:ConfirmPart(clicked)
    local t = self.store.active
    if not t or not self.chat:IsVisible() or not self:Reveal(t) then return true end
    local text, split, quote = self.input:GetText(), t.split, prefix(t)
    if clicked and not split then return true end
    if split and not clicked then return fail(self, "Review this part and click its Send button.") end
    if #text+#quote > 255 then
        return fail(self, split and "Shorten this part or rejoin and split again." or "Use Split to review this long whisper.")
    end
    if not split and quote == "" and not t.draftPrivate then return false end
    if not text:find("%S") then return fail(self, "Write a message first.") end
    if split and not ns.SplitDraft(text) then return fail(self, "Check the pasted text and links first.") end
    local private = t.draftPrivate or (split and split.private) or (t.replyLine and t.replyLine.private)
    local ok, reason = self:SendDraft(t, quote .. text, private)
    if not ok then return fail(self, reason) end
    t.replyLine = nil
    if split and #split.parts > 0 then
        split.index = split.index + 1
        self.input:SetText(table.remove(split.parts,1))
        self.input:SetFocus()
    else
        t.split, t.draftPrivate = nil, nil
        self.input:SetText("")
        if self.opts.focus then self.input:SetFocus() else self.input:ClearFocus() end
    end
    self:UpdateComposer()
    return true
end

local function place(object, x, y)
    object:ClearAllPoints()
    object:SetPoint("TOPLEFT", object:GetParent(), "TOPLEFT", x, -y)
end

function UI:LayoutComposer(w,h)
    local editor, input = self.composer, self.input
    editor.width, editor.height = w,h
    local t = self.store.active
    local show = t and self:Reveal(t)
    local split = show and t.split
    local quote = show and prefix(t) or ""
    local size = #input:GetText() + #quote
    local expanded = show and (t.expanded or (t.expanded == nil and self.opts.autoExpand and size > 90)) or false
    local canSplit = show and (split ~= nil or size > 255) or false
    local extra = expanded and 54 or 0
    self.composerInset = extra + (quote ~= "" and 40 or canSplit and 8 or 0)
    local width = w - (split and 166 or 107)
    local y = h-48-extra
    place(editor.viewport,49,y)
    editor.viewport:SetSize(width,38+extra)
    editor.viewport:SetShown(show or false)
    local key = t and t.key
    if editor.key ~= key then
        editor.key = key
        editor.viewport:SetVerticalScroll(0)
    end
    if editor.expanded ~= expanded then
        editor.expanded = expanded
        input:SetMultiLine(expanded)
        input:SetTextInsets(14,14,expanded and 6 or 0,expanded and 6 or 0)
        editor.viewport:SetVerticalScroll(0)
    end
    local height = 38
    if expanded then
        editor.probe:SetWidth(width-28)
        editor.probe:SetText(input:GetText())
        height = math.max(38+extra, math.ceil(editor.probe:GetStringHeight())+18)
        editor.probe:SetText("")
    end
    input:SetHeight(height)
    self:ResizeEdit(input,width)
    editor.viewport:UpdateScrollChildRect()
    place(self.bytes,w-160,y-16)
    place(self.delivery,49,y-16)
    self.delivery:SetWidth(w-280)
    -- Keep the private recipient visible by the second input in Split view.
    -- Delivery warnings retain their full space, including in translation.
    local destination=editor.destination
    local label=""
    if self.splitVisible and show then
        label=t.room and self:GroupLabel(t,self:Label(t)) or ns.L("Whisper").." • "..self:Label(t)
    end
    local used=self.delivery:GetText()~="" and self.delivery:GetUnboundedStringWidth()+10 or 0
    destination:SetText(label)
    destination:SetShown(label~="" and w-280-used>=56)
    place(destination,49+used,y-16)
    destination:SetWidth(math.max(1,w-280-used))
    place(self.error,(w-360)/2,h-102-self.composerInset)
    place(editor.expand,9,y-15)
    editor.expand.icon:SetTexCoord(0,1,expanded and 0 or 1,expanded and 1 or 0)
    editor.expand.hint = ns.L(expanded and "Collapse draft" or "Expand draft")
    editor.expand:SetShown(show or false)
    place(editor.split,w-219,y-22)
    editor.split:SetShown(canSplit)
    editor.split.caption:SetText(ns.L(split and "Join" or "Split"))
    place(editor.partSend,w-110,h-47)
    editor.partSend:SetShown(split ~= nil and split ~= false)
    if split then
        editor.partSend.caption:SetText(ns.L("Send %d/%d"):format(split.index,split.count))
        self.send:Hide()
    end
    place(editor.jump,49,y-54)
    editor.jump.caption:SetText(quote)
    editor.jump:SetShown(quote ~= "")
    place(editor.cancel,410,y-54)
    editor.cancel:SetShown(quote ~= "")
    self.bytes:SetText(size .. " / 255")
    self:Color(self.bytes,size>255 and "red" or size>=220 and "ink" or "soft")
end

function UI:RefreshComposer()
    local editor = self.composer
    if not editor or not editor.width then return end
    local inset = self.composerInset
    self:LayoutComposer(editor.width,editor.height)
    if self.composerInset ~= inset then
        self:FitTranscript()
        if self.renderedThread == self.store.active then self:ReflowMessages() end
    end
end

function UI:BuildComposer()
    local editor = {}
    self.composer = editor
    editor.destination = self:Text(self.chat,49,290,240,16,"",11,"ink","LEFT",true)
    editor.viewport = self:Frame(self.chat,49,306,413,38,"ScrollFrame")
    self.input:ClearAllPoints()
    editor.viewport:SetScrollChild(self.input)
    editor.probe = self:Text(self.chat,0,0,385,0,"","message")
    editor.probe:SetWordWrap(true)
    editor.probe:SetNonSpaceWrap(true)
    editor.probe:Hide()
    editor.viewport:EnableMouseWheel(true)
    editor.viewport:SetScript("OnMouseWheel",function(frame,delta)
        local scroll = frame:GetVerticalScroll()-delta*32
        frame:SetVerticalScroll(math.max(0, math.min(frame:GetVerticalScrollRange(),scroll)))
    end)
    self.input:SetScript("OnCursorChanged",function(_,_,y,_,height)
        if not editor.expanded then return end
        local frame, top = editor.viewport, -y
        local scroll = frame:GetVerticalScroll()
        if top < scroll then frame:SetVerticalScroll(math.max(0,top-4))
        elseif top+height > scroll+frame:GetHeight() then frame:SetVerticalScroll(top+height-frame:GetHeight()+4) end
    end)
    editor.expand = self:Button(self.chat,9,291,35,18,"",function()
        local t = self.store.active
        if not t or not self:Reveal(t) then return end
        t.expanded = not editor.expanded
        self:UpdateComposer()
        self.input:SetFocus()
    end, "Expand draft","Down")
    editor.split = self:Button(self.chat,301,282,56,22,"Split",function() begin(self) end,
        "Review separate whispers of at most 255 bytes, or rejoin the remaining draft.")
    editor.partSend = self:Button(self.chat,410,307,97,35,"",function() self:ConfirmPart(true) end)
    self:Style(editor.partSend,"accent","white")
    editor.jump = self:Button(self.chat,49,252,356,27,"",function()
        local t = self.store.active
        if not t or not self:Reveal(t) then return end
        for i,line in ipairs(t.lines) do
            if line == t.replyLine then self:RenderMessages(true,i) return end
        end
    end,"Jump to quoted message")
    self:Style(editor.jump,"active","ink")
    editor.cancel = self:Button(self.chat,410,252,30,27,"",function()
        self.store.active.replyLine = nil
        self:UpdateComposer()
    end,"Cancel reply","Close")
end
