-- Smoke's last step for each mod, which tools/game.sh smoke sends after the mod's sequence with
-- `local ID = "<ModId>"` above it: the mod's shared-library records (its namespace, the table named
-- for its id) hold no disabled feature and no failure in this session. A case injecting a failure
-- clears it.

local M = rawget(_G, ID)
if type(M) ~= "table" or type(M.disabled) ~= "table" or type(M.failures) ~= "table" then
  return "FAIL health: " .. ID .. " has no library records"
end

local lines = {}
for _, entry in ipairs(M.disabled) do
  lines[#lines + 1] = "disabled " .. entry.what .. ": " .. entry.why
end
for context, count in sorted_pairs(M.failures) do
  lines[#lines + 1] = "failed " .. context .. " (" .. count .. "x)"
end

return #lines == 0 and "PASS health" or "FAIL health\n" .. table.concat(lines, "\n")
