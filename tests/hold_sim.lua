-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Hold until cast (Tactara/Hold.lua): plays the Rogue key through simulated
-- fights. Loaded by tests/level_coverage.lua. Energy, the global cooldown,
-- missed attacks and combo points are modelled; /castsequence follows the
-- game's rules (moves on only when its spell is cast, starts over after the
-- fight). Energy costs are Classic's where WoW Forever's aren't known.

local COST = { ["Sinister Strike"] = 40, Hemorrhage = 30, Mutilate = 60, Eviscerate = 35, ["Slice and Dice"] = 25,
  Rupture = 25, ["Death Mark"] = 35, Shank = 20, ["Ghostly Strike"] = 40, Riposte = 10, ["Cold Blood"] = 0,
  ["Adrenaline Rush"] = 0, ["Blade Flurry"] = 25 }
local CD = { Shank = 12, ["Ghostly Strike"] = 20, Riposte = 6, ["Death Mark"] = 10, ["Cold Blood"] = 180,
  ["Adrenaline Rush"] = 300, ["Blade Flurry"] = 120 }
local GIVES = { ["Sinister Strike"] = 1, Hemorrhage = 1, Mutilate = 2, Shank = 1, ["Ghostly Strike"] = 1 }
local FINISHER = { Eviscerate = true, ["Slice and Dice"] = true, Rupture = true, ["Death Mark"] = true }

-- comp: the compiled rotation; hold: play its hold macro, else its steps.
-- o: miss (chance), keep (combo points stay when the target changes), seconds,
-- enemy (seconds each one lives), pull (enemies per fight)
return function(comp, hold, o)
  local now, energy, cp, gcd, cds = 0, 100, 0, 0, {}
  local seqIdx, step, target, r = 1, comp.loopStart, 0, { casts = 0, gap = 0, finishers = {}, evis = 0, evisCP = 0 }
  local lastCast, resets = 0, ""
  local function Try(s)
    if now < gcd or (cds[s] or 0) > now or energy < (COST[s] or 0) then return false end
    if s == "Riposte" and math.random() > 0.02 then return false end       -- only after a parry
    if FINISHER[s] and cp == 0 then return false end
    energy = energy - (COST[s] or 0)
    gcd, cds[s] = now + 1, now + (CD[s] or 0)
    if FINISHER[s] then
      r.finishers[s] = (r.finishers[s] or 0) + 1
      if s == "Eviscerate" then r.evis = r.evis + 1; r.evisCP = r.evisCP + cp end
      cp = 0
    elseif GIVES[s] and math.random() >= o.miss then
      cp = math.min(5, cp + GIVES[s])
    end
    r.casts, r.gap, lastCast = r.casts + 1, math.max(r.gap, now - lastCast), now
    return true
  end
  local lines = {}
  for line in (hold and comp.hold.text or ""):gmatch("[^\n]+") do lines[#lines + 1] = line end
  while now < o.seconds do
    if hold then                                            -- one press: the macro's lines in order
      for _, line in ipairs(lines) do
        local reset, list = line:match("^/castsequence reset=(%S+) (.+)$")
        resets = reset or resets
        if list then
          local seq = {}
          for s in (list .. ", "):gmatch("(.-), ") do seq[#seq + 1] = s end
          if Try(seq[seqIdx]) then seqIdx = seqIdx % #seq + 1 end
        else
          local s = line:match("^/cast (.+)$")
          if s then Try(s) end
        end
      end
    else                                                    -- one press: one step, cast or not
      for _, s in ipairs(comp.steps[step].spells) do if Try(s) then break end end
      step = step < #comp.steps and step + 1 or comp.loopStart
    end
    now = now + 0.25                                        -- four presses a second
    energy = math.min(100, energy + 2.5)
    if math.floor(now / o.enemy) ~= target then             -- a new enemy
      target = math.floor(now / o.enemy)
      local over = target % o.pull == 0                     -- and the fight is over: rest, then the next pull
      if over then energy, step = 100, comp.loopStart end
      if over or resets:find("target") then seqIdx = 1 end
      if over or not o.keep then cp = 0 end
    end
  end
  r.gap = math.max(r.gap, now - lastCast)
  return r
end
