-- Host-only: this machine is used remotely, so send yanks to the local terminal
-- with OSC 52. Inside tmux, Neovim's own tmux provider already does this.
if vim.env.TMUX then
  return
end

local osc52 = require('vim.ui.clipboard.osc52')

-- Many terminals refuse OSC 52 reads, which makes `p` hang. Paste Neovim's last
-- yank instead, and use the terminal's own paste for outside text.
local function paste()
  return { vim.fn.getreg('"', 1, true), vim.fn.getregtype('"') }
end

vim.g.clipboard = {
  name = 'OSC 52 copy',
  copy = { ['+'] = osc52.copy('+'), ['*'] = osc52.copy('*') },
  paste = { ['+'] = paste, ['*'] = paste },
}
