-- hg-multicharacter server: characters are rows in the framework's players
-- table with identifier = license .. '#' .. slot. Selection/create/delete are
-- validated here; actual loading goes through hg-framework-core's
-- LoadCharacter export (never client-supplied identifiers).

local function license(src)
    return GetPlayerIdentifierByType(src, 'license')
end

local function charIdentifier(lic, slot)
    return ('%s#%d'):format(lic, slot)
end

-- One-time migration of a pre-multicharacter row (identifier = bare license)
-- into slot 1, carried across every table that keys on the identifier.
local function migrateLegacy(lic)
    local legacy = PostgreSQL.single.await(
        'SELECT identifier FROM players WHERE identifier = $1', { lic })
    if not legacy then return end

    local newId = charIdentifier(lic, 1)
    PostgreSQL.update.await('UPDATE players SET identifier = $1 WHERE identifier = $2', { newId, lic })
    for _, spec in ipairs({
        { table = 'inventories', column = 'identifier' },
        { table = 'apartments', column = 'owner' },
        { table = 'weed_plants', column = 'owner' },
    }) do
        pcall(function()
            PostgreSQL.update.await(
                ('UPDATE %s SET %s = $1 WHERE %s = $2'):format(spec.table, spec.column, spec.column),
                { newId, lic })
        end)
    end
    print(('[hg-multicharacter] migrated legacy character %s -> slot 1'):format(lic))
end

local function listCharacters(lic)
    migrateLegacy(lic)
    local rows = PostgreSQL.query.await(
        [[SELECT identifier, name, money, bank, job FROM players WHERE identifier LIKE $1 || '#%']],
        { lic }) or {}
    local characters = {}
    for _, row in ipairs(rows) do
        local slot = tonumber(row.identifier:match('#(%d+)$'))
        if slot then
            characters[slot] = {
                slot = slot,
                name = row.name,
                money = tonumber(row.money) or 0,
                bank = tonumber(row.bank) or 0,
                job = row.job,
            }
        end
    end
    return characters
end

local function validSlot(slot)
    slot = tonumber(slot)
    return slot and slot >= 1 and slot <= Config.maxCharacters and slot % 1 == 0 and slot or nil
end

local function validNamePart(part)
    return type(part) == 'string'
        and #part >= Config.nameMinLength and #part <= Config.nameMaxLength
        and part:match('^%a+$') ~= nil
end

lib.callback.register('hg-multicharacter:getCharacters', function(src)
    local lic = license(src)
    if not lic then return {} end
    return listCharacters(lic)
end)

lib.callback.register('hg-multicharacter:selectCharacter', function(src, slot)
    slot = validSlot(slot)
    local lic = license(src)
    if not slot or not lic then return false, 'Invalid selection' end

    local identifier = charIdentifier(lic, slot)
    local row = PostgreSQL.single.await('SELECT identifier FROM players WHERE identifier = $1', { identifier })
    if not row then return false, 'That slot is empty' end

    return exports['hg-framework-core']:LoadCharacter(src, identifier)
end)

lib.callback.register('hg-multicharacter:createCharacter', function(src, slot, firstName, lastName)
    slot = validSlot(slot)
    local lic = license(src)
    if not slot or not lic then return false, 'Invalid slot' end
    if not validNamePart(firstName) or not validNamePart(lastName) then
        return false, ('Names must be %d-%d letters'):format(Config.nameMinLength, Config.nameMaxLength)
    end

    local identifier = charIdentifier(lic, slot)
    local existing = PostgreSQL.single.await('SELECT identifier FROM players WHERE identifier = $1', { identifier })
    if existing then return false, 'That slot is taken' end

    local name = ('%s %s'):format(firstName, lastName)
    return exports['hg-framework-core']:LoadCharacter(src, identifier, name)
end)

lib.callback.register('hg-multicharacter:deleteCharacter', function(src, slot)
    slot = validSlot(slot)
    local lic = license(src)
    if not slot or not lic then return false, 'Invalid slot' end
    if exports['hg-framework-core']:GetPlayer(src) then
        return false, 'Switch to the selection screen first'
    end

    local identifier = charIdentifier(lic, slot)
    local row = PostgreSQL.single.await('SELECT identifier FROM players WHERE identifier = $1', { identifier })
    if not row then return false, 'That slot is empty' end

    PostgreSQL.update.await('DELETE FROM players WHERE identifier = $1', { identifier })
    for _, spec in ipairs({
        { table = 'inventories', column = 'identifier' },
        { table = 'apartments', column = 'owner' },
        { table = 'weed_plants', column = 'owner' },
    }) do
        pcall(function()
            PostgreSQL.update.await(
                ('DELETE FROM %s WHERE %s = $1'):format(spec.table, spec.column), { identifier })
        end)
    end
    return true, 'Character deleted'
end)

-- Save and return to the selection screen.
RegisterCommand(Config.switchCommand, function(src)
    if src == 0 then return end
    if exports['hg-framework-core']:UnloadPlayer(src) then
        TriggerClientEvent('hg-multicharacter:client:openSelection', src)
    end
end, false)
