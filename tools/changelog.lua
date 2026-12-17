-- The Markdown file is the source. WoW can only load the released notes as Lua.
local action, nextVersion = arg[1], arg[2]
local function read(path)
    local file = assert(io.open(path))
    local text = assert(file:read("*a"))
    file:close()
    return text
end

local function write(path, text)
    local file = assert(io.open(path, "w"))
    assert(file:write(text))
    assert(file:close())
end

local header = "# iTell changelog\n\n## Unreleased\n"
local source = read("CHANGELOG.md")
assert(source:sub(1, #header) == header, "Expected ## Unreleased at the top of CHANGELOG.md")
local pending, releases, seen = {}, {}, {}
local changes = pending
for line in source:sub(#header + 1):gmatch("[^\n]+") do
    local note = line:match("^%- (%S.*)$")
    if note then
        changes[#changes + 1] = note
    else
        local version, date = line:match("^## v(%d+%.%d+%.%d+) %- (%d%d%d%d%-%d%d%-%d%d)$")
        assert(version, "Expected a release heading or a single-line bullet in CHANGELOG.md: " .. line)
        assert(not seen[version], "Duplicate changelog version " .. version)
        seen[version] = true
        changes = {}
        releases[#releases + 1] = {version=version, date=date, changes=changes}
    end
end
for _, release in ipairs(releases) do
    assert(#release.changes > 0, "Missing changes for " .. release.version)
end
local version = read("iTell.toc"):match("## Version: (%S+)")
assert(releases[1] and releases[1].version == version, "Latest changelog version must match iTell.toc")

local function markdown(release)
    return ("## v%s - %s\n\n- %s\n"):format(release.version, release.date, table.concat(release.changes, "\n- "))
end

if action == "latest" then
    io.write(markdown(releases[1]))
    return
elseif action == "release" then
    assert(nextVersion and nextVersion:match("^%d+%.%d+%.%d+$") and not seen[nextVersion], "Expected a new version")
    -- Always drain the Git log pipe, but use its subjects only for unannotated pushes.
    local useSubjects = #pending == 0
    for line in io.lines() do
        local subject = line:match("^%s*(.-)%s*$")
        if useSubjects and subject ~= "" then pending[#pending + 1] = subject end
    end
    if #pending == 0 then pending[1] = "Maintenance release." end
    table.insert(releases, 1, {version=nextVersion, date=os.date("!%Y-%m-%d"), changes=pending})
    local sections = {header}
    for _, release in ipairs(releases) do sections[#sections + 1] = markdown(release) end
    write("CHANGELOG.md", table.concat(sections, "\n"))
end

local path = "src/Changelog.lua"
local lines = {"-- Generated from CHANGELOG.md by tools/changelog.lua.", "local _, ns = ...", "ns.changelog = {"}
for _, release in ipairs(releases) do
    lines[#lines + 1] = ('    {version=%q, date=%q, changes={'):format(release.version, release.date)
    for _, note in ipairs(release.changes) do
        lines[#lines + 1] = ("        %q,"):format(note)
    end
    lines[#lines + 1] = "    }},"
end
local lua = table.concat(lines, "\n") .. "\n}\n"
if action == "check" then
    assert(read(path) == lua, "Stale " .. path .. ". Run lua5.1 tools/changelog.lua generate")
elseif action == "generate" or action == "release" then
    write(path, lua)
else
    error("Usage: lua5.1 tools/changelog.lua check | generate | latest | release X.Y.Z < subjects")
end
