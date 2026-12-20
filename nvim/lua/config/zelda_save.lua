-- Play Zelda file-saved SFX ONLY when saving and exiting Neovim (:wq / :x / ZZ), never on plain :w
local function now_ms()
  local sec, usec = vim.uv.gettimeofday()
  return sec * 1000 + math.floor(usec / 1000)
end

local grp = vim.api.nvim_create_augroup("zelda_save_sfx", { clear = true })

vim.api.nvim_create_autocmd("BufWritePost", {
  group = grp,
  callback = function(ev)
    if vim.bo[ev.buf].buftype ~= "" then
      return
    end
    if vim.api.nvim_buf_get_name(ev.buf) == "" then
      return
    end
    vim.g._zelda_last_saved_ms = now_ms()
  end,
})

vim.api.nvim_create_autocmd("VimLeave", {
  group = grp,
  callback = function()
    local saved_ms = vim.g._zelda_last_saved_ms
    if not saved_ms then
      return
    end
    local ms = now_ms()
    if (ms - saved_ms) >= 800 then
      return
    end

    local runtime_dir = vim.env.XDG_RUNTIME_DIR or "/tmp"
    local f = io.open(runtime_dir .. "/zelda-last-save-ms", "w")
    if f then
      f:write(tostring(ms))
      f:close()
    end

    vim.system(
      { "setsid", "-f", vim.fn.expand("~/.config/quickshell/end4-pC/scripts/zelda-sfx.sh"), "cmd-success", "0.65" },
      { detach = true, stdin = false, stdout = false, stderr = false }
    )
  end,
})

-- Make ZZ save-and-exit consistently on normal writable files (even if unmodified)
vim.keymap.set("n", "ZZ", function()
  if vim.bo.buftype == "" and vim.bo.modifiable and not vim.bo.readonly and vim.api.nvim_buf_get_name(0) ~= "" then
    vim.cmd("wq")
  else
    vim.cmd("silent! xit")
  end
end, { silent = true, desc = "Save and exit" })
