local sorter = require('tssorter')

describe('sorter with queries', function()
  local bufnr

  before_each(function()
    vim.cmd('new')
    bufnr = vim.api.nvim_get_current_buf()
  end)

  after_each(function()
    vim.cmd('bdelete!')
  end)

  describe('json array sorting', function()
    before_each(function()
      vim.bo[bufnr].filetype = 'json'
    end)

    it('sorts array elements alphabetically', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { '["zebra", "apple", "mango"]' })
      vim.api.nvim_win_set_cursor(0, { 1, 2 })

      sorter.sort()

      local result = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      assert.are.same({ '["apple", "mango", "zebra"]' }, result)
    end)

    it('sorts array elements in reverse order', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { '["apple", "mango", "zebra"]' })
      vim.api.nvim_win_set_cursor(0, { 1, 2 })

      sorter.sort({ reverse = true })

      local result = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      assert.are.same({ '["zebra", "mango", "apple"]' }, result)
    end)
  end)

  describe('json object sorting', function()
    before_each(function()
      vim.bo[bufnr].filetype = 'json'
    end)

    it('sorts object keys alphabetically', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
        '{',
        '  "zebra": 1,',
        '  "apple": 2,',
        '  "mango": 3',
        '}',
      })
      vim.api.nvim_win_set_cursor(0, { 2, 3 })

      sorter.sort()

      local result = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      assert.are.same({
        '{',
        '  "apple": 2,',
        '  "mango": 3,',
        '  "zebra": 1',
        '}',
      }, result)
    end)
  end)

  describe('smallest match selection', function()
    before_each(function()
      vim.bo[bufnr].filetype = 'json'
    end)

    it('sorts innermost array when cursor is in nested structure', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
        '{',
        '  "items": ["zebra", "apple"]',
        '}',
      })
      -- Position cursor inside "zebra" in the nested array
      vim.api.nvim_win_set_cursor(0, { 2, 14 })

      sorter.sort()

      local result = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      -- The inner array should be sorted, not the outer object
      assert.are.same({
        '{',
        '  "items": ["apple", "zebra"]',
        '}',
      }, result)
    end)
  end)
end)
