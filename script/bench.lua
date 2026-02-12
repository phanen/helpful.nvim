local uv = vim.uv

local bench = function(lookup, times)
  local start = uv.hrtime()
  vim._with({ silent = true }, function()
    for _ = 1, times or 10 do
      lookup('wild')
      lookup('term')
      lookup('lsp')
      lookup('diag')
      lookup('ls')
    end
  end)
  local elapsed = uv.hrtime() - start
  print(string.format('Elapsed time: %.2f ms\n', elapsed / 1e6))
end

bench(require('helpful').lookup)
bench(vim.fn['helpful#lookup'])

-- Elapsed time: 221.67 ms
-- Elapsed time: 6500.89 ms
