-- =============================================================================
-- Elite Neovim Config (lazy.nvim)
-- =============================================================================

vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Core options
local opt = vim.opt
opt.number = true
opt.relativenumber = true
opt.tabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true
opt.wrap = false
opt.swapfile = false
opt.backup = false
opt.undodir = vim.fn.expand("~/.vim/undodir")
opt.undofile = true
opt.hlsearch = false
opt.incsearch = true
opt.termguicolors = true
opt.scrolloff = 8
opt.signcolumn = "yes"
opt.isfname:append("@-@")
opt.updatetime = 50
opt.colorcolumn = "100"
opt.cursorline = true
opt.splitright = true
opt.splitbelow = true
opt.clipboard = "unnamedplus"
opt.ignorecase = true
opt.smartcase = true
opt.mouse = "a"

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({ "git", "clone", "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
    -- Colorscheme
    { "folke/tokyonight.nvim",
        priority = 1000,
        config = function()
            require("tokyonight").setup({ style = "night", transparent = false })
            vim.cmd.colorscheme("tokyonight-night")
        end,
    },

    -- File explorer
    { "nvim-neo-tree/neo-tree.nvim",
        branch = "v3.x",
        dependencies = { "nvim-lua/plenary.nvim", "nvim-tree/nvim-web-devicons", "MunifTanjim/nui.nvim" },
        keys = { { "<leader>e", "<cmd>Neotree toggle<CR>", desc = "Toggle file explorer" } },
    },

    -- Fuzzy finder
    { "nvim-telescope/telescope.nvim",
        tag = "0.1.8",
        dependencies = { "nvim-lua/plenary.nvim",
            { "nvim-telescope/telescope-fzf-native.nvim", build = "make" } },
        config = function()
            local t = require("telescope")
            t.setup({ defaults = { layout_strategy = "horizontal",
                file_ignore_patterns = { "node_modules", ".git", "__pycache__" } } })
            t.load_extension("fzf")
        end,
        keys = {
            { "<leader>ff", "<cmd>Telescope find_files<CR>",  desc = "Find files" },
            { "<leader>fg", "<cmd>Telescope live_grep<CR>",   desc = "Live grep" },
            { "<leader>fb", "<cmd>Telescope buffers<CR>",     desc = "Buffers" },
            { "<leader>fh", "<cmd>Telescope help_tags<CR>",   desc = "Help" },
            { "<leader>fr", "<cmd>Telescope oldfiles<CR>",    desc = "Recent files" },
        },
    },

    -- Treesitter
    { "nvim-treesitter/nvim-treesitter",
        build = ":TSUpdate",
        config = function()
            require("nvim-treesitter.configs").setup({
                ensure_installed = { "lua", "python", "rust", "go", "javascript",
                    "typescript", "tsx", "json", "yaml", "toml", "markdown",
                    "bash", "c", "cpp", "java", "sql", "html", "css" },
                highlight = { enable = true },
                indent    = { enable = true },
                incremental_selection = { enable = true },
            })
        end,
    },

    -- LSP
    { "neovim/nvim-lspconfig",
        dependencies = {
            "williamboman/mason.nvim",
            "williamboman/mason-lspconfig.nvim",
            "j-hui/fidget.nvim",
        },
        config = function()
            require("mason").setup()
            require("mason-lspconfig").setup({
                ensure_installed = { "pyright", "rust_analyzer", "gopls",
                    "tsserver", "lua_ls", "clangd", "jdtls" },
                automatic_installation = true,
            })
            local lsp = require("lspconfig")
            local on_attach = function(_, bufnr)
                local map = function(k, f, d)
                    vim.keymap.set("n", k, f, { buffer = bufnr, desc = d })
                end
                map("gd",  vim.lsp.buf.definition,     "Go to definition")
                map("gr",  require("telescope.builtin").lsp_references, "References")
                map("K",   vim.lsp.buf.hover,           "Hover docs")
                map("<leader>ca", vim.lsp.buf.code_action, "Code action")
                map("<leader>rn", vim.lsp.buf.rename,   "Rename")
                map("<leader>f",  function() vim.lsp.buf.format({ async=true }) end, "Format")
            end
            local caps = require("cmp_nvim_lsp").default_capabilities()
            for _, srv in ipairs({ "pyright","rust_analyzer","gopls","tsserver","lua_ls","clangd" }) do
                lsp[srv].setup({ on_attach = on_attach, capabilities = caps })
            end
            require("fidget").setup({})
        end,
    },

    -- Autocompletion
    { "hrsh7th/nvim-cmp",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp", "hrsh7th/cmp-buffer",
            "hrsh7th/cmp-path",     "hrsh7th/cmp-cmdline",
            "L3MON4D3/LuaSnip",     "saadparwaiz1/cmp_luasnip",
            "rafamadriz/friendly-snippets",
        },
        config = function()
            local cmp = require("cmp")
            local luasnip = require("luasnip")
            require("luasnip.loaders.from_vscode").lazy_load()
            cmp.setup({
                snippet = { expand = function(args) luasnip.lsp_expand(args.body) end },
                mapping = cmp.mapping.preset.insert({
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<CR>"]      = cmp.mapping.confirm({ select = true }),
                    ["<Tab>"]     = cmp.mapping(function(fb)
                        if cmp.visible() then cmp.select_next_item()
                        elseif luasnip.expand_or_jumpable() then luasnip.expand_or_jump()
                        else fb() end end, { "i","s" }),
                }),
                sources = cmp.config.sources({
                    { name = "nvim_lsp" }, { name = "luasnip" },
                    { name = "buffer"  }, { name = "path"    },
                }),
            })
        end,
    },

    -- Status line
    { "nvim-lualine/lualine.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        config = function()
            require("lualine").setup({
                options = { theme = "tokyonight", globalstatus = true },
                sections = {
                    lualine_a = { "mode" },
                    lualine_b = { "branch", "diff", "diagnostics" },
                    lualine_c = { { "filename", path = 1 } },
                    lualine_x = { "encoding", "fileformat", "filetype" },
                    lualine_y = { "progress" },
                    lualine_z = { "location" },
                },
            })
        end,
    },

    -- Git
    { "lewis6991/gitsigns.nvim",    config = true },
    { "tpope/vim-fugitive" },

    -- Quality of life
    { "windwp/nvim-autopairs",      event = "InsertEnter", config = true },
    { "numToStr/Comment.nvim",      config = true },
    { "folke/which-key.nvim",       event = "VeryLazy", config = true },
    { "lukas-reineke/indent-blankline.nvim", main = "ibl", config = true },
    { "RRethy/vim-illuminate" },
    { "folke/trouble.nvim",
        keys = { { "<leader>xx", "<cmd>TroubleToggle<CR>", desc = "Diagnostics" } },
    },

    -- Terminal
    { "akinsho/toggleterm.nvim",
        version = "*",
        config = function()
            require("toggleterm").setup({ size = 20, open_mapping = [[<C-\>]], direction = "float" })
        end,
    },
}, {
    ui = { border = "rounded" },
    performance = {
        rtp = {
            disabled_plugins = { "gzip", "matchit", "matchparen",
                "netrwPlugin", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
        },
    },
})

-- =============================================================================
-- KEYMAPS
-- =============================================================================
local map = vim.keymap.set

-- Window navigation
map("n", "<C-h>", "<C-w>h")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")
map("n", "<C-l>", "<C-w>l")

-- Move lines
map("v", "J", ":m '>+1<CR>gv=gv")
map("v", "K", ":m '<-2<CR>gv=gv")

-- Keep cursor centered
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")
map("n", "n",     "nzzzv")
map("n", "N",     "Nzzzv")

-- Better paste
map("x", "<leader>p", [["_dP]], { desc = "Paste without yank" })

-- Quick save/quit
map("n", "<leader>w", "<cmd>w<CR>",  { desc = "Save" })
map("n", "<leader>q", "<cmd>q<CR>",  { desc = "Quit" })
map("n", "<leader>Q", "<cmd>qa!<CR>", { desc = "Quit all" })

-- Split management
map("n", "<leader>sv", "<cmd>vsplit<CR>", { desc = "Vertical split" })
map("n", "<leader>sh", "<cmd>split<CR>",  { desc = "Horizontal split" })

-- Buffer navigation
map("n", "<S-l>", "<cmd>bnext<CR>")
map("n", "<S-h>", "<cmd>bprevious<CR>")
map("n", "<leader>bd", "<cmd>bdelete<CR>", { desc = "Delete buffer" })

-- Clear search highlight
map("n", "<Esc>", "<cmd>noh<CR>")
