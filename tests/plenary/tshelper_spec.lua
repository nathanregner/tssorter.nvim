local tshelper = require('tssorter.tshelper')

describe('tshelper', function()
  describe('range_size', function()
    it('calculates range size in bytes', function()
      -- Range6: {start_row, start_col, start_byte, end_row, end_col, end_byte}
      local range = { 0, 0, 5, 0, 5, 10 } -- 10 - 5 = 5 bytes
      assert.are.equal(5, tshelper.range_size(range))
    end)

    it('handles multi-line ranges', function()
      local range = { 0, 0, 0, 2, 5, 100 } -- 100 - 0 = 100 bytes
      assert.are.equal(100, tshelper.range_size(range))
    end)
  end)

  describe('pos_in_range', function()
    it('returns true when position is inside range', function()
      local range = { 0, 0, 0, 0, 10, 20 }
      assert.is_true(tshelper.pos_in_range(0, 5, range))
    end)

    it('returns false when position is outside range', function()
      local range = { 1, 0, 0, 1, 10, 20 }
      assert.is_false(tshelper.pos_in_range(0, 5, range))
    end)

    it('returns true for position at range start', function()
      local range = { 0, 0, 0, 0, 10, 20 }
      assert.is_true(tshelper.pos_in_range(0, 0, range))
    end)

    it('returns false for position at range end (exclusive)', function()
      local range = { 0, 0, 0, 0, 10, 20 }
      assert.is_false(tshelper.pos_in_range(0, 10, range))
    end)
  end)

  describe('find_smallest_match', function()
    it('returns smallest match containing cursor', function()
      local matches = {
        { range = { 0, 0, 0, 0, 20, 100 }, name = 'large' },
        { range = { 0, 5, 10, 0, 10, 20 }, name = 'small' },
      }

      local result = tshelper.find_smallest_match(matches, 0, 7)

      assert.are.equal('small', result.name)
    end)

    it('returns nil when no match contains cursor', function()
      local matches = {
        { range = { 1, 0, 0, 1, 10, 20 }, name = 'not_containing' },
      }

      local result = tshelper.find_smallest_match(matches, 0, 5)

      assert.is_nil(result)
    end)

    it('handles empty matches list', function()
      local result = tshelper.find_smallest_match({}, 0, 5)
      assert.is_nil(result)
    end)
  end)
end)
