local M = {}

local query_cache = {}

---@param lang string
---@return vim.treesitter.Query?
M.get_query = function(lang)
  if query_cache[lang] ~= nil then
    return query_cache[lang] ~= false and query_cache[lang] or nil
  end

  local ok, result = pcall(vim.treesitter.query.get, lang, 'sorts')
  if ok and result then
    query_cache[lang] = result
    return result
  end

  query_cache[lang] = false
  return nil
end

---@class QueryMatch
---@field inner TSNode
---@field outer TSNode
---@field range integer[] Range6: {start_row, start_col, start_byte, end_row, end_col, end_byte}
---@field ordinal? TSNode

---@param bufnr integer
---@param row integer 0-indexed
---@param col integer 0-indexed
---@return QueryMatch[]
M.find_matches_at_pos = function(bufnr, row, col)
  local filetype = vim.bo[bufnr].filetype
  local query = M.get_query(filetype)
  if not query then
    return {}
  end

  local parser = vim.treesitter.get_parser(bufnr, filetype)
  if not parser then
    return {}
  end

  parser:parse(true)

  local matches = {}

  parser:for_each_tree(function(tree, ltree)
    local root = tree:root()
    local lang = ltree:lang()

    local lang_query = M.get_query(lang)
    if not lang_query then
      return
    end

    for _, match, _ in lang_query:iter_matches(root, bufnr, 0, -1, { all = true }) do
      local inner_nodes = {}
      local outer_node = nil
      local ordinal_node = nil

      for id, nodes in pairs(match) do
        local name = lang_query.captures[id]
        if name == 'sort.inner' then
          for _, node in ipairs(nodes) do
            table.insert(inner_nodes, node)
          end
        elseif name == 'sort.outer' then
          outer_node = nodes[1]
        elseif name == 'sort.ordinal' then
          ordinal_node = nodes[1]
        end
      end

      if outer_node then
        local sr, sc, sb, er, ec, eb = outer_node:range(true)
        local range = { sr, sc, sb, er, ec, eb }

        local pos_in_outer = (row > sr or (row == sr and col >= sc))
          and (row < er or (row == er and col < ec))

        if pos_in_outer and #inner_nodes > 0 then
          table.insert(matches, {
            inner = inner_nodes[1],
            outer = outer_node,
            range = range,
            ordinal = ordinal_node,
          })
        end
      end
    end
  end)

  return matches
end

M.clear_cache = function()
  query_cache = {}
end

return M
