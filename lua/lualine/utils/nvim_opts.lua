local M = {}

-- keeps backup of options that we cahge so we can restore it.
-- format:
-- options {
--   global = <1> {
--     name = {prev, set}
--   },
--   buffer = {
--     buf1 = <1>,
--     buf2 = <1>
--   },
--   window = {
--     win1 = <1>,
--     win2 = <1>
--   }
-- }
---@class LualineNvimOptCacheOptStore
---@field prev any
---@field set any
---@alias LualineNvimOptCacheOpt table<string, LualineNvimOptCacheOptStore>
---@class LualineNvimOptCache
---@field global LualineNvimOptCacheOptStore[]
---@field buffer table<number, LualineNvimOptCacheOptStore[]>
---@field window table<number, LualineNvimOptCacheOptStore[]>
---@type LualineNvimOptCache
local options = { global = {}, buffer = {}, window = {} }

-- helper function for M.set
local function set_opt(name, val, getter_fn, setter_fn, cache_tbl)
  -- before nvim 0.7 nvim_win_get_option... didn't return default value when
  -- the option wasn't set instead threw error.
  -- So we need pcall (probably just for test)
  local ok, cur = pcall(getter_fn, name)
  if not ok then
    cur = nil
  end
  if cur == val then
    return
  end
  if cache_tbl[name] == nil then
    cache_tbl[name] = {}
  end

  if cache_tbl[name].set ~= cur then
    if type(cur) ~= 'string' or not cur:find('lualine') then
      cache_tbl[name].prev = cur
    elseif cache_tbl[name].prev == nil then
      cache_tbl[name].prev = ''
    end
  end
  cache_tbl[name].set = val
  setter_fn(name, val)

  --  Mitigation for https://github.com/nvim-lualine/lualine.nvim/issues/1323
  --  when redrawstatus is ran and winbar usues some eval syntax %{} for some
  --  odd reason nvim renders the winbar in statusline first then actual statusline
  --  replaces it. Also it doesn't happen on top window. Might be some bug in
  --  neovims rendering. Also it doesn't seem to happend with laststatus=2 or
  --  global status turned off in lualine. lualines rendering might be at fault
  --  too. but we should never be evaluating an externally set winbar so that
  --  doen't make much sense either.
  --  Tested: nvim v0.9.5
  --  TODO: Needs further investigation.
  if vim.api.nvim_get_mode().mode == 'c' then
    if name == 'statusline' or name == 'winbar' then
      vim.cmd('redrawstatus')
    end
    if name == 'tabline' then
      vim.cmd('redrawtabline')
    end
  end
end

-- set a option value
---@param name string
---@param val any
---@param opts table|nil when table can be {global=true | buffer = bufnr | window = winnr}
---                      when nil it's treated as {global = true}
function M.set(name, val, opts)
  if opts == nil or opts.global then
    set_opt(name, val, vim.api.nvim_get_option, vim.api.nvim_set_option, options.global)
  elseif opts.buffer then
    if options.buffer[opts.buffer] == nil then
      options.buffer[opts.buffer] = {}
    end
    set_opt(name, val, function(nm)
      if not vim.tbl_contains(vim.api.nvim_list_bufs(), opts.buffer) then
        return nil
      end
      return vim.api.nvim_buf_get_option(opts.buffer, nm)
    end, function(nm, vl)
      if not vim.tbl_contains(vim.api.nvim_list_bufs(), opts.buffer) then
        return nil
      end
      vim.api.nvim_buf_set_option(opts.buffer, nm, vl)
    end, options.buffer[opts.buffer])
  elseif opts.window then
    if options.window[opts.window] == nil then
      options.window[opts.window] = {}
    end
    set_opt(name, val, function(nm)
      if not vim.tbl_contains(vim.api.nvim_list_wins(), opts.window) then
        return nil
      end
      return vim.api.nvim_win_get_option(opts.window, nm)
    end, function(nm, vl)
      if not vim.tbl_contains(vim.api.nvim_list_wins(), opts.window) then
        return nil
      end
      vim.api.nvim_win_set_option(opts.window, nm, vl)
    end, options.window[opts.window])
  end
end

-- resoters old value of option name
---@param name string
---@param opts table|nil same as M.set
function M.restore(name, opts)
  if opts == nil or opts.global then
    if options.global[name] ~= nil and options.global[name].prev ~= nil then
      local restore_to = options.global[name].prev
      if type(restore_to) == 'string' and restore_to:find('lualine') then
        restore_to = ''
      end
      vim.api.nvim_set_option(name, restore_to)
    end
  elseif opts.buffer then
    if
      options.buffer[opts.buffer] ~= nil
      and options.buffer[opts.buffer][name] ~= nil
      and options.buffer[opts.buffer][name].prev ~= nil
    then
      local restore_to = options.buffer[opts.buffer][name].prev
      if type(restore_to) == 'string' and restore_to:find('lualine') then
        restore_to = ''
      end
      vim.api.nvim_buf_set_option(opts.buffer, name, restore_to)
    end
  elseif opts.window then
    if
      options.window[opts.window] ~= nil
      and options.window[opts.window][name] ~= nil
      and options.window[opts.window][name].prev ~= nil
    then
      local restore_to = options.window[opts.window][name].prev
      if type(restore_to) == 'string' and restore_to:find('lualine') then
        restore_to = ''
      end
      if vim.api.nvim_win_is_valid(opts.window) then
        vim.api.nvim_win_set_option(opts.window, name, restore_to)
      end
    elseif vim.api.nvim_win_is_valid(opts.window) then
      local ok, cur = pcall(vim.api.nvim_win_get_option, opts.window, name)
      if ok and type(cur) == 'string' and cur:find('lualine') then
        vim.api.nvim_win_set_option(opts.window, name, '')
      end
    end
  end
end

-- returns cache for the option name
---@param name string
---@param opts table|nil same as M.set
function M.get_cache(name, opts)
  if opts == nil or opts.global then
    if options.global[name] ~= nil and options.global[name].prev ~= nil then
      return options.global[name].prev
    end
  elseif opts.buffer then
    if
      options.buffer[opts.buffer] ~= nil
      and options.buffer[opts.buffer][name] ~= nil
      and options.buffer[opts.buffer][name].prev ~= nil
    then
      return options.buffer[opts.buffer][name].prev
    end
  elseif opts.window then
    if
      options.window[opts.window] ~= nil
      and options.window[opts.window][name] ~= nil
      and options.window[opts.window][name].prev ~= nil
    then
      return options.window[opts.window][name].prev
    end
  end
end

-- removes cached entries for invalid buffers and windows while preserving active option backups
function M.prune_cache()
  for buf in pairs(options.buffer) do
    if not vim.api.nvim_buf_is_valid(buf) then
      options.buffer[buf] = nil
    end
  end
  for win in pairs(options.window) do
    if not vim.api.nvim_win_is_valid(win) then
      options.window[win] = nil
    end
  end
end

-- resets cache for options
function M.reset_cache()
  options = { global = {}, buffer = {}, window = {} }
end

return M
