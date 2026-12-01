-- Oxc tools (oxlint, oxfmt) run from the project's own node_modules, never from mason,
-- so the editor uses the same version and config as the project's CLI.
--
-- Vite+ projects don't install them directly: they ship as dependencies of vite-plus,
-- and `vp lint` / `vp fmt` run them with extra environment. Without it they silently
-- ignore the `lint`/`fmt` blocks of vite.config.ts and skip type-aware rules.
local M = {}

local root_markers = { { "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock" } }

---@param bufnr integer
---@return string|nil
function M.root(bufnr)
	return vim.fs.root(bufnr, root_markers)
end

---@param dir string
---@return string|nil
local function package_version(dir)
	local ok, pkg = pcall(function()
		return vim.json.decode(table.concat(vim.fn.readfile(dir .. "/package.json"), "\n"))
	end)
	if ok and type(pkg) == "table" and type(pkg.version) == "string" then
		return pkg.version
	end
end

--- The directory of package `name` installed for the project, either directly or as a
--- dependency of vite-plus.
---@param root string
---@param vite_plus string|nil Real path of the project's vite-plus package.
---@param name string
---@return string|nil
local function find_package(root, vite_plus, name)
	local dirs = { root .. "/node_modules/" .. name }
	if vite_plus then
		-- pnpm puts a package's dependencies beside it; npm and yarn nest them when they
		-- can't hoist them.
		table.insert(dirs, vim.fs.dirname(vite_plus) .. "/" .. name)
		table.insert(dirs, vite_plus .. "/node_modules/" .. name)
	end
	for _, dir in ipairs(dirs) do
		if vim.uv.fs_stat(dir) then
			return dir
		end
	end
end

--- Finds the project's copy of an Oxc tool, or nil when the project doesn't install it.
---@param root string
---@param name "oxlint"|"oxfmt"
---@return { cmd: string, env: table<string, string> }|nil
function M.tool(root, name)
	local vite_plus = vim.uv.fs_realpath(root .. "/node_modules/vite-plus")
	local pkg = find_package(root, vite_plus, name)
	local cmd = pkg and pkg .. "/bin/" .. name
	if not cmd or vim.fn.executable(cmd) ~= 1 then
		return nil
	end

	local env = {}
	if vite_plus then
		-- The environment `vp` gives them: read the root vite.config.ts, without running
		-- its plugins, and lint types with the tsrs that vite-plus ships.
		env.VP_VERSION = package_version(vite_plus) or "unknown"
		env.VP_RESOLVING_CONFIG_METADATA = "1"
		local tsrs = find_package(root, vite_plus, "tsrs")
		if name == "oxlint" and tsrs then
			env.OXLINT_TSGOLINT_PATH = tsrs .. "/bin/tsrs-lint"
		end
	end
	return { cmd = cmd, env = env }
end

--- Applies oxlint's safe fixes to the buffer, waiting for the server. Does nothing
--- where oxlint isn't attached.
---@param bufnr integer
function M.fix_all(bufnr)
	local client = vim.lsp.get_clients({ bufnr = bufnr, name = "oxlint" })[1]
	if not client then
		return
	end
	-- oxlint answers `only = { "source.fixAll" }` with its "source.fixAll.oxc" action, but
	-- returns nothing when asked for "source.fixAll.oxc" itself.
	local response = client:request_sync("textDocument/codeAction", {
		textDocument = { uri = vim.uri_from_bufnr(bufnr) },
		range = {
			start = { line = 0, character = 0 },
			["end"] = { line = vim.api.nvim_buf_line_count(bufnr), character = 0 },
		},
		context = { only = { "source.fixAll" }, diagnostics = {} },
	}, 1000, bufnr)
	for _, action in ipairs(response and response.result or {}) do
		if action.kind == "source.fixAll.oxc" and action.edit then
			vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
		end
	end
end

return M
