#!/usr/bin/env bash
# =============================================================================
# 04-dev-tools.sh — Developer Tools & Editor Setup
# WSL2 Ubuntu Developer Environment Bootstrap
# Git config (delta pager, aliases), Neovim + lazy.nvim, VS Code extensions,
# cht.sh, tldr, httpie, curlie, mkcert, hey, pre-commit
# =============================================================================

set -euo pipefail
IFS=$'\n\t'

# ---------------------------------------------------------------------------
# Colored logging helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${RESET}  $*"; }
log_ok()      { echo -e "${GREEN}[✔]${RESET}    $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
log_error()   { echo -e "${RED}[✘]${RESET}    $*" >&2; }
log_section() {
    echo -e "\n${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}"
    echo -e "${BOLD}${CYAN}  $*${RESET}"
    echo -e "${BOLD}${CYAN}══════════════════════════════════════════════════${RESET}\n"
}

# ---------------------------------------------------------------------------
# Error trap
# ---------------------------------------------------------------------------
trap 'log_error "Script failed at line ${LINENO}. Exit code: $?"; exit 1' ERR

# ---------------------------------------------------------------------------
# Target user resolution
# ---------------------------------------------------------------------------
if [[ $EUID -eq 0 ]]; then
    TARGET_USER="${SUDO_USER:-root}"
else
    TARGET_USER="$USER"
fi
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)

run_as_user() {
    if [[ $EUID -eq 0 ]]; then
        sudo -u "$TARGET_USER" env HOME="$TARGET_HOME" \
            PATH="$TARGET_HOME/.local/bin:$TARGET_HOME/bin:/usr/local/bin:$PATH" \
            "$@"
    else
        "$@"
    fi
}

sudo_if_needed() {
    if [[ $EUID -eq 0 ]]; then
        "$@"
    else
        sudo "$@"
    fi
}

export DEBIAN_FRONTEND=noninteractive

INSTALLED=()
SKIPPED=()
FAILED=()
mark_installed() { INSTALLED+=("$1"); }
mark_skipped()   { SKIPPED+=("$1"); }
mark_failed()    { FAILED+=("$1"); log_warn "  Failed: $1"; }

# ---------------------------------------------------------------------------
# 1. Git Global Configuration
# ---------------------------------------------------------------------------
log_section "1 · Git Global Configuration"

# Helper: set git config as target user
git_config() {
    run_as_user git config --global "$1" "$2"
}

# Core identity (only if not already set)
if [[ -z "$(run_as_user git config --global user.name 2>/dev/null)" ]]; then
    git_config user.name  "${GIT_USER_NAME:-Developer}"
    git_config user.email "${GIT_USER_EMAIL:-dev@localhost}"
    log_info "Set placeholder git identity. Update with: git config --global user.name / user.email"
else
    log_ok "Git identity already configured."
fi

# Core settings
git_config core.editor         "nvim"
git_config core.autocrlf       "input"
git_config core.whitespace     "trailing-space,space-before-tab"
git_config core.filemode       "true"
git_config pull.rebase         "true"
git_config push.default        "current"
git_config push.autoSetupRemote "true"
git_config fetch.prune         "true"
git_config init.defaultBranch  "main"
git_config color.ui            "auto"
git_config rerere.enabled      "true"   # reuse recorded resolutions
git_config diff.algorithm      "histogram"

# Delta as pager (if available)
if command -v delta &>/dev/null || [[ -f "$TARGET_HOME/.cargo/bin/delta" ]]; then
    git_config core.pager          "delta"
    git_config interactive.diffFilter "delta --color-only"
    git_config delta.navigate      "true"
    git_config delta.light         "false"
    git_config delta.side-by-side  "true"
    git_config delta.line-numbers  "true"
    git_config delta.syntax-theme  "TwoDark"
    log_ok "git-delta configured as pager."
fi

# Git aliases
git_config alias.lg      "log --oneline --graph --decorate --all"
git_config alias.lga     "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit --all"
git_config alias.st      "status -sb"
git_config alias.co      "checkout"
git_config alias.br      "branch -vv"
git_config alias.bra     "branch -avv"
git_config alias.undo    "reset --soft HEAD~1"
git_config alias.unstage "restore --staged"
git_config alias.aliases "config --get-regexp alias"
git_config alias.wip     "!git add -A && git commit -m 'wip: work in progress'"
git_config alias.unwip   "reset HEAD~1"
git_config alias.amend   "commit --amend --no-edit"
git_config alias.tags    "tag -l --sort=-version:refname"
git_config alias.roots   "log --oneline --graph --all --simplify-by-decoration"

log_ok "Git global configuration complete."
mark_installed "git-config"

# ---------------------------------------------------------------------------
# 2. Neovim (latest AppImage or binary)
# ---------------------------------------------------------------------------
log_section "2 · Neovim"

NVIM_BIN="/usr/local/bin/nvim"
NVIM_CONFIG_DIR="$TARGET_HOME/.config/nvim"

if command -v nvim &>/dev/null; then
    NVIM_VER=$(nvim --version | head -1)
    log_ok "Neovim already installed: $NVIM_VER"
    mark_skipped "neovim"
else
    log_info "Installing Neovim (latest release) …"
    NVIM_LATEST=$(curl -fsSL https://api.github.com/repos/neovim/neovim/releases/latest \
        | jq -r '.tag_name' 2>/dev/null || echo "v0.9.5")
    NVIM_URL="https://github.com/neovim/neovim/releases/download/${NVIM_LATEST}/nvim-linux64.tar.gz"

    if curl -fsSL "$NVIM_URL" -o /tmp/nvim-linux64.tar.gz 2>/dev/null; then
        sudo_if_needed tar -C /usr/local -xzf /tmp/nvim-linux64.tar.gz
        # Create symlinks
        sudo_if_needed ln -sf /usr/local/nvim-linux64/bin/nvim /usr/local/bin/nvim
        sudo_if_needed ln -sf /usr/local/nvim-linux64/bin/nvim /usr/local/bin/vi
        rm -f /tmp/nvim-linux64.tar.gz
        log_ok "Neovim installed: $(nvim --version | head -1)"
        mark_installed "neovim"
    else
        # Fallback: apt
        log_warn "GitHub download failed — trying apt …"
        if [[ $EUID -eq 0 ]]; then
            add-apt-repository -y ppa:neovim-ppa/unstable 2>/dev/null || true
            apt-get update -qq
            apt-get install -y -qq neovim 2>/dev/null \
                && log_ok "Neovim installed via apt." && mark_installed "neovim" \
                || mark_failed "neovim"
        else
            sudo add-apt-repository -y ppa:neovim-ppa/unstable 2>/dev/null || true
            sudo apt-get update -qq
            sudo apt-get install -y -qq neovim 2>/dev/null \
                && log_ok "Neovim installed via apt." && mark_installed "neovim" \
                || mark_failed "neovim"
        fi
    fi
fi

# Write Neovim init.lua with lazy.nvim
log_info "Writing Neovim configuration …"
run_as_user mkdir -p "$NVIM_CONFIG_DIR"
run_as_user mkdir -p "$NVIM_CONFIG_DIR/lua"

cat > "$NVIM_CONFIG_DIR/init.lua" << 'NVIM_EOF'
-- =============================================================================
-- ~/.config/nvim/init.lua — WSL2 Neovim Configuration
-- Plugin manager: lazy.nvim  |  Theme: Tokyo Night
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Bootstrap lazy.nvim
-- ---------------------------------------------------------------------------
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git", "clone", "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git",
        "--branch=stable",
        lazypath,
    })
end
vim.opt.rtp:prepend(lazypath)

-- ---------------------------------------------------------------------------
-- Core Options
-- ---------------------------------------------------------------------------
vim.g.mapleader      = " "
vim.g.maplocalleader = " "

local opt = vim.opt

opt.number         = true
opt.relativenumber = true
opt.cursorline     = true
opt.signcolumn     = "yes"
opt.wrap           = false
opt.scrolloff      = 8
opt.sidescrolloff  = 8

opt.expandtab      = true
opt.tabstop        = 4
opt.shiftwidth     = 4
opt.softtabstop    = 4
opt.smartindent    = true

opt.ignorecase     = true
opt.smartcase      = true
opt.hlsearch       = false
opt.incsearch      = true

opt.termguicolors  = true
opt.background     = "dark"
opt.laststatus     = 3   -- global statusline

opt.clipboard      = "unnamedplus"   -- use system clipboard
opt.undofile       = true
opt.undodir        = vim.fn.stdpath("data") .. "/undodir"
opt.swapfile       = false
opt.updatetime     = 250
opt.timeoutlen     = 300

opt.splitright     = true
opt.splitbelow     = true

opt.list           = true
opt.listchars      = { tab = "» ", trail = "·", nbsp = "␣" }

opt.foldmethod     = "expr"
opt.foldexpr       = "nvim_treesitter#foldexpr()"
opt.foldenable     = false   -- don't fold on open

-- ---------------------------------------------------------------------------
-- Plugins via lazy.nvim
-- ---------------------------------------------------------------------------
require("lazy").setup({

    -- ── Theme: Tokyo Night ────────────────────────────────────────────────
    {
        "folke/tokyonight.nvim",
        lazy = false,
        priority = 1000,
        opts = {
            style = "night",
            transparent = false,
            terminal_colors = true,
            styles = {
                comments    = { italic = true },
                keywords    = { italic = true },
                sidebars    = "dark",
                floats      = "dark",
            },
        },
        config = function(_, opts)
            require("tokyonight").setup(opts)
            vim.cmd("colorscheme tokyonight")
        end,
    },

    -- ── Statusline: lualine ────────────────────────────────────────────────
    {
        "nvim-lualine/lualine.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {
            options = {
                theme = "tokyonight",
                globalstatus = true,
                component_separators = "|",
                section_separators   = { left = "", right = "" },
            },
            sections = {
                lualine_a = { "mode" },
                lualine_b = { "branch", "diff", "diagnostics" },
                lualine_c = { { "filename", path = 1 } },
                lualine_x = { "encoding", "fileformat", "filetype" },
                lualine_y = { "progress" },
                lualine_z = { "location" },
            },
        },
    },

    -- ── Treesitter ────────────────────────────────────────────────────────
    {
        "nvim-treesitter/nvim-treesitter",
        build = ":TSUpdate",
        event = { "BufReadPost", "BufNewFile" },
        opts = {
            ensure_installed = {
                "bash", "c", "cpp", "css", "dockerfile", "go", "html",
                "javascript", "json", "lua", "markdown", "markdown_inline",
                "python", "rust", "toml", "tsx", "typescript", "vim",
                "vimdoc", "yaml",
            },
            highlight    = { enable = true },
            indent       = { enable = true },
            auto_install = true,
        },
        config = function(_, opts)
            require("nvim-treesitter.configs").setup(opts)
        end,
    },

    -- ── LSP: mason + lspconfig + mason-lspconfig ──────────────────────────
    {
        "williamboman/mason.nvim",
        build = ":MasonUpdate",
        opts = {},
    },
    {
        "williamboman/mason-lspconfig.nvim",
        dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
        opts = {
            ensure_installed = {
                "pyright", "ts_ls", "rust_analyzer", "gopls",
                "lua_ls", "bashls", "dockerls", "jsonls", "yamlls",
            },
            automatic_installation = true,
        },
    },
    {
        "neovim/nvim-lspconfig",
        event = { "BufReadPre", "BufNewFile" },
        dependencies = {
            "williamboman/mason-lspconfig.nvim",
            "hrsh7th/cmp-nvim-lsp",
            { "folke/neodev.nvim", opts = {} },
        },
        config = function()
            local capabilities = require("cmp_nvim_lsp").default_capabilities()
            local lspconfig    = require("lspconfig")

            -- Key mappings on LSP attach
            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("UserLspConfig", {}),
                callback = function(ev)
                    local opts = { buffer = ev.buf }
                    local map  = vim.keymap.set
                    map("n", "gd",          vim.lsp.buf.definition,     opts)
                    map("n", "gD",          vim.lsp.buf.declaration,    opts)
                    map("n", "gr",          vim.lsp.buf.references,     opts)
                    map("n", "gi",          vim.lsp.buf.implementation, opts)
                    map("n", "K",           vim.lsp.buf.hover,          opts)
                    map("n", "<leader>rn",  vim.lsp.buf.rename,         opts)
                    map("n", "<leader>ca",  vim.lsp.buf.code_action,    opts)
                    map("n", "<leader>f",   function() vim.lsp.buf.format({ async = true }) end, opts)
                    map("n", "[d",          vim.diagnostic.goto_prev,   opts)
                    map("n", "]d",          vim.diagnostic.goto_next,   opts)
                    map("n", "<leader>e",   vim.diagnostic.open_float,  opts)
                end,
            })

            -- Per-server configs
            local servers = {
                pyright = {},
                ts_ls   = {},
                gopls   = {},
                bashls  = {},
                dockerls = {},
                jsonls  = {},
                yamlls  = {},
                lua_ls  = {
                    settings = {
                        Lua = {
                            workspace = { checkThirdParty = false },
                            telemetry = { enable = false },
                        },
                    },
                },
            }
            for server, config in pairs(servers) do
                config.capabilities = capabilities
                lspconfig[server].setup(config)
            end
        end,
    },

    -- ── Completion: nvim-cmp ──────────────────────────────────────────────
    {
        "hrsh7th/nvim-cmp",
        event = "InsertEnter",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-buffer",
            "hrsh7th/cmp-path",
            "hrsh7th/cmp-cmdline",
            "L3MON4D3/LuaSnip",
            "saadparwaiz1/cmp_luasnip",
            "rafamadriz/friendly-snippets",
        },
        config = function()
            local cmp     = require("cmp")
            local luasnip = require("luasnip")
            require("luasnip.loaders.from_vscode").lazy_load()

            cmp.setup({
                snippet = {
                    expand = function(args)
                        luasnip.lsp_expand(args.body)
                    end,
                },
                mapping = cmp.mapping.preset.insert({
                    ["<C-b>"]     = cmp.mapping.scroll_docs(-4),
                    ["<C-f>"]     = cmp.mapping.scroll_docs(4),
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<C-e>"]     = cmp.mapping.abort(),
                    ["<CR>"]      = cmp.mapping.confirm({ select = true }),
                    ["<Tab>"]     = cmp.mapping(function(fallback)
                        if cmp.visible() then
                            cmp.select_next_item()
                        elseif luasnip.expand_or_jumpable() then
                            luasnip.expand_or_jump()
                        else
                            fallback()
                        end
                    end, { "i", "s" }),
                    ["<S-Tab>"]   = cmp.mapping(function(fallback)
                        if cmp.visible() then
                            cmp.select_prev_item()
                        elseif luasnip.jumpable(-1) then
                            luasnip.jump(-1)
                        else
                            fallback()
                        end
                    end, { "i", "s" }),
                }),
                sources = cmp.config.sources({
                    { name = "nvim_lsp" },
                    { name = "luasnip" },
                    { name = "path" },
                }, {
                    { name = "buffer" },
                }),
                formatting = {
                    format = function(entry, item)
                        local kind_icons = {
                            Text          = "󰉿", Method       = "󰆧", Function     = "󰊕",
                            Constructor   = "", Field        = "󰜢", Variable     = "󰀫",
                            Class         = "󰠱", Interface    = "", Module       = "",
                            Property      = "󰜢", Unit         = "󰑭", Value        = "󰎠",
                            Enum          = "", Keyword      = "󰌋", Snippet      = "",
                            Color         = "󰏘", File         = "󰈙", Reference    = "󰈇",
                            Folder        = "󰉋", EnumMember   = "", Constant     = "󰏿",
                            Struct        = "󰙅", Event        = "", Operator     = "󰆕",
                            TypeParameter = "",
                        }
                        item.kind = string.format("%s %s", kind_icons[item.kind] or "", item.kind)
                        item.menu = ({
                            nvim_lsp = "[LSP]",
                            luasnip  = "[Snip]",
                            buffer   = "[Buf]",
                            path     = "[Path]",
                        })[entry.source.name]
                        return item
                    end,
                },
            })
        end,
    },

    -- ── Telescope ─────────────────────────────────────────────────────────
    {
        "nvim-telescope/telescope.nvim",
        branch = "0.1.x",
        dependencies = {
            "nvim-lua/plenary.nvim",
            { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
        },
        keys = {
            { "<leader>ff", "<cmd>Telescope find_files<cr>",              desc = "Find Files" },
            { "<leader>fg", "<cmd>Telescope live_grep<cr>",               desc = "Live Grep" },
            { "<leader>fb", "<cmd>Telescope buffers<cr>",                 desc = "Buffers" },
            { "<leader>fh", "<cmd>Telescope help_tags<cr>",               desc = "Help Tags" },
            { "<leader>fr", "<cmd>Telescope oldfiles<cr>",                desc = "Recent Files" },
            { "<leader>fc", "<cmd>Telescope git_commits<cr>",             desc = "Git Commits" },
            { "<leader>fd", "<cmd>Telescope diagnostics<cr>",             desc = "Diagnostics" },
            { "<leader>/",  "<cmd>Telescope current_buffer_fuzzy_find<cr>", desc = "Fuzzy Find Buffer" },
        },
        config = function()
            local telescope = require("telescope")
            telescope.setup({
                defaults = {
                    mappings = {
                        i = { ["<C-j>"] = "move_selection_next", ["<C-k>"] = "move_selection_previous" },
                    },
                },
            })
            telescope.load_extension("fzf")
        end,
    },

    -- ── File tree: neo-tree ───────────────────────────────────────────────
    {
        "nvim-neo-tree/neo-tree.nvim",
        branch = "v3.x",
        dependencies = {
            "nvim-lua/plenary.nvim",
            "nvim-tree/nvim-web-devicons",
            "MunifTanjim/nui.nvim",
        },
        keys = {
            { "<leader>e", "<cmd>Neotree toggle<cr>", desc = "File Explorer" },
            { "<C-n>",     "<cmd>Neotree toggle<cr>", desc = "File Explorer" },
        },
        opts = {
            window = { width = 35 },
            filesystem = {
                filtered_items = {
                    visible         = true,
                    hide_dotfiles   = false,
                    hide_gitignored = true,
                },
                follow_current_file = { enabled = true },
            },
        },
    },

    -- ── Which-key ─────────────────────────────────────────────────────────
    {
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts = {
            plugins = { spelling = true },
        },
    },

    -- ── Git signs ─────────────────────────────────────────────────────────
    {
        "lewis6991/gitsigns.nvim",
        event = { "BufReadPre", "BufNewFile" },
        opts = {
            signs = {
                add          = { text = "▎" },
                change       = { text = "▎" },
                delete       = { text = "▎" },
                topdelete    = { text = "▎" },
                changedelete = { text = "▎" },
            },
            on_attach = function(buffer)
                local gs  = package.loaded.gitsigns
                local map = function(mode, l, r, desc)
                    vim.keymap.set(mode, l, r, { buffer = buffer, desc = desc })
                end
                map("n", "]h", gs.next_hunk,                     "Next Hunk")
                map("n", "[h", gs.prev_hunk,                     "Prev Hunk")
                map("n", "<leader>hs", gs.stage_hunk,            "Stage Hunk")
                map("n", "<leader>hr", gs.reset_hunk,            "Reset Hunk")
                map("n", "<leader>hS", gs.stage_buffer,          "Stage Buffer")
                map("n", "<leader>hu", gs.undo_stage_hunk,       "Undo Stage Hunk")
                map("n", "<leader>hp", gs.preview_hunk,          "Preview Hunk")
                map("n", "<leader>hb", function() gs.blame_line({ full = true }) end, "Blame Line")
                map("n", "<leader>hd", gs.diffthis,              "Diff This")
            end,
        },
    },

    -- ── Autopairs ─────────────────────────────────────────────────────────
    {
        "windwp/nvim-autopairs",
        event = "InsertEnter",
        opts = { check_ts = true },
    },

    -- ── Comments ──────────────────────────────────────────────────────────
    {
        "numToStr/Comment.nvim",
        event = { "BufReadPre", "BufNewFile" },
        opts = {},
    },

    -- ── Indent guides ─────────────────────────────────────────────────────
    {
        "lukas-reineke/indent-blankline.nvim",
        event = { "BufReadPost", "BufNewFile" },
        main = "ibl",
        opts = {},
    },

    -- ── Todo comments ─────────────────────────────────────────────────────
    {
        "folke/todo-comments.nvim",
        dependencies = { "nvim-lua/plenary.nvim" },
        event = { "BufReadPost", "BufNewFile" },
        opts = {},
    },

    -- ── Noice (UI overhaul: cmdline, messages) ───────────────────────────
    {
        "folke/noice.nvim",
        event = "VeryLazy",
        dependencies = { "MunifTanjim/nui.nvim", "rcarriga/nvim-notify" },
        opts = {
            lsp = {
                override = {
                    ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
                    ["vim.lsp.util.stylize_markdown"]                = true,
                    ["cmp.entry.get_documentation"]                  = true,
                },
            },
        },
    },

}, {
    -- lazy.nvim options
    install = { colorscheme = { "tokyonight", "habamax" } },
    checker = { enabled = true, notify = false },
    change_detection = { notify = false },
    performance = {
        rtp = {
            disabled_plugins = {
                "gzip", "matchit", "matchparen", "netrwPlugin",
                "tarPlugin", "tohtml", "tutor", "zipPlugin",
            },
        },
    },
})

-- ---------------------------------------------------------------------------
-- Additional key mappings
-- ---------------------------------------------------------------------------
local map = vim.keymap.set

-- Better window navigation
map("n", "<C-h>", "<C-w>h",  { desc = "Window Left" })
map("n", "<C-j>", "<C-w>j",  { desc = "Window Down" })
map("n", "<C-k>", "<C-w>k",  { desc = "Window Up" })
map("n", "<C-l>", "<C-w>l",  { desc = "Window Right" })

-- Resize windows
map("n", "<C-Up>",    ":resize -2<CR>",          { silent = true })
map("n", "<C-Down>",  ":resize +2<CR>",           { silent = true })
map("n", "<C-Left>",  ":vertical resize -2<CR>",  { silent = true })
map("n", "<C-Right>", ":vertical resize +2<CR>",  { silent = true })

-- Buffer navigation
map("n", "<S-h>", ":bprevious<CR>", { silent = true, desc = "Prev Buffer" })
map("n", "<S-l>", ":bnext<CR>",     { silent = true, desc = "Next Buffer" })
map("n", "<leader>bd", ":bdelete<CR>", { desc = "Delete Buffer" })

-- Stay in visual mode on indent
map("v", "<", "<gv")
map("v", ">", ">gv")

-- Move lines in visual mode
map("v", "J", ":m '>+1<CR>gv=gv")
map("v", "K", ":m '<-2<CR>gv=gv")

-- Clear search highlight
map("n", "<Esc>", "<cmd>nohlsearch<CR>")

-- Save
map("n", "<leader>w", "<cmd>w<CR>", { desc = "Save" })
map("n", "<leader>q", "<cmd>q<CR>", { desc = "Quit" })

-- Terminal
map("n", "<leader>t", ":split | terminal<CR>", { desc = "Open Terminal" })
map("t", "<Esc>",     "<C-\\><C-n>",           { desc = "Exit Terminal Mode" })

-- Quickfix
map("n", "<leader>co", "<cmd>copen<CR>",  { desc = "Quickfix Open" })
map("n", "<leader>cc", "<cmd>cclose<CR>", { desc = "Quickfix Close" })
map("n", "]q",          "<cmd>cnext<CR>",  { desc = "Quickfix Next" })
map("n", "[q",          "<cmd>cprev<CR>",  { desc = "Quickfix Prev" })
NVIM_EOF

chown -R "$TARGET_USER:$TARGET_USER" "$NVIM_CONFIG_DIR"
log_ok "Neovim init.lua written to ${NVIM_CONFIG_DIR}/init.lua"
mark_installed "neovim-config"

# ---------------------------------------------------------------------------
# 3. VS Code Extensions
# ---------------------------------------------------------------------------
log_section "3 · VS Code CLI Extensions"

VSCODE_EXTENSIONS=(
    ms-python.python
    ms-python.vscode-pylance
    ms-python.debugpy
    ms-vscode.cpptools
    rust-lang.rust-analyzer
    golang.go
    esbenp.prettier-vscode
    dbaeumer.vscode-eslint
    eamodio.gitlens
    ms-azuretools.vscode-docker
    blackboxapp.blackbox
    GitHub.copilot
    Continue.continue
    ms-vscode-remote.remote-wsl
    ms-vscode-remote.remote-containers
    usernamehw.errorlens
    streetsidesoftware.code-spell-checker
    PKief.material-icon-theme
    zhuangtongfa.material-theme
    formulahendry.auto-rename-tag
    bradlc.vscode-tailwindcss
)

if command -v code &>/dev/null; then
    log_info "Installing VS Code extensions …"
    for ext in "${VSCODE_EXTENSIONS[@]}"; do
        if run_as_user code --list-extensions 2>/dev/null | grep -qi "^${ext}$"; then
            log_ok "  Already installed: $ext"
        else
            run_as_user code --install-extension "$ext" --force 2>/dev/null \
                && log_ok "  Installed: $ext" \
                || log_warn "  Could not install: $ext"
        fi
    done
    mark_installed "vscode-extensions"
else
    log_warn "VS Code CLI (code) not found — skipping extension installation."
    log_info "Install VS Code on Windows and ensure 'code' is in PATH (WSL integration)."
    mark_skipped "vscode-extensions"
fi

# ---------------------------------------------------------------------------
# 4. cht.sh cheatsheet tool
# ---------------------------------------------------------------------------
log_section "4 · cht.sh Cheatsheet"

CHT_BIN="$TARGET_HOME/bin/cheat"

run_as_user mkdir -p "$TARGET_HOME/bin"

if [[ -f "$CHT_BIN" ]]; then
    log_ok "cht.sh already installed at ${CHT_BIN}."
    mark_skipped "cht.sh"
else
    log_info "Installing cht.sh …"
    if curl -fsSL https://cht.sh/:cht.sh -o "$CHT_BIN" 2>/dev/null; then
        chmod +x "$CHT_BIN"
        chown "$TARGET_USER:$TARGET_USER" "$CHT_BIN"
        log_ok "cht.sh installed at ${CHT_BIN}."
        mark_installed "cht.sh"
    else
        # Fallback: create a wrapper script
        cat > "$CHT_BIN" << 'CHTSH_EOF'
#!/usr/bin/env bash
# cht.sh wrapper
query="${*// /+}"
curl -s "https://cht.sh/${query}"
CHTSH_EOF
        chmod +x "$CHT_BIN"
        chown "$TARGET_USER:$TARGET_USER" "$CHT_BIN"
        log_ok "cht.sh wrapper installed."
        mark_installed "cht.sh-wrapper"
    fi
fi

# ---------------------------------------------------------------------------
# 5. tldr (tealdeer)
# ---------------------------------------------------------------------------
log_section "5 · tldr (tealdeer)"

if command -v tldr &>/dev/null || command -v tealdeer &>/dev/null; then
    log_ok "tldr already installed."
    mark_skipped "tldr"
else
    log_info "Installing tealdeer (tldr) …"
    # Try cargo first
    if command -v cargo &>/dev/null || [[ -f "$TARGET_HOME/.cargo/bin/cargo" ]]; then
        run_as_user bash -c "source '$TARGET_HOME/.cargo/env' 2>/dev/null; cargo install tealdeer 2>/dev/null" \
            && log_ok "tealdeer installed via cargo." && mark_installed "tldr" \
            || log_warn "cargo install tealdeer failed."
    fi

    # Fallback: pre-built binary
    if ! command -v tldr &>/dev/null; then
        TLDR_URL="https://github.com/dbrgn/tealdeer/releases/latest/download/tealdeer-linux-x86_64-musl"
        if curl -fsSL "$TLDR_URL" -o "$TARGET_HOME/bin/tldr" 2>/dev/null; then
            chmod +x "$TARGET_HOME/bin/tldr"
            chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/bin/tldr"
            log_ok "tealdeer installed via binary."
            mark_installed "tldr"
        else
            log_warn "tealdeer install failed."
            mark_failed "tldr"
        fi
    fi
fi

# Update tldr cache
run_as_user bash -c 'command -v tldr &>/dev/null && tldr --update 2>/dev/null' || true

# ---------------------------------------------------------------------------
# 6. HTTPie and curlie
# ---------------------------------------------------------------------------
log_section "6 · HTTPie & curlie"

# HTTPie
if command -v http &>/dev/null || command -v httpie &>/dev/null; then
    log_ok "HTTPie already installed."
    mark_skipped "httpie"
else
    log_info "Installing HTTPie …"
    # Try pip3 first
    if command -v pip3 &>/dev/null; then
        run_as_user pip3 install --quiet httpie 2>/dev/null \
            && log_ok "HTTPie installed via pip." && mark_installed "httpie" \
            || true
    fi
    if ! command -v http &>/dev/null; then
        if [[ $EUID -eq 0 ]]; then
            apt-get install -y -qq httpie 2>/dev/null \
                && log_ok "HTTPie installed via apt." && mark_installed "httpie" \
                || mark_failed "httpie"
        else
            sudo apt-get install -y -qq httpie 2>/dev/null \
                && log_ok "HTTPie installed via apt." && mark_installed "httpie" \
                || mark_failed "httpie"
        fi
    fi
fi

# curlie (friendly curl frontend)
if command -v curlie &>/dev/null; then
    log_ok "curlie already installed."
    mark_skipped "curlie"
else
    log_info "Installing curlie …"
    CURLIE_VER=$(curl -fsSL https://api.github.com/repos/rs/curlie/releases/latest \
        | jq -r '.tag_name' 2>/dev/null || echo "v1.7.2")
    CURLIE_URL="https://github.com/rs/curlie/releases/download/${CURLIE_VER}/curlie_${CURLIE_VER#v}_linux_amd64.tar.gz"
    if curl -fsSL "$CURLIE_URL" -o /tmp/curlie.tar.gz 2>/dev/null; then
        tar -xzf /tmp/curlie.tar.gz -C /tmp curlie 2>/dev/null || \
            tar -xzf /tmp/curlie.tar.gz -C /tmp 2>/dev/null
        if [[ -f /tmp/curlie ]]; then
            sudo_if_needed install /tmp/curlie /usr/local/bin/curlie
            rm -f /tmp/curlie /tmp/curlie.tar.gz
            log_ok "curlie installed."
            mark_installed "curlie"
        else
            log_warn "curlie binary not found in archive."
            mark_failed "curlie"
        fi
    else
        log_warn "curlie download failed."
        mark_failed "curlie"
    fi
fi

# ---------------------------------------------------------------------------
# 7. jq, yq (already in 01 but ensure here too)
# ---------------------------------------------------------------------------
log_section "7 · jq / yq"

if command -v jq &>/dev/null; then
    log_ok "jq already installed: $(jq --version)"
else
    if [[ $EUID -eq 0 ]]; then
        apt-get install -y -qq jq && log_ok "jq installed." && mark_installed "jq" || mark_failed "jq"
    else
        sudo apt-get install -y -qq jq && log_ok "jq installed." && mark_installed "jq" || mark_failed "jq"
    fi
fi

if command -v yq &>/dev/null; then
    log_ok "yq already installed: $(yq --version 2>/dev/null | head -1)"
else
    log_info "Installing yq …"
    YQ_VER=$(curl -fsSL https://api.github.com/repos/mikefarah/yq/releases/latest \
        | jq -r '.tag_name' 2>/dev/null || echo "v4.40.5")
    YQ_URL="https://github.com/mikefarah/yq/releases/download/${YQ_VER}/yq_linux_amd64"
    if curl -fsSL "$YQ_URL" -o /tmp/yq 2>/dev/null; then
        sudo_if_needed install /tmp/yq /usr/local/bin/yq
        rm -f /tmp/yq
        log_ok "yq installed: $(yq --version 2>/dev/null | head -1)"
        mark_installed "yq"
    else
        log_warn "yq download failed."
        mark_failed "yq"
    fi
fi

# ---------------------------------------------------------------------------
# 8. mkcert (local HTTPS certificates)
# ---------------------------------------------------------------------------
log_section "8 · mkcert"

if command -v mkcert &>/dev/null; then
    log_ok "mkcert already installed."
    mark_skipped "mkcert"
else
    log_info "Installing mkcert …"
    MKCERT_VER=$(curl -fsSL https://api.github.com/repos/FiloSottile/mkcert/releases/latest \
        | jq -r '.tag_name' 2>/dev/null || echo "v1.4.4")
    MKCERT_URL="https://github.com/FiloSottile/mkcert/releases/download/${MKCERT_VER}/mkcert-${MKCERT_VER}-linux-amd64"
    if curl -fsSL "$MKCERT_URL" -o /tmp/mkcert 2>/dev/null; then
        sudo_if_needed install /tmp/mkcert /usr/local/bin/mkcert
        rm -f /tmp/mkcert
        # Install local CA
        run_as_user mkcert -install 2>/dev/null || true
        log_ok "mkcert installed."
        mark_installed "mkcert"
    else
        log_warn "mkcert download failed."
        mark_failed "mkcert"
    fi
fi

# ---------------------------------------------------------------------------
# 9. hey (HTTP load testing)
# ---------------------------------------------------------------------------
log_section "9 · hey (load testing)"

if command -v hey &>/dev/null; then
    log_ok "hey already installed."
    mark_skipped "hey"
else
    log_info "Installing hey …"
    HEY_URL="https://hey-release.s3.us-east-2.amazonaws.com/hey_linux_amd64"
    if curl -fsSL "$HEY_URL" -o /tmp/hey 2>/dev/null; then
        sudo_if_needed install /tmp/hey /usr/local/bin/hey
        rm -f /tmp/hey
        log_ok "hey installed."
        mark_installed "hey"
    else
        # Fallback: install via go
        if command -v go &>/dev/null; then
            run_as_user bash -c "GOPATH='$TARGET_HOME/go' /usr/local/go/bin/go install github.com/rakyll/hey@latest 2>/dev/null" \
                && log_ok "hey installed via go." && mark_installed "hey" \
                || { log_warn "hey install failed."; mark_failed "hey"; }
        else
            log_warn "hey install failed."
            mark_failed "hey"
        fi
    fi
fi

# Also ensure ab (apache bench) is available
if command -v ab &>/dev/null; then
    log_ok "ab (apache bench) already installed."
else
    if [[ $EUID -eq 0 ]]; then
        apt-get install -y -qq apache2-utils 2>/dev/null \
            && log_ok "apache2-utils (ab) installed." && mark_installed "ab" \
            || log_warn "apache2-utils install failed."
    else
        sudo apt-get install -y -qq apache2-utils 2>/dev/null \
            && log_ok "apache2-utils (ab) installed." && mark_installed "ab" \
            || log_warn "apache2-utils install failed."
    fi
fi

# ---------------------------------------------------------------------------
# 10. pre-commit framework
# ---------------------------------------------------------------------------
log_section "10 · pre-commit"

if command -v pre-commit &>/dev/null; then
    log_ok "pre-commit already installed: $(pre-commit --version)"
    mark_skipped "pre-commit"
else
    log_info "Installing pre-commit …"
    if command -v pip3 &>/dev/null; then
        run_as_user pip3 install --quiet --user pre-commit 2>/dev/null \
            && log_ok "pre-commit installed via pip." && mark_installed "pre-commit" \
            || mark_failed "pre-commit"
    elif command -v pipx &>/dev/null; then
        run_as_user pipx install pre-commit 2>/dev/null \
            && log_ok "pre-commit installed via pipx." && mark_installed "pre-commit" \
            || mark_failed "pre-commit"
    else
        log_warn "pip3/pipx not found — cannot install pre-commit."
        mark_failed "pre-commit"
    fi
fi

# ---------------------------------------------------------------------------
# Completion Summary
# ---------------------------------------------------------------------------
log_section "04-dev-tools.sh — Complete"

echo -e "  ${GREEN}Installed / Configured:${RESET}"
for item in "${INSTALLED[@]}"; do
    echo -e "    ${GREEN}✔${RESET}  $item"
done

if [[ ${#SKIPPED[@]} -gt 0 ]]; then
    echo -e ""
    echo -e "  ${BLUE}Already present (skipped):${RESET}"
    for item in "${SKIPPED[@]}"; do
        echo -e "    ${BLUE}→${RESET}  $item"
    done
fi

if [[ ${#FAILED[@]} -gt 0 ]]; then
    echo -e ""
    echo -e "  ${YELLOW}Partial / Failed:${RESET}"
    for item in "${FAILED[@]}"; do
        echo -e "    ${YELLOW}⚠${RESET}  $item"
    done
fi

echo ""
echo -e "${BOLD}${GREEN}══════════════════════════════════════════════════${RESET}"
echo -e "${BOLD}${GREEN}  WSL2 Developer Environment Setup Complete!${RESET}"
echo -e "${BOLD}${GREEN}══════════════════════════════════════════════════${RESET}"
echo ""
echo -e "  ${CYAN}Next steps:${RESET}"
echo -e "    1. Reload shell:       exec zsh"
echo -e "    2. Open Neovim:        nvim  (lazy.nvim will auto-install plugins)"
echo -e "    3. Git identity:       git config --global user.name 'Your Name'"
echo -e "                           git config --global user.email 'you@example.com'"
echo -e "    4. Docker group:       newgrp docker  (or re-login)"
echo -e "    5. Authenticate gh:    gh auth login"
echo -e "    6. tldr cache:         tldr --update"
echo -e "    7. mkcert root CA:     mkcert -install"
echo -e "    8. Update all tools:   ~/scripts/update-all.sh"
echo ""
