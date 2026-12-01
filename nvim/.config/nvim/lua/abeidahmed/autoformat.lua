-- https://github.com/stevearc/conform.nvim

-- The project's oxfmt for the buffer, or nil when the project doesn't install it.
local function oxfmt(bufnr)
	local oxc = require("abeidahmed.oxc")
	local root = oxc.root(bufnr)
	return root and oxc.tool(root, "oxfmt")
end

-- Formats with the project's oxfmt where it has one, else with `fallback`.
local function oxfmt_or(fallback)
	return function(bufnr)
		if oxfmt(bufnr) then
			return { "oxfmt" }
		end
		return fallback
	end
end

return {
	"stevearc/conform.nvim",
	event = { "BufWritePre" },
	cmd = { "ConformInfo" },
	keys = {
		{
			"<leader>f",
			function()
				require("conform").format({ async = true, lsp_format = "fallback" })
			end,
			mode = "",
			desc = "[F]ormat buffer",
		},
	},
	opts = {
		notify_on_error = false,
		format_on_save = function(bufnr)
			-- Apply oxlint's safe fixes here rather than in a BufWritePre autocmd of our own:
			-- conform runs this before formatting, so oxfmt always formats the fixed code.
			require("abeidahmed.oxc").fix_all(bufnr)

			-- Disable "format_on_save lsp_fallback" for languages that don't have a well standardized coding style.
			local disable_filetypes = { c = true, cpp = true }
			if disable_filetypes[vim.bo[bufnr].filetype] then
				return nil
			else
				return {
					timeout_ms = 500,
					lsp_format = "fallback",
				}
			end
		end,
		formatters_by_ft = {
			go = { "goimports", "gofmt" },
			lua = { "stylua" },
			rust = { "rustfmt" },
			javascript = oxfmt_or({ "eslint_d" }),
			typescript = oxfmt_or({ "eslint_d" }),
			javascriptreact = oxfmt_or({ "prettierd", "eslint_d" }),
			typescriptreact = oxfmt_or({ "eslint_d" }),
			vue = oxfmt_or({ "eslint_d" }),
			svelte = oxfmt_or({ "eslint_d" }),
			-- Other languages oxfmt formats. Elsewhere they keep the LSP fallback.
			json = oxfmt_or({}),
			jsonc = oxfmt_or({}),
			json5 = oxfmt_or({}),
			css = oxfmt_or({}),
			scss = oxfmt_or({}),
			html = oxfmt_or({}),
			markdown = oxfmt_or({}),
			yaml = oxfmt_or({}),
			graphql = oxfmt_or({}),
			handlebars = oxfmt_or({}),
			["javascript.glimmer"] = { "prettier", stop_after_first = true },
			["typescript.glimmer"] = { "prettier", stop_after_first = true },
			["*"] = { "trim_whitespace" },
		},
		formatters = {
			-- Runs from the project (see abeidahmed/oxc.lua). `command` is evaluated before
			-- `condition`, so it must not fail when the project has no oxfmt.
			oxfmt = {
				condition = function(_, ctx)
					return oxfmt(ctx.buf) ~= nil
				end,
				command = function(_, ctx)
					local tool = oxfmt(ctx.buf)
					return tool and tool.cmd or "oxfmt"
				end,
				env = function(_, ctx)
					local tool = oxfmt(ctx.buf)
					return tool and tool.env or {}
				end,
				cwd = function(_, ctx)
					return require("abeidahmed.oxc").root(ctx.buf)
				end,
				args = { "--stdin-filepath", "$FILENAME" },
				stdin = true,
			},
			-- Only require the project's prettier.
			-- Don't format with prettier if project hasn't installed it.
			prettierd = {
				required_cwd = true,
			},
			-- Force eslint_d to use the its bundled ESLint.
			eslint_d = {
				env = {
					ESLINT_D_ROOT = "/home/abeid/.local/share/nvim/mason/packages/eslint_d/node_modules/eslint_d/node_modules",
				},
			},
		},
	},
}
