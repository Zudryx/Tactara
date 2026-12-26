-- A stand-in for the game's talent API, with the real trees of WoW Forever
-- from tests/talent_fixtures. install("warrior", earned points) puts one in.
return function(class, earned)
  local byId, order = {}, {}
  for _, n in ipairs(dofile("tests/talent_fixtures/" .. class .. ".lua")) do
    byId[n.id] = { x = n.x, y = n.y, rank = 0, max = n.max, name = n.name, spell = n.spell, to = n.to }
    order[#order + 1] = n.id
  end
  C_ClassTalents = {
    GetActiveConfigID = function() return 1 end,
    CanChangeTalents = function() return true, true end,
    CommitConfig = function() return true end,
  }
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1117 } } end,
    GetTreeNodes = function() return order end,
    GetNodeInfo = function(_, id)
      local n, edges = byId[id], {}
      for _, t in ipairs(n.to) do edges[#edges + 1] = { targetNode = t } end
      return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, ranksPurchased = n.rank, entryIDs = { id }, visibleEdges = edges, subTreeID = 0 }
    end,
    GetEntryInfo = function(_, id) return { definitionID = id, maxRanks = byId[id].max } end,
    GetDefinitionInfo = function(id) return { spellID = byId[id].spell, overrideName = byId[id].name } end,
    GetTreeCurrencyInfo = function() return { { maxQuantity = earned or 0 } } end,
    CanPurchaseRank = function() return true end,
    PurchaseRank = function(_, id) byId[id].rank = byId[id].rank + 1; return true end,
    ConfigHasStagedChanges = function() return false end,
    RollbackConfig = function() end,
  }
end
