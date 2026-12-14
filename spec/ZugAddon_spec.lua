local testDate = "2026-12-06 22:11:36"

describe("ZugAddon", function()
  local frame, ns

  before_each(function()
    -- fake frame that records what the addon registers
    frame = {
      events = {},
      scripts = {},
      RegisterEvent = function(self, e) self.events[e] = true end,
      SetScript = function(self, name, fn) self.scripts[name] = fn end,
    }
    _G.CreateFrame = function() return frame end
    _G.DEFAULT_CHAT_FRAME = {
      AddMessage = spy.new(function() end),
    }
    _G.time = function() return testDate end
    _G.date = function() return testDate end
    _G.ERR_SKILL_UP_SI = "Your skill in %s has increased to %d."
    _G.ZugAddonCharDB = { level60 = {}, professions = {}, bossKills = {} }

    -- WoW passes (addonName, namespace) to every addon file
    ns = {}
    local chunk = assert(loadfile("ZugAddon.lua"))
    chunk("ZugAddon", ns)
  end)

  it("handles a level up", function()
    spy.on(ns, "logLevelMax")
    frame.scripts.OnEvent(frame, "PLAYER_LEVEL_UP", 10, 50, 30, 1)
    assert.spy(ns.logLevelMax).was.called()
    assert.equals(0, #ZugAddonCharDB.level60)
    frame.scripts.OnEvent(frame, "PLAYER_LEVEL_UP", 60, 50, 30, 1)
    assert.spy(ns.logLevelMax).was.called()
    assert.equals(1, #ZugAddonCharDB.level60)
    assert.equals(testDate, ZugAddonCharDB.level60[1])
  end)

  it("handles a profession level up", function()
    spy.on(ns, "logProfessionMax")
    frame.scripts.OnEvent(frame, "CHAT_MSG_SKILL", "Your skill in Enchanting has increased to 12.")
    assert.spy(ns.logProfessionMax).was.called()
    assert.equals(0, #ZugAddonCharDB.professions)
    frame.scripts.OnEvent(frame, "CHAT_MSG_SKILL", "Your skill in Enchanting has increased to 300.")
    assert.spy(ns.logProfessionMax).was.called()
    assert.equals(1, #ZugAddonCharDB.professions.enchanting)
    assert.equals(testDate, ZugAddonCharDB.professions.enchanting[1])
  end)

  it("handles a boss kill", function()
    spy.on(ns, "logBossKill")
    local testEncounter = "The Boss"
    local testEntry = { date = testDate, name = testEncounter }
    frame.scripts.OnEvent(frame, "ENCOUNTER_END", 1, testEncounter, 1, 1, 0)
    assert.spy(ns.logBossKill).was_not.called()
    assert.equals(0, #ZugAddonCharDB.bossKills)
    frame.scripts.OnEvent(frame, "ENCOUNTER_END", 1, testEncounter, 1, 1, 1)
    assert.spy(ns.logBossKill).was.called()
    assert.equals(1, #ZugAddonCharDB.bossKills)
    assert.equals(testEntry.name, ZugAddonCharDB.bossKills[1].name)
    assert.equals(testEntry.date, ZugAddonCharDB.bossKills[1].date)
  end)
end)