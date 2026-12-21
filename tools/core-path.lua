-- Finds the XpieUI-Core repo for an addon repo's Lua tools (tests, data builds). Same rules as
-- core-path.ps1:
--   1. the XPIEUI_CORE environment variable, if set
--   2. otherwise <repo root>/../XpieUI-Core
--   3. otherwise stop with a clear message
-- Usage, from an addon repo's test runner (run from that repo's root):
--   local core = dofile(os.getenv("XPIEUI_CORE") and (os.getenv("XPIEUI_CORE") .. "/tools/core-path.lua")
--     or "../XpieUI-Core/tools/core-path.lua")(".")
--   local H = dofile(core .. "/tools/test/harness.lua")
-- The function takes the calling repo's root and returns Core's repo root (forward slashes).
return function(repoRoot)
	repoRoot = (repoRoot or "."):gsub("\\", "/"):gsub("/+$", "")
	local function IsCore(path)
		local f = io.open(path .. "/tools/test/harness.lua", "r")
		if f then
			f:close()
			return true
		end
		return false
	end
	local env = os.getenv("XPIEUI_CORE")
	if env and env ~= "" then
		env = env:gsub("\\", "/"):gsub("/+$", "")
		if IsCore(env) then
			return env
		end
		error(("XPIEUI_CORE is set to %s, but there is no XpieUI-Core repo there (tools/test/harness.lua missing)."):format(env), 0)
	end
	local sibling = repoRoot .. "/../XpieUI-Core"
	if IsCore(sibling) then
		return sibling
	end
	error("XpieUI-Core not found next to this repo. Clone it to ..\\XpieUI-Core or set XPIEUI_CORE.", 0)
end
