local _, ns = ...

-- Keys are the English UI strings. Never translate player input, names, messages
-- or stable saved option values. Locale modules can add dictionaries here.
ns.locales = {}
local locale = GetLocale and GetLocale() or "enUS"
function ns.L(key)
    local strings = ns.locales[locale]
    return strings and strings[key] or key
end
