-- Stub: records each construction site that completes, through the shared library (Lib.lua).

local M = SmrStub

M.SUMMARY = T(594802001001, "Records each construction site that completes")

M.complete_key = M.Hook("ConstructionSite", "Complete", "Completed", function(site)
  M.completed = site
end, function(original, hook)
  return function(site, ...)
    local results = table.pack(original(site, ...))
    M.Guard("complete", hook, site)

    return table.unpack(results, 1, results.n)
  end
end)

M.Banner(string.format("%d disabled", #M.disabled))
