-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Hold until cast (Tactara/Hold.lua): plays the Rogue key through simulated
-- fights. Loaded by tests/level_coverage.lua. Energy, the global cooldown,
-- missed attacks and combo points are modelled. Energy costs are Classic's
-- where WoW Forever's aren't known. Macros follow what the game did in the
-- owner's /tac probe key recording (December 18, 2026):
--   * a skill that can't go off ends that press: later lines aren't tried,
--     even when they're ready (skills on the global cooldown; Premeditation
--     isn't in these macros)
--   * in the last 0.4 seconds of the global cooldown one skill is queued; a
--     second one fails
--   * /castsequence moves on only when its spell is cast, and starts over
--     after the fight

local COST = { ["Sinister Strike"] = 40, Hemorrhage = 30, Mutilate = 60, Eviscerate = 35, ["Slice and Dice"] = 25,
  Rupture = 25, ["Death Mark"] = 35, Shank = 20, ["Ghostly Strike"] = 40, Riposte = 10, ["Cold Blood"] = 0,
  ["Adrenaline Rush"] = 0, ["Blade Flurry"] = 25 }
local CD = { Shank = 12, ["Ghostly Strike"] = 20, Riposte = 6, ["Death Mark"] = 10, ["Cold Blood"] = 180,
  ["Adrenaline Rush"] = 300, ["Blade Flurry"] = 120 }
local GIVES = { ["Sinister Strike"] = 1, Hemorrhage = 1, Mutilate = 2, Shank = 1, ["Ghostly Strike"] = 1 }
local FINISHER = { Eviscerate = true, ["Slice and Dice"] = true, Rupture = true, ["Death Mark"] = true }

-- comp: the compiled rotation; hold: play its hold turns, else its steps.
-- o: miss (chance), keep (combo points stay when the target changes), seconds,
-- enemy (seconds each one lives), pull (enemies per fight), every (seconds
-- between presses), other (casts outside the sequence don't move it on),
-- opener (combo points each fight starts with)
return function(comp, hold, o)
  local now, energy, cp, gcd, cds = 0, 100, o.opener or 0, 0, {}
  local seqIdx, step, turn, target = 1, comp.loopStart, 1, 0
  local r = { casts = 0, gap = 0, finishers = {}, uses = {}, wasted = 0, evis = 0, evisCP = 0 }
  local lastCast, queued = 0, nil
  local function Land(s, fromSeq)
    energy = energy - (COST[s] or 0)
    gcd, cds[s] = now + 1, now + (CD[s] or 0)
    if FINISHER[s] then
      r.finishers[s] = (r.finishers[s] or 0) + 1
      if s == "Eviscerate" then r.evis = r.evis + 1; r.evisCP = r.evisCP + cp end
      cp = 0
    elseif GIVES[s] and math.random() >= o.miss then
      if cp == 5 then r.wasted = r.wasted + 1 end
      cp = math.min(5, cp + GIVES[s])
    end
    if hold and s == comp.hold.seq[seqIdx] and (fromSeq or not o.other) then seqIdx = seqIdx % #comp.hold.seq + 1 end
    r.uses[s] = (r.uses[s] or 0) + 1
    r.casts, r.gap, lastCast = r.casts + 1, math.max(r.gap, now - lastCast), now
  end
  local function Try(s, fromSeq)                             -- false: the press ends here
    if queued or gcd - now > 0.4 or (cds[s] or 0) > math.max(now, gcd) or energy < (COST[s] or 0) then return false end
    if s == "Riposte" and math.random() > 0.02 then return false end       -- only after a parry
    if FINISHER[s] and cp == 0 then return false end
    if gcd > now then queued = { s, fromSeq } else Land(s, fromSeq) end
    return true
  end
  local nextPress, every = 0, o.every or 0.3
  while now < o.seconds do
    if queued and now >= gcd then
      local s, fromSeq = queued[1], queued[2]
      queued = nil
      Land(s, fromSeq)
    end
    if now >= nextPress then
      nextPress = nextPress + every
      if hold then
        for line in comp.hold.turns[turn]:gmatch("[^\n]+") do
          local list, s = line:match("^/castsequence reset=combat (.+)$"), line:match("^/cast (.+)$")
          if list then s = comp.hold.seq[seqIdx] end
          if s and not Try(s, list ~= nil) then break end
        end
        turn = turn % #comp.hold.turns + 1
      else
        for _, s in ipairs(comp.steps[step].spells) do if not Try(s) then break end end
        step = step < #comp.steps and step + 1 or comp.loopStart
      end
    end
    now = now + 0.05
    energy = math.min(100, energy + 0.5)
    if math.floor(now / o.enemy) ~= target then             -- a new enemy
      target = math.floor(now / o.enemy)
      if target % o.pull == 0 then                          -- and the fight is over: rest, then the next pull
        energy, step, turn, seqIdx, queued = 100, comp.loopStart, 1, 1, nil
        cp = o.opener or 0
      elseif not o.keep then cp = 0 end
    end
  end
  r.gap = math.max(r.gap, now - lastCast)
  return r
end
