-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: rotation text you can edit step by step (for the builder view).
-- Pure Lua (no WoW API calls) so it can be tested outside the game.
--
-- The text stays the one and only rotation: a document is its lines, plus an
-- index of which line is which step. Every change edits only the lines it is
-- about, so comments, checks (@health 50), sections and spacing written by
-- hand stay as they were. The index is read again after every change, with
-- the same rules as ns.Parse (Parser.lua).
--
--   doc:Steps("loop")    { { first = , last = , weight = , lines = { line, ... } }, ... }
--   line                 { at = line number, indent = , weight = , cmd = , tail = , spells = }
--   The first line of a step is its spell; the others are its fallbacks.

local ADDON, ns = ...
ns = ns or {}

local Doc = {}
Doc.__index = Doc
ns.RotationDoc = Doc

local INDENT = "    "
local WEIGHTED = { loop = true, aoe = true }               -- "3x" counts here
local STEPS = { opener = true, loop = true, aoe = true, aoeopener = true }   -- fallbacks allowed here

function Doc.HasWeights(section) return WEIGHTED[section] == true end
function Doc.HasFallbacks(section) return STEPS[section] == true end

local function ReadLine(raw, at)
  local s = ns.trim(raw)
  local w, rest = s:match("^(%d+)%s*[xX]%s+(.+)$")
  if w then s = rest end
  if not s:find("^/") then return nil end                  -- the parser skips it with a warning
  local cmd, tail = ns.SplitAnnotations(s)
  return { at = at, indent = raw:match("^[ \t]*"), weight = w and tonumber(w) or nil, cmd = cmd, tail = tail,
    spells = ns.SpellsInCommand(cmd) }
end

function Doc:Scan()
  self.sections, self.headings = {}, {}
  local section, last
  for i, raw in ipairs(self.lines) do
    local s = ns.trim(raw)
    if s == "" or s:sub(1, 1) == "#" or s:sub(1, 2) == "--" then
      -- blank line or comment
    elseif s:match("^%[.*%]$") then
      section = ns.SECTION_ALIASES[s:match("^%[%s*(.-)%s*%]$"):lower()]
      last = nil
      if section then
        self.sections[section] = self.sections[section] or {}
        self.headings[section] = self.headings[section] or i
      end
    elseif not s:find("^/") and not s:find("^%d+%s*[xX]%s") and s:find("^%a[%w_%- ]*:") then
      -- name:, class:, ...
    elseif section then
      local line = ReadLine(raw, i)
      if line then
        if STEPS[section] and last and raw:match("^[ \t]+%S") then
          last.lines[#last.lines + 1] = line
          last.last = i
        else
          local w = WEIGHTED[section] and line.weight or 1
          last = { first = i, last = i, lines = { line }, weight = math.max(1, math.min(ns.MAX_WEIGHT, w)) }
          table.insert(self.sections[section], last)
        end
      end
    end
  end
end

function Doc.New(text)
  local self = setmetatable({ lines = {} }, Doc)
  text = tostring(text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
  for raw in (text .. "\n"):gmatch("(.-)\n") do self.lines[#self.lines + 1] = raw end
  self:Scan()
  return self
end

function Doc:Text() return table.concat(self.lines, "\n") end
function Doc:Steps(section) return self.sections[section] or {} end

---------------------------------------------------------------------------
-- Writing lines
---------------------------------------------------------------------------

local function Render(indent, weight, cmd, tail)
  return (indent or "") .. (weight and (weight .. "x ") or "") .. cmd .. ((tail and tail ~= "") and (" " .. tail) or "")
end

function Doc:Put(line)                                     -- write a changed line back
  self.lines[line.at] = Render(line.indent, line.weight, line.cmd, line.tail)
end

-- An indented first line counts as a step only because nothing is above it.
-- Take the indent off before putting anything there.
function Doc:Straighten(section)
  for _, step in ipairs(self:Steps(section)) do
    local line = step.lines[1]
    if line.indent ~= "" then line.indent = ""; self:Put(line) end
  end
end

-- The line number after which step `pos` of a section would go. Makes the
-- section if the text doesn't have it yet.
function Doc:Slot(section, pos)
  local steps = self:Steps(section)
  pos = math.max(1, math.min(#steps + 1, pos or (#steps + 1)))
  if pos > 1 then return steps[pos - 1].last, pos end
  if not self.headings[section] then
    local L = self.lines
    while #L > 0 and ns.trim(L[#L]) == "" do L[#L] = nil end
    if #L > 0 then L[#L + 1] = "" end
    L[#L + 1] = "[" .. (section == "aoeopener" and "aoe-opener" or section) .. "]"
    L[#L + 1] = ""
    self:Scan()
  end
  return self.headings[section], 1
end

---------------------------------------------------------------------------
-- Changes. Each returns what it made (or nil when there was nothing to do).
---------------------------------------------------------------------------

-- A new step at `pos` (the end without one). Returns its number.
function Doc:AddStep(section, pos, cmd, tail, weight)
  self:Straighten(section)
  local after
  after, pos = self:Slot(section, pos)
  table.insert(self.lines, after + 1, Render("", WEIGHTED[section] and (weight or 1) or nil, cmd, tail))
  self:Scan()
  return pos
end

-- A line inside step `n`, at place `pos` (1 = the step's own spell, and the
-- old one becomes the first fallback). Returns the place.
function Doc:AddLine(section, n, pos, cmd, tail)
  local step = self:Steps(section)[n]
  if not (step and STEPS[section]) then return nil end
  self:Straighten(section)
  local count = #step.lines
  pos = math.max(1, math.min(count + 1, pos or (count + 1)))
  local indent = count > 1 and step.lines[2].indent or INDENT
  if pos == 1 then
    local old = step.lines[1]
    local weight = old.weight
    old.indent, old.weight = indent, nil
    self:Put(old)
    table.insert(self.lines, old.at, Render("", weight, cmd, tail))
  else
    table.insert(self.lines, step.lines[pos - 1].at + 1, Render(indent, nil, cmd, tail))
  end
  self:Scan()
  return pos
end

-- Take one line out of a step. When that's the step's own spell, its first
-- fallback takes over (and keeps the "3x"). Returns the line's cmd, tail and
-- whether the whole step is gone.
function Doc:RemoveLine(section, n, k)
  local step = self:Steps(section)[n]
  local line = step and step.lines[k]
  if not line then return nil end
  local heir = k == 1 and step.lines[2]
  if heir then
    heir.indent, heir.weight = "", line.weight
    self:Put(heir)
  end
  table.remove(self.lines, line.at)
  self:Scan()
  return line.cmd, line.tail or "", #step.lines == 1
end

-- Comments between a step's lines stay.
function Doc:RemoveStep(section, n)
  local step = self:Steps(section)[n]
  if not step then return nil end
  for k = #step.lines, 1, -1 do table.remove(self.lines, step.lines[k].at) end
  self:Scan()
  return true
end

-- Move step `from` so that it ends up as number `to`.
function Doc:MoveStep(section, from, to)
  local steps = self:Steps(section)
  local step = steps[from]
  to = math.max(1, math.min(#steps, to or from))
  if not step or to == from then return nil end
  self:Straighten(section)
  local block = {}
  for _ = step.first, step.last do block[#block + 1] = table.remove(self.lines, step.first) end
  self:Scan()
  local after = self:Slot(section, to)
  for i, raw in ipairs(block) do table.insert(self.lines, after + i, raw) end
  self:Scan()
  return to
end

-- Move line `k` of step `n` into step `toStep` at place `toPos` (both as
-- they are before the move). Returns the step and place it ended up at.
function Doc:MoveLine(section, n, k, toStep, toPos)
  local step, target = self:Steps(section)[n], self:Steps(section)[toStep]
  if not (step and step.lines[k] and target) then return nil end
  toPos = math.max(1, math.min(#target.lines + 1, toPos or (#target.lines + 1)))
  if n == toStep then
    if toPos > k then toPos = toPos - 1 end
    if toPos == k then return nil end
  end
  local cmd, tail, gone = self:RemoveLine(section, n, k)
  if gone and toStep > n then toStep = toStep - 1 end
  return toStep, self:AddLine(section, toStep, toPos, cmd, tail)
end

-- Line `k` of step `n` becomes a step of its own at `pos` (as numbered
-- before the move). Returns its number.
function Doc:SplitLine(section, n, k, pos)
  local steps = self:Steps(section)
  local step = steps[n]
  if not (step and step.lines[k]) then return nil end
  if #step.lines == 1 then                                 -- it already is one
    if pos > n then pos = pos - 1 end
    return self:MoveStep(section, n, pos)
  end
  local cmd, tail = self:RemoveLine(section, n, k)
  return self:AddStep(section, pos, cmd, tail)
end

function Doc:SetWeight(section, n, weight)
  local step = self:Steps(section)[n]
  if not (step and WEIGHTED[section]) then return nil end
  weight = math.max(1, math.min(ns.MAX_WEIGHT, weight))
  if weight == step.weight then return nil end
  local line = step.lines[1]
  line.weight = weight
  self:Put(line)
  self:Scan()
  return weight
end

-- Where a ground spell lands: "normal", "cursor" ([@cursor]), "player"
-- ([@player]), or "custom" for a line with other macro conditions or
-- several spells, which the builder leaves to the text view.
local AIM = { cursor = "[@cursor]", player = "[@player]" }

function Doc.Aim(line)
  if not (line and line.spells and #line.spells == 1) then return "custom" end
  local cond = line.cmd:match("^/%a+%s*(%b[])")
  if not cond then return line.cmd:find("[%[;]") and "custom" or "normal" end
  local rest = line.cmd:match("^/%a+%s*%b[](.*)$")
  if rest:find("[%[;]") then return "custom" end
  local plain = cond:gsub("%s", ""):lower()
  for aim, text in pairs(AIM) do if plain == text then return aim end end
  return "custom"
end

function Doc:SetAim(section, n, k, aim)
  local step = self:Steps(section)[n]
  local line = step and step.lines[k]
  local now = Doc.Aim(line)
  if now == "custom" or now == aim then return nil end
  local verb = line.cmd:match("^(/%a+)")
  local spell = line.cmd:gsub("^/%a+%s*", ""):gsub("^%b[]%s*", "")
  line.cmd = verb .. " " .. (AIM[aim] and (AIM[aim] .. " ") or "") .. spell
  self:Put(line)
  self:Scan()
  return aim
end

-- "@health 50" of a line: the number, or nil without one (or with "above").
function Doc.Health(line)
  return line and line.tail and tonumber((line.tail:match("@health%s+(%d+)")))
end

function Doc:SetHealth(section, n, k, percent)
  local step = self:Steps(section)[n]
  local line = step and step.lines[k]
  if not line then return nil end
  percent = math.max(5, math.min(95, percent))
  if Doc.Health(line) then
    line.tail = line.tail:gsub("(@health%s+)%d+", "%1" .. percent, 1)
  elseif (line.tail or ""):find("@health", 1, true) then
    return nil                                             -- "@health above 60": text view
  else
    line.tail = (line.tail and (line.tail .. " ") or "") .. "@health " .. percent
  end
  self:Put(line)
  self:Scan()
  return percent
end

-- Copy a section's steps to the end of another one (start the AoE key from
-- the loop). Returns how many.
function Doc:CopySteps(from, to)
  local raws, steps = {}, self:Steps(from)
  for _, step in ipairs(steps) do
    for _, line in ipairs(step.lines) do raws[#raws + 1] = { line = line, main = line == step.lines[1] } end
  end
  if #raws == 0 then return 0 end
  local count = #self:Steps(to)
  self:Straighten(to)
  local after = self:Slot(to, count + 1)
  for i, r in ipairs(raws) do
    local l = r.line
    table.insert(self.lines, after + i, Render(r.main and "" or (l.indent ~= "" and l.indent or INDENT),
      r.main and WEIGHTED[to] and (l.weight or 1) or nil, l.cmd, l.tail))
  end
  self:Scan()
  return #steps
end

-- name:, class:, ... (the parser keeps the last one it reads).
function Doc:Meta(key)
  local value, at
  for i, raw in ipairs(self.lines) do
    local k, v = ns.trim(raw):match("^(%a[%w_%- ]*):%s*(.-)$")
    if k and ns.trim(k):lower() == key then value, at = v, i end
  end
  return value, at
end

function Doc:SetMeta(key, value)
  local old, at = self:Meta(key)
  if old == value then return nil end
  if at then self.lines[at] = key .. ": " .. value else table.insert(self.lines, 1, key .. ": " .. value) end
  self:Scan()
  return value
end
