local M = {}

local data = nil

local function get_helpful_tags()
  -- HACK: this can help most lazy loader to load helpful.vim
  pcall(vim.fn.getcompletion, 'HelpfulVersion ', 'cmdline')
  local helpful = 'helpful.vim/data/tags'
  local tags = vim.api.nvim_get_runtime_file('data/tags', true)
  for _, tag in ipairs(tags) do
    if tag:sub(-#helpful) == helpful then return tag end
  end
end

---@param input_str string
---@param delimiter_char string
---@return string[]
local function split_vim_style(input_str, delimiter_char)
  local result = {}
  local start_idx = 1
  local end_idx = 1 ---@type integer?
  while end_idx do
    end_idx = string.find(input_str, delimiter_char, start_idx, true)

    if end_idx then
      result[#result + 1] = input_str:sub(start_idx, end_idx - 1)
      start_idx = end_idx + 1
    else
      result[#result + 1] = input_str:sub(start_idx)
      break
    end
  end
  return result
end

local function load_data()
  if data ~= nil then return end

  local tags_path = get_helpful_tags()

  if not tags_path then
    local emsg = 'Could not find data file: data/tags in runtime path.'
    vim.api.nvim_echo({ { emsg, 'Error' } }, true, {})
    return
  end

  local f, err = io.open(tags_path, 'r')
  if not f then
    local emsg = ('Could not open data file: %s. Error: %s'):format(tags_path, err)
    vim.api.nvim_echo({ { emsg, 'Error' } }, true, {})
    return
  end

  data = {}
  for line in f:lines() do
    local parts = split_vim_style(line, '\x07')
    if #parts >= 1 then
      local main_tag = parts[1]
      for i = 2, #parts do
        local flavor = parts[i]
        local name = flavor:match('^[^:]+')
        local versions_str = flavor:match(':%s*(.*)')

        local versions = { '', '' }
        if versions_str then
          local first_comma_idx = versions_str:find(',', 1, true)
          if first_comma_idx then
            versions[1] = versions_str:sub(1, first_comma_idx - 1)
            versions[2] = versions_str:sub(first_comma_idx + 1)
          else
            versions[1] = versions_str
          end
        end

        data[main_tag] = data[main_tag] or {}
        data[main_tag][name] = {
          ['+'] = versions[1],
          ['-'] = versions[2],
        }
      end
    end
  end
  f:close()
end

local function lookup_sort(a, b)
  local al = #a
  local bl = #b

  if al < bl then
    return true
  elseif al > bl then
    return false
  end

  return a < b
end

-- Returns a list of {text, highlight} hunks for a single key's version info.
local function get_version_info_hunks_for_key(key, info_table)
  local k_info = info_table[key]
  local hunks = {}

  if not k_info or (k_info['+'] == '' and k_info['-'] == '') then
    return hunks -- Return empty list to indicate nothing to display
  end

  hunks[#hunks + 1] = { ' | ' }
  hunks[#hunks + 1] = { key .. ': ' }

  local has_plus_version = k_info['+'] ~= ''
  local has_minus_version = k_info['-'] ~= ''

  if has_plus_version then hunks[#hunks + 1] = { '+' .. k_info['+'], 'DiffAdd' } end

  if has_minus_version then
    if has_plus_version then hunks[#hunks + 1] = { ', ' } end
    hunks[#hunks + 1] = { '-' .. k_info['-'], 'DiffDelete' }
  end

  return hunks
end

local function helptag_version(word, ...)
  local current_word = word
  local info_to_display

  local b_helpful_word = vim.b._helpful_word
  if not b_helpful_word or b_helpful_word[1] ~= word then
    if not data[word] then return end
    info_to_display = data[word]
    vim.b._helpful_word = { word, word, info_to_display }
  else
    current_word = b_helpful_word[2]
    info_to_display = b_helpful_word[3]
  end

  local keys = { 'neovim', 'vim' }

  local args = { ... }
  local has_args = #args > 0
  local display_width = has_args and args[1] or 0

  if not has_args then vim.api.nvim_command('redraw') end

  local hunks_to_echo = {}
  local format_str = '%' .. display_width .. 's'
  hunks_to_echo[#hunks_to_echo + 1] = { string.format(format_str, current_word), 'Special' }

  for _, k in ipairs(keys) do
    local key_hunks = get_version_info_hunks_for_key(k, info_to_display)
    for _, hunk in ipairs(key_hunks) do
      hunks_to_echo[#hunks_to_echo + 1] = hunk
    end
  end
  vim.api.nvim_echo(hunks_to_echo, false, {})
end

---@param pattern string
function M.lookup(pattern)
  local clean_pattern = pattern:gsub('.+@%w+$', '', 1)

  load_data()

  local matched_tags = {}
  local max_width = 0

  local lower_clean_pattern = clean_pattern:lower()

  for tag in pairs(data) do
    if tag:lower():find(lower_clean_pattern) then
      matched_tags[#matched_tags + 1] = tag
      max_width = math.max(max_width, #tag)
    end
  end

  table.sort(matched_tags, lookup_sort)

  for _, tag in ipairs(matched_tags) do
    helptag_version(tag, max_width)
  end
end

return M
