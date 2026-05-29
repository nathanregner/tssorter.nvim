local query_module = require('tssorter.query')

describe('query module', function()
  describe('get_query', function()
    it('returns nil when no sorts.scm exists for language', function()
      local result = query_module.get_query('nonexistent_language_xyz')
      assert.is_nil(result)
    end)

    it('loads and parses valid sorts.scm file', function()
      local result = query_module.get_query('json')
      assert.is_not_nil(result)
    end)

    it('caches parsed queries per language', function()
      local result1 = query_module.get_query('json')
      local result2 = query_module.get_query('json')
      assert.are.equal(result1, result2)
    end)
  end)

  describe('find_matches_at_pos', function()
    local bufnr

    before_each(function()
      vim.cmd('new')
      bufnr = vim.api.nvim_get_current_buf()
      vim.bo[bufnr].filetype = 'json'
    end)

    after_each(function()
      vim.cmd('bdelete!')
    end)

    it('finds @sort.inner and @sort.outer at cursor position', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { '["zebra", "apple"]' })
      -- Position cursor on "zebra"
      vim.api.nvim_win_set_cursor(0, { 1, 2 })

      local matches = query_module.find_matches_at_pos(bufnr, 0, 2)

      assert.is_not_nil(matches)
      assert.is_true(#matches > 0)
      assert.is_not_nil(matches[1].inner)
      assert.is_not_nil(matches[1].outer)
    end)

    it('returns all matches that contain cursor position', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
        '{',
        '  "items": ["a", "b"]',
        '}',
      })
      -- Position cursor on "a" (inside nested array inside object)
      vim.api.nvim_win_set_cursor(0, { 2, 13 })

      local matches = query_module.find_matches_at_pos(bufnr, 1, 13)

      -- Should have matches for both the array element and the object pair
      assert.is_true(#matches >= 1)
    end)

    it('returns empty table when cursor not in any sortable', function()
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { '{}' })
      vim.api.nvim_win_set_cursor(0, { 1, 1 })

      local matches = query_module.find_matches_at_pos(bufnr, 0, 1)

      assert.are.same({}, matches)
    end)
  end)
end)
