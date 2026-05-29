local tshelper = require('tssorter.tshelper')
local logger = require('tssorter.logger')
local config = require('tssorter.config')
local query_module = require('tssorter.query')

local M = {}

---@class SorterOpts
---@field sortable? string
---@field reverse? boolean
---@field range? 'paragraph' | Range

--- Return a list of lines from the given nodes
---@param nodes TSNode[]
---@return string[]
local function get_node_lines(nodes)
  return vim
    .iter(nodes)
    :map(function(node)
      return tshelper.get_text(node)
    end)
    :totable()
end

--- Return a list of ordinal text for this node
---@param node TSNode
---@param ordinal string|string[]
---@return string
local function get_ordinal_text(node, ordinal)
  local child_node = tshelper.get_nested_child(node, ordinal)

  if not child_node then
    logger.warn(
      'Ordinal node was not found in given node defaulting to empty string',
      { node_type = node:type(), ordinal = ordinal }
    )
    return '' -- FIX: is this the best way to handle when the nested ordinal is not found? Consider adding option for default value
  end

  return tshelper.get_text(child_node)
end

--- Default sort function simply sorts the text alphabetically with optinal ordinal nodes
---@param node1 TSNode
---@param node2 TSNode
---@param ordinal1 string If a nested ordinal node was specified this is for node1
---@param ordinal2 string If a nested ordinal node was specified this is for node1
---@return boolean # Return true if the node1 comes before node2
local function default_sort(node1, node2, ordinal1, ordinal2)
  if ordinal1 and ordinal2 then
    return ordinal1 < ordinal2
  end

  local line1 = tshelper.get_text(node1)
  local line2 = tshelper.get_text(node2)

  return line1 < line2
end

--- Returns the retrieved lines in a sorted order
---@param nodes TSNode[]
---@param opts SorterOpts | SortableOpts
---@return string[]
local function get_sorted_lines(nodes, opts)
  local order_by = opts.order_by or default_sort

  table.sort(nodes, function(node1, node2)
    local ordinal1, ordinal2
    if opts.ordinal then
      ordinal1 = get_ordinal_text(node1, opts.ordinal)
      ordinal2 = get_ordinal_text(node2, opts.ordinal)
    end

    return order_by(node1, node2, ordinal1, ordinal2)
  end)

  local lines = get_node_lines(nodes)

  if opts.reverse then
    lines = vim.iter(lines):rev():totable()
  end

  return lines
end

local function get_position_marks(positions)
  local ns_id = vim.api.nvim_create_namespace('tssorter') -- TODO: make this global to the package
  local bufnr = vim.api.nvim_get_current_buf()

  return vim
    .iter(positions)
    :map(function(position)
      return vim.api.nvim_buf_set_extmark(bufnr, ns_id, position[1], position[2], {
        end_row = position[3],
        end_col = position[4],
      })
    end)
    :totable()
end

local function place_sorted_lines_in_pos(sorted_lines, positions)
  local bufnr = vim.api.nvim_get_current_buf()
  local marks = get_position_marks(positions)
  local namespaces = vim.api.nvim_get_namespaces()
  local ns_id = namespaces['tssorter']

  for i, line in ipairs(sorted_lines) do
    local extmark_id = marks[i]
    local extmark = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns_id, extmark_id, { details = true })

    local lines = vim.split(line, '\n')

    logger.trace('Setting sorted line in position', {
      extmark = extmark,
      lines = lines,
    })

    vim.api.nvim_buf_set_text(bufnr, extmark[1], extmark[2], extmark[3].end_row, extmark[3].end_col, lines)

    vim.cmd([[silent! undojoin]])
  end

  -- TODO: clean up extmarks?
end

local function collect_siblings(inner_node, outer_node)
  local target_type = inner_node:type()
  local siblings = {}

  for child in outer_node:iter_children() do
    if child:type() == target_type then
      table.insert(siblings, child)
    end
  end

  return siblings
end

local function sort_from_query_match(match, opts)
  local sortable_nodes = collect_siblings(match.inner, match.outer)

  if #sortable_nodes == 0 then
    logger.warn('No sortable nodes found in query match')
    return
  end

  local sort_opts = vim.tbl_extend('keep', opts, {})
  if match.ordinal then
    sort_opts.ordinal = match.ordinal:type()
  end

  local original_positions = tshelper.get_positions(sortable_nodes)
  local sorted_lines = get_sorted_lines(sortable_nodes, sort_opts)
  place_sorted_lines_in_pos(sorted_lines, original_positions)
end

---@return Range
local function get_current_paragraph()
  local function not_empty(row)
    local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
    return line ~= nil and line ~= ''
  end

  local current_line = vim.api.nvim_win_get_cursor(0)[1] - 1 -- 1->0 indexed
  local start_line = current_line
  local end_line = current_line

  if not_empty(current_line) then
    while start_line > 0 and not_empty(start_line - 1) do -- don't wrap around to end, inclusive
      start_line = start_line - 1
    end
    while not_empty(end_line) do -- exclusive
      end_line = end_line + 1
    end
  end

  return { start_line, end_line }
end

--- Main function of sorter, by default sorts current line under
---@param opts SorterOpts
M.sort = function(opts)
  opts = opts or {}

  local bufnr = vim.api.nvim_get_current_buf()
  local filetype = vim.bo[bufnr].filetype
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]

  local candidates = {}

  local query_matches = query_module.find_matches_at_pos(bufnr, row, col)
  for _, match in ipairs(query_matches) do
    table.insert(candidates, {
      source = 'query',
      match = match,
      range = match.range,
    })
  end

  local sortables
  if opts.sortable then
    sortables = config.get_sortables_by_name(filetype, opts.sortable)
  else
    sortables = config.get_sortables_by_filetype(filetype)
  end

  if sortables then
    local range = opts.range
    if range == 'paragraph' then
      range = get_current_paragraph()
    end
    ---@cast range Range

    local sortable_name, sortable_nodes = tshelper.find_sortables(sortables, range)

    if sortable_name and sortable_nodes and not vim.tbl_isempty(sortable_nodes) then
      local first_node = sortable_nodes[1]
      local last_node = sortable_nodes[#sortable_nodes]
      local sr, sc, sb = first_node:range(true)
      local _, _, _, er, ec, eb = last_node:range(true)

      table.insert(candidates, {
        source = 'config',
        name = sortable_name,
        nodes = sortable_nodes,
        config = sortables[sortable_name],
        range = { sr, sc, sb, er, ec, eb },
      })
    end
  end

  if #candidates == 0 then
    logger.warn('No sortable found at cursor')
    return
  end

  local best = tshelper.find_smallest_match(candidates, row, col)

  if not best then
    logger.warn('No sortable found at cursor')
    return
  end

  logger.trace('Selected sortable', {
    source = best.source,
    range_size = tshelper.range_size(best.range),
  })

  if best.source == 'query' then
    sort_from_query_match(best.match, opts)
  else
    local sort_opts = vim.tbl_deep_extend('keep', opts, best.config)
    local original_positions = tshelper.get_positions(best.nodes)
    local sorted_lines = get_sorted_lines(best.nodes, sort_opts)
    place_sorted_lines_in_pos(sorted_lines, original_positions)
  end
end

return M
