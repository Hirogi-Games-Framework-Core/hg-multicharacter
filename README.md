# hg-multicharacter

Multi-character system for `hg-framework-core`: up to 4 characters per player, each with its own money, job, inventory, apartment, and position.

## Setup

```
ensure hg-lib
ensure hgpostgresql
ensure hg-framework-core
ensure hg-multicharacter
```

When this resource is running, the framework's auto-load is suspended and joining players land on the **character selection screen** (scenic camera over LSIA):

- **LEFT / RIGHT** — cycle slots
- **E** — play the selected character, or create one on an empty slot (first/last name, letters only)
- **X twice** — delete the selected character (also removes their inventory, apartment, and weed plants)
- `/charswitch` in game — save and return to selection

## How characters work

A character is a row in the framework's existing `players` table with identifier `license#slot` (e.g. `license:abc123#2`). Everything already keyed on the framework identifier — hg-inventory, hg-apartments, hg-weed — works per-character automatically, no changes needed.

**Legacy migration**: a character created before multicharacter (bare-license identifier) is migrated to slot 1 on first login, carried across `players`, `inventories`, `apartments`, and `weed_plants`.

## Framework integration

`hg-framework-core` gained two server exports used here (safe for other resources too, but never wire them to raw client input):

```lua
exports['hg-framework-core']:LoadCharacter(src, identifier, displayName) -- load/create + spawn
exports['hg-framework-core']:UnloadPlayer(src)                           -- save + unload
```

Selection, creation, and deletion are all validated server-side (slot bounds, name rules, slot ownership derived from the caller's license — a client can never load someone else's identifier).
