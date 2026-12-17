-- Copyright (c) 2020-2021 shadmansaleh
-- MIT license, see LICENSE for more details.
-- Regression for https://github.com/nvim-lualine/lualine.nvim/issues/1226
-- buffers/tabs use custom mouse handlers and previously ignored options.on_click.

local eq = assert.are.same
local helpers = require('tests.helpers')
local build_component_opts = helpers.build_component_opts

describe('buffers/tabs on_click (#1226):', function()
  local saved_buf

  before_each(function()
    saved_buf = vim.api.nvim_get_current_buf()
  end)

  after_each(function()
    package.loaded['lualine.components.buffers'] = nil
    package.loaded['lualine.components.tabs'] = nil
    if vim.api.nvim_buf_is_valid(saved_buf) then
      vim.api.nvim_set_current_buf(saved_buf)
    end
  end)

  it('buffers handle_click invokes user on_click then switches buffer', function()
    local called = {}
    local target = vim.api.nvim_create_buf(true, false)
    local opts = build_component_opts {
      component_name = 'buffers',
      on_click = function(clicks, button, modifiers)
        called = { clicks, button, modifiers }
      end,
    }
    require('lualine.components.buffers')(opts)
    local buffers = require('lualine.components.buffers')
    buffers.handle_click(target, 2, 'l', 's')
    eq({ 2, 'l', 's' }, called)
    eq(target, vim.api.nvim_get_current_buf())
  end)

  it('buffers handle_click still switches when on_click is unset', function()
    local target = vim.api.nvim_create_buf(true, false)
    local opts = build_component_opts { component_name = 'buffers' }
    require('lualine.components.buffers')(opts)
    local buffers = require('lualine.components.buffers')
    buffers.user_on_click = nil
    buffers.handle_click(target, 1, 'l', '')
    eq(target, vim.api.nvim_get_current_buf())
  end)

  it('tabs handle_click invokes user on_click then switches tab', function()
    local called = {}
    vim.cmd('tabnew')
    local tab2 = vim.fn.tabpagenr()
    vim.cmd('tabprevious')
    local opts = build_component_opts {
      component_name = 'tabs',
      on_click = function(clicks, button, modifiers)
        called = { clicks, button, modifiers }
      end,
    }
    require('lualine.components.tabs')(opts)
    local tabs = require('lualine.components.tabs')
    tabs.handle_click(tab2, 1, 'r', 'c')
    eq({ 1, 'r', 'c' }, called)
    eq(tab2, vim.fn.tabpagenr())
    vim.cmd('tabclose')
  end)
end)
