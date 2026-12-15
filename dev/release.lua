-- Uploads When Built to Steam Workshop and Paradox Mods through the game's own Mod Editor, for the
-- wb-release skill. Load it with `bun tools/sm.ts -f dev/release.lua`, then call WBRelease.* from
-- the bridge. Mods may not call the uploaders (ModEnvBlacklist); the Mod Editor's upload ops are
-- what its toolbar buttons run, and each still asks for confirmation in the editor window.
--
-- The in-memory ModDef is adjusted before each upload, never the file:
-- - tags: the uploaders send ModDef.tags, a set of ModManagerTag ids, where both stores expect a
--   list of tag names: Steam then shows no tags.
-- - description: Paradox Mods answers 406, with no body, to a description holding the GitHub link
--   (as a link or as text); its sidebar shows the ModDef's external_links instead. Links become
--   their text for Paradox.
-- - image: Steam fits the preview into a square tile, Paradox Mods crops it to fill a 16:9 frame:
--   Steam gets preview-steam.jpg, Paradox the file's 16:9 preview.jpg (art/store.py makes both).
-- - version: every save of the ModDef adds 1 to its version in memory, so the file's is restored.
-- An upload that saves the ModDef (a first upload, a Paradox one) rewrites metadata.lua and
-- items.lua from memory, in the game's own format.

WBRelease = WBRelease or {}
local R = WBRelease

local function Mod()
  for _, mod in ipairs(ModsLoaded) do
    if mod.id == "WhenBuilt" then
      return mod
    end
  end
end

-- Opens the Mod Editor, which the upload ops need, and keeps the file's description, image and
-- version. The editor takes up to a minute to open, past the bridge's reply timeout.
function R.open()
  local mod = Mod()

  R.description = R.description or mod.description
  R.image = R.image or mod.image
  R.version = R.version or mod.version

  if type(next(mod.tags)) == "string" then
    local names = {}

    for id in pairs(mod.tags) do
      names[#names + 1] = g_Classes.ModManagerTag.id_to_paradox_tag_id[id] or id
    end

    table.sort(names)
    mod.tags = names
  end

  CreateRealTimeThread(function()
    R.editor = OpenModEditor(mod)
  end)

  return table.concat(mod.tags, ", ")
end

-- Starts an upload; the editor then asks for confirmation. store: "steam" or "paradox".
-- Answers "editor not open yet" until open() has opened it: the upload needs its window.
function R.upload(store)
  local mod = Mod()

  if not R.editor then
    return "editor not open yet"
  end

  mod.version = R.version

  if store == "paradox" then
    mod.description = R.description:gsub("<h OpenUrl [^>]*>(.-)</h>", "%1")
    mod.image = R.image
  else
    mod.description = R.description
    mod.image = R.image:gsub("preview%.jpg$", "preview-steam.jpg")
  end

  local op = store == "paradox" and GedOpUploadModToParadox or GedOpUploadModToSteam

  CreateRealTimeThread(function()
    op(R.editor, { mod })
  end)

  return "confirm in the Mod Editor"
end

-- The mod's ids and versions in memory, where a Paradox upload records its new pdx_version.
function R.state()
  local mod = Mod()

  FlushLogFile()

  return {
    version = mod:GetDisplayVersion(),
    steam_id = mod.steam_id,
    pdx_id = mod.pdx_id,
    pdx_version = mod.pdx_version,
  }
end

return "WBRelease loaded"
