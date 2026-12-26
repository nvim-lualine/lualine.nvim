local git_branch = require('lualine.components.branch.git_branch')

describe('Git branch component', function()
  local explorer = 'mini.files'
  local saved_module
  local previous_buffer
  local explorer_buffer
  local repo
  local nested

  local function create_repo(path, branch)
    vim.fn.mkdir(path .. '/.git', 'p')
    vim.fn.writefile({ 'ref: refs/heads/' .. branch }, path .. '/.git/HEAD')
  end

  before_each(function()
    saved_module = package.loaded[explorer]
    previous_buffer = vim.api.nvim_get_current_buf()
    explorer_buffer = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_name(explorer_buffer, 'minifiles://1/scratch')
    vim.bo[explorer_buffer].filetype = 'minifiles'
    vim.api.nvim_set_current_buf(explorer_buffer)

    repo = vim.fn.tempname()
    nested = repo .. '/nested/deep'
    create_repo(repo, 'explorer-test')
    vim.fn.mkdir(nested, 'p')
  end)

  after_each(function()
    package.loaded[explorer] = saved_module
    vim.api.nvim_set_current_buf(previous_buffer)
    git_branch.find_git_dir()
    vim.api.nvim_buf_delete(explorer_buffer, { force = true })
    vim.fn.delete(repo, 'rf')
  end)

  it('finds the branch from the directory of the focused mini.files window', function()
    package.loaded[explorer] = {
      get_explorer_state = function()
        return {
          windows = {
            { win_id = 0, path = repo .. '/unfocused' },
            { win_id = vim.api.nvim_get_current_win(), path = nested },
          },
        }
      end,
    }

    git_branch.find_git_dir()
    assert.are.same('explorer-test', git_branch.get_branch())
  end)

  it('uses an explicit directory while the explorer is open', function()
    local other_repo = repo .. '/other'
    create_repo(other_repo, 'explicit-test')
    package.loaded[explorer] = {
      get_explorer_state = function()
        return { windows = { { win_id = vim.api.nvim_get_current_win(), path = nested } } }
      end,
    }

    local git_dir = git_branch.find_git_dir(other_repo)
    assert.are.same(vim.fn.resolve(other_repo .. '/.git'), vim.fn.resolve(git_dir))
  end)

  it('updates the branch when mini.files registers its windows after BufEnter', function()
    local state
    package.loaded[explorer] = {
      get_explorer_state = function()
        return state
      end,
    }
    vim.api.nvim_create_augroup('lualine', { clear = true })
    git_branch.init()

    state = { windows = { { win_id = vim.api.nvim_get_current_win(), path = nested } } }
    vim.api.nvim_exec_autocmds('User', { pattern = 'MiniFilesExplorerOpen' })

    assert.are.same('explorer-test', git_branch.get_branch())
  end)
end)
