Config = {}

-- Character slots per player (identifier = license .. '#' .. slot).
Config.maxCharacters = 4

-- Scenic camera shown behind the selection screen.
Config.camera = {
    coords = vec3(-1042.4, -2745.8, 30.0), -- LSIA overlook
    lookAt = vec3(-980.0, -2650.0, 15.0),
}

-- Name rules for new characters (letters only, per part).
Config.nameMinLength = 2
Config.nameMaxLength = 20

-- Command to save the current character and return to selection.
Config.switchCommand = 'charswitch'
