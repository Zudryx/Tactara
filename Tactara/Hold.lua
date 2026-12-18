-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: Hold until cast (off unless you turn it on; Rogues for now).
--
-- The key normally moves one step per press, because the game doesn't let it
-- see whether a cast worked. The game's own /castsequence does wait for each
-- cast. With this on, the presses of a fight take turns, made from the
-- rotation's [hold] section (ns.Compile):
--   /castsequence      builders and finishers, each waiting until it's cast
--   the @first lines   skills with a cooldown, one on each press in between
--   the @last lines    when the sequence's spell can't be cast for another
--                      reason than Energy (a finisher after a missed builder)
-- like this: sequence, Shank, sequence, Ghostly Strike, sequence, Sinister
-- Strike, and around. One skill per press, because in the recordings a
-- skill that can't go off ends the press (not Premeditation, which doesn't
-- use the global cooldown): with all of them in one macro (tests 88
-- to 91), Ghostly Strike's cooldown kept everything behind it from being
-- tried (recorded with /tac probe key, December 18, 2026).
-- Before the fight the key works as always. One press is still one press:
-- nothing is cast without it.
--
-- For the key bar, Tactara follows the sequence from your own casts. It does
-- not ask the game (QueryCastSequence): that touches tables Blizzard's secure
-- /castsequence code uses, and could taint it.

local ADDON, ns = ...

local H = { idx = 1, running = false }
ns.Hold = H

-- The hold macro of this rotation, if the setting is on and it has one.
function ns.HoldOn(comp)
  return TactaraCharDB and TactaraCharDB.holdCast and comp and comp.hold or nil
end

-- The game starts a sequence over when you leave combat or die
-- (reset=combat), and then counts again from the next press. Not on a new
-- target: in tests/hold_sim.lua that rarely got past the first finisher when
-- enemies die quickly.
function H.Reset()
  H.idx, H.running = 1, false
end

function H.Press(button)
  if button == ns.mainButton and ns.HoldOn(ns.compiled.main) and InCombatLockdown() then H.running = true end
end

-- One of your casts went through: the sequence moves on if it was its spell.
function H.Cast(name)
  local hold = ns.HoldOn(ns.compiled.main)
  if not (hold and H.running) then return end
  -- in some fights the game hides your casts from addons: assume it was ours
  if not ns.IsSecret(name) and name ~= hold.seq[H.idx] then return end
  H.idx = H.idx + 1
  if H.idx > #hold.seq then H.Reset() end
end

-- What the key casts next, up to n spells: a ready @first spell, then the
-- sequence from where it is. With all, once around.
function ns.HoldQueue(hold, n, all)
  local q = {}
  for _, s in ipairs(hold.first) do
    local state = ns.UsableState(s)
    if #q < n and ns.SpellReady(s) and state ~= "power" then q[#q + 1] = s end
  end
  local i = H.idx
  for _ = 1, all and #hold.seq or n do
    if #q >= n then break end
    q[#q + 1] = hold.seq[i]
    i = i % #hold.seq + 1
  end
  return q
end

function ns.SetHold(on)
  TactaraCharDB.holdCast = on and true or false
  if not on then
    ns.Print("Hold until cast is off: the key moves one step per press.")
  else
    local comp = ns.compiled.main
    if comp and comp.hold then
      ns.Print("Hold until cast is on: in a fight, the key waits on each builder and finisher until it's cast.")
    elseif comp and comp.holdTooLong then
      ns.Print("Hold until cast is on, but this rotation's macro is too long for the game, so the key works as usual.")
    else
      ns.Print("Hold until cast is on, but this rotation has no [hold] section, so the key works as usual.")
    end
  end
  if InCombatLockdown() then ns.Print("It takes effect after this fight.") end
  ns.Rebuild("hold until cast")
end

local f = CreateFrame("Frame")
H.frame = f
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_DEAD" }) do pcall(f.RegisterEvent, f, e) end
pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
f:SetScript("OnEvent", function(_, event, _, _, spellID)
  if event ~= "UNIT_SPELLCAST_SUCCEEDED" then H.Reset() return end
  local ok, name = pcall(function() return C_Spell.GetSpellName(spellID) end)
  if ok and name ~= nil then H.Cast(name) end
end)
