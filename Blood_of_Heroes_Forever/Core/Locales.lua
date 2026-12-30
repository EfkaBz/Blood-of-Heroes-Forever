-- Blood of Heroes (Forever): texts. English strings are the keys; French on a frFR client.
local _, ns = ...

ns.LANG = GetLocale()
function ns.FontPath() return STANDARD_TEXT_FONT end

local FR = {
  ["%d spawn points here"] = "%d points d'apparition ici",
  ["%d yd"] = "%d m",
  ["%s: %d spots, %d yards per lap"] = "%s : %d points, %d m par tour",
  ["A spot counts as checked once you get this close to it."] = "Un point est considéré comme vérifié dès que vous vous en approchez à cette distance.",
  ["Background opacity (%)"] = "Opacité du fond (%)",
  ["Best spots"] = "Meilleurs points",
  ["Border opacity (%)"] = "Opacité de la bordure (%)",
  ["Both Plaguelands in one loop"] = "Les deux Maleterres en une seule boucle",
  ["Both Plaguelands"] = "Les deux Maleterres",
  ["Both zones"] = "Les deux zones",
  ["Check radius (yards)"] = "Rayon de vérification (mètres)",
  ["Checked - back in %d:%02d"] = "Vérifié - de nouveau actif dans %d:%02d",
  ["Checked spots are greyed out and skipped by the loop for this long."] = "Les points vérifiés sont grisés et ignorés par la boucle pendant cette durée.",
  ["Checked spots skipped for (minutes)"] = "Points vérifiés ignorés pendant (minutes)",
  ["Click: go there next"] = "Clic : en faire le prochain point",
  ["Current zone"] = "Zone actuelle",
  ["Default"] = "Par défaut",
  ["Display"] = "Affichage",
  ["East"] = "Est",
  ["Left-click: open the window"] = "Clic gauche : ouvrir la fenêtre",
  ["Loop"] = "Boucle",
  ["Looted here: %d"] = "Ramassés ici : %d",
  ["Looted: %d   %.1f/h   %s"] = "Ramassés : %d   %.1f/h   %s",
  ["Mark this spot as checked and go to the next one"] = "Marquer ce point comme vérifié et passer au suivant",
  ["Minimap icon size"] = "Taille sur la minicarte",
  ["Minimap button"] = "Bouton de la minicarte",
  ["Navigation arrow window"] = "Fenêtre de la flèche de navigation",
  ["Navigation window. With both at 0, only its content stays visible (texts, icon, arrow, buttons)."] = "Fenêtre de navigation. Avec les deux à 0, seul son contenu reste visible (textes, icône, flèche, boutons).",
  ["Nearest"] = "Plus proche",
  ["Next spot"] = "Prochain point",
  ["No Blood of Heroes looted yet."] = "Rien de ramassé pour l'instant.",
  ["Open the window"] = "Ouvrir la fenêtre",
  ["Reset checked spots"] = "Réinitialiser les points vérifiés",
  ["Reset"] = "Réinitialiser",
  ["Restart the loop from the nearest spot"] = "Reprendre la boucle depuis le point le plus proche",
  ["Reverse"] = "Inverser",
  ["Right-click: mark as checked"] = "Clic droit : marquer comme vérifié",
  ["Right-click: mark as not checked"] = "Clic droit : marquer comme non vérifié",
  ["Right-click: start the route"] = "Clic droit : lancer l'itinéraire",
  ["Right-click: stop the route"] = "Clic droit : arrêter l'itinéraire",
  ["Route lines on the world map"] = "Tracé de l'itinéraire sur la carte du monde",
  ["Route on the minimap"] = "Itinéraire sur la minicarte",
  ["Route on"] = "Itinéraire actif",
  ["Route unavailable: this client has no world position API."] = "Itinéraire indisponible : ce client ne fournit pas la position dans le monde.",
  ["Route"] = "Itinéraire",
  ["Session: |cffffa040%d|r looted   %.1f/h   %s"] = "Session : |cffffa040%d|r ramassés   %.1f/h   %s",
  ["Skip"] = "Passer",
  ["Sounds"] = "Sons",
  ["Spawn icons on the minimap"] = "Icônes d'apparition sur la minicarte",
  ["Spawn icons on the world map"] = "Icônes d'apparition sur la carte du monde",
  ["Spot %d/%d"] = "Point %d/%d",
  ["Spots checked this session: |cffffa040%d|r"] = "Points vérifiés cette session : |cffffa040%d|r",
  ["Start the route"] = "Lancer l'itinéraire",
  ["Statistics"] = "Statistiques",
  ["Stop the route"] = "Arrêter l'itinéraire",
  ["The Plaguelands you are in"] = "Les Maleterres où vous êtes",
  ["The interface will be reloaded to apply the theme."] = "L'interface va être rechargée pour appliquer le thème.",
  ["Theme"] = "Thème",
  ["Language"] = "Langue",
  ["Auto"] = "Auto",
  ["Auto (game language)"] = "Auto (langue du jeu)",
  ["The interface will be reloaded to apply the language."] = "L'interface va être rechargée pour appliquer la langue.",
  ["Total looted: |cffffa040%d|r   (%s %d, %s %d)"] = "Total ramassé : |cffffa040%d|r   (%s %d, %s %d)",
  ["Walk the loop the other way round"] = "Parcourir la boucle dans l'autre sens",
  ["West"] = "Ouest",
  ["World map icon size"] = "Taille sur la carte",
  ["far away"] = "loin",
  ["game interface"] = "interface du jeu",
  ["icon size = %d"] = "taille des icônes = %d",
  ["lap %d"] = "tour %d",
  ["open the window"] = "ouvrir la fenêtre",
  ["All settings are in the addon window. You can also open it with /boh."] = "Tous les réglages sont dans la fenêtre de l'addon. Vous pouvez aussi l'ouvrir avec /boh.",
  ["a new version is available on CurseForge (v%s, you have v%s)."] = "une nouvelle version est disponible sur CurseForge (v%s, vous avez la v%s).",
  ["version %s - new version alert: %s"] = "version %s - alerte de nouvelle version : %s",
  ["|cff00ff00on|r"] = "|cff00ff00activée|r",
  ["|cffff5555off|r"] = "|cffff5555désactivée|r",
  ["new version alert"] = "alerte de nouvelle version",
  ["route started: %d spots, %d yards per lap."] = "itinéraire lancé : %d points, %d m par tour.",
}

-- zone names, used when the chosen language differs from the client's (C_Map gives the client's)
local ZONES = {
  enUS = { [1420] = "Tirisfal Glades", [1422] = "Western Plaguelands", [1423] = "Eastern Plaguelands" },
  frFR = { [1420] = "Clairières de Tirisfal", [1422] = "Maleterres de l'Ouest", [1423] = "Maleterres de l'Est" },
}
function ns.LocalZoneName(mapID)
  if ns.LANG ~= GetLocale() and ZONES[ns.LANG] then return ZONES[ns.LANG][mapID] end
end

local active = GetLocale() == "frFR" and FR or {}
ns.L = setmetatable({}, { __index = function(_, k) return active[k] or k end })

-- language chosen in the window: "auto" (the game's), "enUS" or "frFR"; set before any text is built
function ns.SetLanguage(choice)
  local lang = (choice == "enUS" or choice == "frFR") and choice or GetLocale()
  ns.LANG = lang
  active = lang == "frFR" and FR or {}
end
