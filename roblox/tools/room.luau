-- Run by build.sh. Luau allows 200 locals in one function; a script with more does not start at all, in Roblox either.
-- This stops the build when a script does not compile, or when it is about to run out of room at its top level or in Hud.new.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local ROOM = 10 -- how many more locals must still fit
local bad = 0
local function try(path, src, what)
	local ok, err = pcall(luau.compile, src, { optimizationLevel = 1, debugLevel = 1 })
	if not ok then
		bad += 1
		print(`{path}: {what}: {tostring(err):match("^[^\n]+")}`)
	end
	return ok
end
local extra = {}
for i = 1, ROOM do
	extra[i] = "local room" .. i .. " = ... "
end
local more = table.concat(extra)
local function walk(dir)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path)
		elseif name:match("%.luau$") then
			local src = fs.readFile(path)
			if try(path, src, "does not compile") and try(path, more .. src, `fewer than {ROOM} locals left`) and name == "Hud.luau" then
				local head = "function Hud.new(send)\n"
				local _, to = src:find(head, 1, true)
				assert(to, "Hud.new has moved: change tools/room.luau")
				try(path, src:sub(1, to) .. more:gsub("%.%.%.", "send") .. src:sub(to + 1), `Hud.new has fewer than {ROOM} locals left: put a page in do ... end`)
			end
		end
	end
end
walk("src")
if bad > 0 then
	process.exit(1)
end
