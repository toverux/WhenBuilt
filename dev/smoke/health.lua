-- Smoke test, last step: the mod disabled nothing and recorded no failure in this session.

local M = WhenBuilt

local lines = {}
for _, entry in ipairs(M.disabled) do
  lines[#lines + 1] = "disabled " .. entry.what .. ": " .. entry.why
end
for context, count in sorted_pairs(M.failures) do
  lines[#lines + 1] = "failed " .. context .. " (" .. count .. "x)"
end

return (
  #lines == 0 and "PASS health: " .. #M.SETTINGS .. " settings"
  or "FAIL health\n" .. table.concat(lines, "\n")
)
