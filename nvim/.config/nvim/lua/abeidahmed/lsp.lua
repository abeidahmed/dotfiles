return {
	"neovim/nvim-lspconfig",
	dependencies = {
		-- Automatically install LSPs and related tools to stdpath for Neovim
		-- Mason must be loaded before its dependents so we need to set it up here.
		-- NOTE: `opts = {}` is the same as calling `require("mason").setup({})`
		{ "mason-org/mason.nvim", opts = {} },
		"mason-org/mason-lspconfig.nvim",
		"WhoIsSethDaniel/mason-tool-installer.nvim",

		-- Useful status updates for LSP.
		{ "j-hui/fidget.nvim", opts = {} },

		-- Allows extra capabilities provided by blink.cmp
		"saghen/blink.cmp",
	},
	config = function()
		vim.api.nvim_create_autocmd("LspAttach", {
			group = vim.api.nvim_create_augroup("abeidahmed-lsp-attach", { clear = true }),
			callback = function(event)
				-- We create a function that lets us more easily define mappings specific
				-- for LSP related items. It sets the mode, buffer and description for us each time.
				local map = function(keys, func, desc, mode)
					mode = mode or "n"
					vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
				end

				-- Neovim 0.11+ ships default LSP maps on attach: K (hover), grn (rename),
				-- grr (references), gra (code action), gri (implementation), grt (type
				-- definition), gO (document symbols), <C-s> (signature help, insert mode).
				-- We only add what isn't covered by a default (or where we prefer our own).
				map("<space>rn", vim.lsp.buf.rename, "[R]e[n]ame")
				map("gd", vim.lsp.buf.definition, "[G]oto [D]efinition")
				map("gl", vim.diagnostic.open_float, "Open Diagnostic Float")
				map("<space>ca", vim.lsp.buf.code_action, "[C]ode [A]ction", { "n", "x" })
			end,
		})

		-- Diagnostic config
		vim.diagnostic.config({
			severity_sort = true,
			float = { border = "rounded", source = "if_many" },
			underline = { severity = vim.diagnostic.severity.ERROR },
			signs = {
				text = {
					[vim.diagnostic.severity.ERROR] = "󰅚 ",
					[vim.diagnostic.severity.WARN] = "󰀪 ",
					[vim.diagnostic.severity.INFO] = "󰋽 ",
					[vim.diagnostic.severity.HINT] = "󰌶 ",
				},
			},
			virtual_text = false,
		})

		-- LSP servers and clients communicate which features they support.
		--  By default, Neovim doesn't support everything in the LSP specification.
		--  blink.cmp adds *more* capabilities (e.g. richer completion), so we broadcast
		--  those to every server via the "*" pseudo-config below.
		vim.lsp.config("*", {
			capabilities = require("blink.cmp").get_lsp_capabilities(),
		})

		-- Per-server overrides. nvim-lspconfig ships sane `lsp/<server>.lua` defaults for
		-- each of these, so we only override where the default isn't enough.
		vim.lsp.config("lua_ls", {
			settings = {
				Lua = {
					completion = { callSnippet = "Replace" },
					telemetry = { enable = false },
				},
			},
		})

		-- TypeScript 7+ is the native (Go) compiler and ships no tsserver.js, so vtsls can't
		-- load the workspace version and silently falls back to its bundled TS 5.x, which
		-- lacks newer libs (e.g. "esnext.temporal": "Cannot find name 'Temporal'"). In those
		-- workspaces we run the workspace's own `tsc --lsp` (lspconfig's tsgo config) instead.
		local ts_root_markers = { { "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock" } }

		-- Returns the workspace tsc binary when the workspace TypeScript is 7+, else nil.
		local function native_tsc(root)
			local ok, pkg = pcall(function()
				return vim.json.decode(
					table.concat(vim.fn.readfile(root .. "/node_modules/typescript/package.json"), "\n")
				)
			end)
			local major = ok
				and type(pkg) == "table"
				and type(pkg.version) == "string"
				and tonumber(pkg.version:match("^(%d+)"))
			if major and major >= 7 then
				return root .. "/node_modules/.bin/tsc"
			end
		end

		vim.lsp.config("tsgo", {
			cmd = function(dispatchers, config)
				return vim.lsp.rpc.start(
					{ native_tsc(config.root_dir), "--lsp", "--stdio" },
					dispatchers,
					{ cwd = config.root_dir }
				)
			end,
			root_dir = function(bufnr, on_dir)
				local root = vim.fs.root(bufnr, ts_root_markers)
				if root and native_tsc(root) then
					on_dir(root)
				end
			end,
		})

		-- Use vtsls instead of ts_ls for better Vue 3 support. The default filetypes omit
		-- vue, and the Vue global plugin must be wired into tsserver.
		vim.lsp.config("vtsls", {
			filetypes = { "typescript", "javascript", "javascriptreact", "typescriptreact", "vue" },
			-- Step aside for tsgo in TS 7+ workspaces (vue still needs vtsls + the Vue plugin).
			root_dir = function(bufnr, on_dir)
				local root = vim.fs.root(bufnr, ts_root_markers)
				if root and (vim.bo[bufnr].filetype == "vue" or not native_tsc(root)) then
					on_dir(root)
				end
			end,
			settings = {
				vtsls = {
					tsserver = {
						globalPlugins = {
							{
								name = "@vue/typescript-plugin",
								location = vim.fn.stdpath("data")
									.. "/mason/packages/vue-language-server/node_modules/@vue/language-server",
								languages = { "vue" },
								configNamespace = "typescript",
								enableForWorkspaceTypeScriptVersions = true,
							},
						},
					},
				},
			},
		})

		-- ruby-lsp comes from rbenv, not mason. The default lsp/ruby_lsp.lua already sets
		-- cmd, filetypes ({"ruby","eruby"}), root_markers and formatter="auto"; we only need
		-- to silence the Rails pending-migrations prompt.
		-- See: https://shopify.github.io/ruby-lsp/editors.html#built-in-vimlsp
		vim.lsp.config("ruby_lsp", {
			init_options = {
				addonSettings = {
					["Ruby LSP Rails"] = {
						enablePendingMigrationsPrompt = false,
					},
				},
			},
		})

		-- oxlint runs from the project (see abeidahmed/oxc.lua), so it only attaches where
		-- the project installs it, directly or through vite-plus.
		local oxc = require("abeidahmed.oxc")
		vim.lsp.config("oxlint", {
			cmd = function(dispatchers, config)
				local oxlint = oxc.tool(config.root_dir, "oxlint")
				return vim.lsp.rpc.start(
					{ oxlint.cmd, "--lsp" },
					dispatchers,
					{ cwd = config.root_dir, env = oxlint.env }
				)
			end,
			filetypes = {
				"javascript",
				"javascriptreact",
				"javascript.jsx",
				"typescript",
				"typescriptreact",
				"typescript.tsx",
				"vue",
				"svelte",
			},
			root_dir = function(bufnr, on_dir)
				local root = oxc.root(bufnr)
				if root and oxc.tool(root, "oxlint") then
					on_dir(root)
				end
			end,
		})

		-- Run clippy instead of `cargo check` on save for richer lints.
		vim.lsp.config("rust_analyzer", {
			settings = {
				["rust-analyzer"] = {
					check = { command = "clippy" },
				},
			},
		})

		-- vue_ls, eslint, cssls and gopls run with nvim-lspconfig's defaults.
		-- tsgo and oxlint are not mason-installed: they run the workspace's own binaries.
		local servers =
			{ "lua_ls", "vtsls", "tsgo", "oxlint", "vue_ls", "eslint", "cssls", "gopls", "ruby_lsp", "rust_analyzer" }

		-- mason installs the server binaries (vim.lsp.enable only launches what's on PATH).
		-- ruby_lsp is excluded here because it resolves from rbenv, not mason.
		require("mason-tool-installer").setup({
			ensure_installed = { "lua_ls", "vtsls", "vue_ls", "eslint", "cssls", "gopls", "rust_analyzer", "stylua" },
		})

		-- mason-lspconfig stays only as the lspconfig->mason name-mapper used by
		-- mason-tool-installer. We enable servers ourselves, so turn off its auto-enable.
		require("mason-lspconfig").setup({ automatic_enable = false })

		vim.lsp.enable(servers)
	end,
}
