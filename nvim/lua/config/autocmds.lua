-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Play Zelda SFX + send transient "<filename> saved" notification on file save
vim.api.nvim_create_autocmd("BufWritePost", {
  group = vim.api.nvim_create_augroup("zelda_save_sfx_notify", { clear = true }),
  callback = function(ev)
    if vim.bo[ev.buf].buftype ~= "" then
      return
    end
    local path = vim.api.nvim_buf_get_name(ev.buf)
    if path == "" then
      return
    end
    local filename = vim.fn.fnamemodify(path, ":t")
    vim.system({ "notify-send", "-a", "Neovim", "-t", "2200", "--hint=int:transient:1", filename .. " saved" }, { detach = true })
    vim.system({ vim.fn.expand("~/.config/quickshell/end4-pC/scripts/zelda-sfx.sh"), "file-saved", "0.65" }, { detach = true })
  end,
})
