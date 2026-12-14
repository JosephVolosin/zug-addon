local addonName, ns = ...

local frame = CreateFrame("Frame")

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("CHAT_MSG_SKILL")
frame:RegisterEvent("CHAT_MSG_LOOT")
frame:RegisterEvent("ENCOUNTER_END")
frame:RegisterEvent("PLAYER_DEAD")
-- frame:RegisterEvent("COMBAT_LOG_FILTERED")

local lastHit
local skillUpPattern = ERR_SKILL_UP_SI:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
local lootGuidLocation = 12
local rareItem = Enum and Enum.ItemQuality and Enum.ItemQuality.Rare or 3
local itemTextPattern = "|c%x+|Hitem:.-|h%[.-%]|h|r"

local function handleCombatLog()
    local _, sub, _, srcGUID, srcName, _, _ dstGUID, dstName = CombatLogGetCurrentEventInfo()
    if dstGUID ~= UnitGUID("player") then return end

    local spellName, damage, overkill
    if sub == "PARTY_KILL" and not inBattleground() then
        ns.logPvPKill(dstName, ZugAddonCharacterDB)
    elseif sub == "SWING_DAMAGE" then
        
    elseif sub == "RANGE_DAMAGE" or sub == "SPELL_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" then
        local id
        id, spellName, _, damage, overkill = select(12, CombatLogGetCurrentInfo())
    elseif sub == "ENVIRONMENTAL_DAMAGE" then
        local environment
        environment, damage, overkill = select(12, CombatLogGetCurrentEventInfo())
        spellName, srcName = environment, environment
    else
        return
    end
    lastHit = {
        source = srcName,
        sourceGUID = srcGUID,
        ability = spellName,
        damage = damage,
        overkill = overkill,
        event = sub
    }
end

local function getPos()
    local map =  C_Map.GetBestMapForUnit("player")
    local position = C_Map.GetPlayerMapPosition(map, "player")
    local x, y
    if map and position then
        x, y = position:GetXY()
        local wx, wy, wz, instanceID = UnitPosition("player")
        return {
            map = map,
            x = x,
            y = y,
            worldX = wx,
            worldY = wy,
            worldZ = wz,
            zone = GetZoneText(),
            subzone = GetSubZoneText(),
            instance = instanceID
        }
    end
end

-- Checks if the player is in a battleground
local function inBattleground()
    local _, instanceType = IsInInstance()
    return instanceType == "pvp"
end

-- TODO
--function ns.logImportantQuestComplete()

--end

-- TODO
--function ns.logExaltedRep()

--end

-- Logs >= blue quality loot
function ns.logLoot(text, player, db)
    local itemLink = text:match(itemTextPattern)
    if not itemLink then return end

    local item = Item:CreateFromItemLink(itemLink)
    item:ContinueOnItemLoad(function()
        if item:GetItemQuality() >= rareItem then
            local lootEntry = {
                name = item:GetItemName(),
                quality = item:GetItemQuality(),
                date = date("%Y-%m-%d %H:%M:%S", time())
            }
            table.insert(db.loot, lootEntry)
            DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Logged " .. item:GetItemName())
        end
    end)
end

-- Log PvP kills (not including BGs)
function ns.logPvPKill(victim, db)
    if srcGUID == UnitGUID("player") and (dstGUID or ""):find("^Player%-") then
        local killEntry = {
            killed = victim,
            date = date("%Y-%m-%d %H:%M:%S", time())
        }
        table.insert(db.pvpKill, killEntry)
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Logged kill on" .. victim)
        return killEntry
    end
    return nil
end

-- Log PvP deaths (not including BGs)
function ns.logPvPDeath(db)
    if not lastHit or not (lastHit.sourceGUID or ""):find("^Player%-") then return end
    local deathEntry = {
        killer = lastHit.source,
        date = date("%Y-%m-%d %H:%M:%S", time())
    }
    table.insert(db.pvpDeath, deathEntry)
    DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Logged death in PvP. GGs.")
    return deathEntry
end

-- Logs any boss kills
function ns.logBossKill(encounterName, db)
    local bossEntry = {
        name = encounterName,
        date = date("%Y-%m-%d %H:%M:%S", time())
    }
    table.insert(db.bossKills, bossEntry)
    DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Logged " .. encounterName .. " kill.")
    return bossEntry
end

-- Logs when the character maxes any profession
function ns.logProfessionMax(professionSkillUpText, db)
    local profession, rank = professionSkillUpText:match(skillUpPattern)
    if profession then
        profession = string.lower(profession)
        rank = tonumber(rank)
        if rank == 300 then
            db.professions[profession] = db.professions[profession] or {}
            table.insert(db.professions[profession], date("%Y-%m-%d %H:%M:%S", time()))
            DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Logged 300 " .. profession .. " - congrats!")
        end
    end
end

-- Logs when the character hits level 60 (not retroactive)
function ns.logLevelMax(level, db)
    if level == 60 then
        table.insert(db.level60, date("%Y-%m-%d %H:%M:%S", time()))
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Logged level 60 - congrats!")
    end
    return nil
end

frame:SetScript("OnEvent", function(self, event, ...)
    -- Initialize saved variables database
    if event == "ADDON_LOADED" then
        local text = ...
        if text ~= addonName then return end
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r loaded" .. "!")
        -- Initialize per-character saved variable table if used
        ZugAddonCharacterDB = ZugAddonCharacterDB or {}
        ZugAddonCharacterDB.level60 = ZugAddonCharacterDB.level60 or {}
        ZugAddonCharacterDB.loot = ZugAddonCharacterDB.loot or {}
        ZugAddonCharacterDB.pvpKill = ZugAddonCharacterDB.pvpKill or {}
        ZugAddonCharacterDB.pvpDeath = ZugAddonCharacterDB.pvpDeath or {}
        ZugAddonCharacterDB.professions = ZugAddonCharacterDB.professions or {}
        ZugAddonCharacterDB.bossKills = ZugAddonCharacterDB.bossKills or {}
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555ZugAddon:|r Database initialized")
    -- elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    --     handleCombatLog()
    elseif event == "PLAYER_LEVEL_UP" then
        local level = ...
        levelUpEntry = ns.logLevelMax(level, ZugAddonCharacterDB)
    elseif event == "CHAT_MSG_SKILL" then
        local text = ...
        rankUpEntry = ns.logProfessionMax(text, ZugAddonCharacterDB)
    elseif event == "CHAT_MSG_LOOT" then
        local text, playerName = ...
        local guid = select(lootGuidLocation, ...)
        if guid == UnitGUID("player") then
            ns.logLoot(text, playerName, ZugAddonCharacterDB)
        end
    elseif event == "ENCOUNTER_END" then
        local _, encounterName, _, _, success = ...
        if success == 1 then
            bossKillEntry = ns.logBossKill(encounterName, ZugAddonCharacterDB)
        end
        -- TODO: Do we want to log wipes as well?
    elseif event == "PLAYER_DEAD" then
        if inBattleground() then return end
        pvpDeathLog = ns.logPvPDeath(ZugAddonCharacterDB)
    end
end)