-- Kategorien und bekannte Gegenstände.
-- Erkennung in zwei Stufen (siehe Regeln.lua):
--   1. Feste Liste bekannter Classic-IDs. Greift auch, wenn Forever keine Unterklassen setzt.
--   2. Gegenstandsklasse und Unterklasse aus den Spieldaten (C_Item.GetItemInfoInstant).
-- Ob beides in Forever stimmt, zeigt /pigeon katalog. Die Listen sind mit Wowhead Forever abgeglichen
-- (6. Nov 2026). Neues Material aus Forever (Pyrit, Bauxit, Rosecap usw.) kommt über die Unterklasse.
local ADDON, ns = ...
local L = ns.L

ns.KLASSE = {
  VERBRAUCH = 0,
  BEHAELTER = 1,
  WAFFE = 2,
  EDELSTEIN = 3,
  RUESTUNG = 4,
  HANDELSWAREN = 7,
  REZEPT = 9,
  QUEST = 12,
  SONSTIGES = 15,
}
ns.QUALITAET_GRUEN = 2

-- Reihenfolge = Reihenfolge in der Oberfläche und im Brief
-- beispiel: Gegenstand, dessen Symbol in der Leiste vor der Kategorie steht (Friedensblume,
-- Kupfererz, Leinenstoff, leichtes Leder, seltsamer Staub, Eberfleisch), bild: festes Symbol
-- auchVerbrauch: Die feste Liste gilt auch für Verbrauchsgüter (Klasse 0), jedeKlasse: für jede Klasse.
-- Neue Kategorien kommen ans Ende, damit die alten in der Leiste an ihrem Platz bleiben.
ns.KATEGORIEN = {
  { schluessel = "kraeuter", name = L.CAT_HERBS, kurz = L.CAT_HERBS, unterklasse = 9, standard = true, beispiel = 2447,
    hilfe = L.CAT_HERBS_HELP },
  { schluessel = "bergbau", name = L.CAT_MINING, kurz = L.CAT_MINING, unterklasse = 7, standard = true, beispiel = 2770,
    hilfe = L.CAT_MINING_HELP },
  { schluessel = "stoff", name = L.CAT_CLOTH, kurz = L.CAT_CLOTH, unterklasse = 5, standard = false, beispiel = 2589,
    hilfe = L.CAT_CLOTH_HELP },
  { schluessel = "leder", name = L.CAT_LEATHER, kurz = L.CAT_LEATHER, unterklasse = 6, standard = false, beispiel = 2318,
    hilfe = L.CAT_LEATHER_HELP },
  { schluessel = "verzauberung", name = L.CAT_ENCHANTING, kurz = L.CAT_ENCHANTING, unterklasse = 12, standard = false, beispiel = 10940,
    hilfe = L.CAT_ENCHANTING_HELP },
  -- Handelswaren Unterklasse 8 (Fleisch, Kochen). Roher Fisch ist essbar und damit Verbrauchsgut,
  -- deshalb gilt für die Liste dieser Kategorie auch Klasse 0.
  { schluessel = "kochen", name = L.CAT_COOKING, kurz = L.CAT_COOKING, unterklasse = 8, standard = false, beispiel = 769,
    hilfe = L.CAT_COOKING_HELP, auchVerbrauch = true },
  { schluessel = "gruen", name = L.CAT_GREEN, kurz = L.CAT_GREEN_SHORT, standard = false, bild = "Interface\\Icons\\INV_Chest_Chain",
    hilfe = L.CAT_GREEN_HELP },
  -- Seit 1.2.0. Elementar: Handelswaren Unterklasse 10 (Elementarfeuer, Essenzen, Kerne).
  { schluessel = "elementar", name = L.CAT_ELEMENTAL, kurz = L.CAT_ELEMENTAL, unterklasse = 10, standard = false, beispiel = 7068,
    hilfe = L.CAT_ELEMENTAL_HELP },
  -- Verbrauchsgüter (Patrick, 22. Dez: „die ganzen Elixiere und Flask und sowas“): Tränke, Elixiere und
  -- Fläschchen über ihre Unterklasse (Regeln.lua), Waffenöle und Wetzsteine über die Liste. Essen,
  -- Verbände und Sprengstoff bleiben in der Tasche. Schriftrollen haben ihre eigene Kategorie.
  { schluessel = "verbrauch", name = L.CAT_CONSUMABLES, kurz = L.CAT_CONSUMABLES_SHORT, standard = false, beispiel = 13446,
    hilfe = L.CAT_CONSUMABLES_HELP, auchVerbrauch = true },
  -- Kisten und Aufträge von Forever (Patrick, 22. Dez: „diese ganzen Kisten sammeln sich so schnell an“,
  -- an den Bank-Char): Waylaid Crates, Sealed Crates, Sealed Writs und Craftsman's Writs. Nur über die
  -- Liste, ihre Klassen sind gemischt (Verbrauchsgut, Sonstiges).
  { schluessel = "kisten", name = L.CAT_CRATES, kurz = L.CAT_CRATES_SHORT, standard = false, beispiel = 248682,
    hilfe = L.CAT_CRATES_HELP, jedeKlasse = true },
  -- Rezepte (Klasse 9) für einen Beruf. Im Einzelbrief gehen alle an den gewählten Empfänger (1.2.0 nur
  -- die für seine Berufe; Patrick, 22. Dez: „Pattern wird nicht als Recipes erkannt“). Beim Verteilen
  -- auch "an den Char mit dem Beruf" (Verteilen.lua). Bücher (Unterklasse 0) bleiben.
  { schluessel = "rezepte", name = L.CAT_RECIPES, kurz = L.CAT_RECIPES, standard = false, beispiel = 13491,
    hilfe = L.CAT_RECIPES_HELP, nurBeruf = true },
  -- Schriftrollen (Patrick, 22. Dez: „Warum sind bei Potions auch Scrolls und Scrolls für Mages mit
  -- drinne?“). Das Spiel führt die Rollen, die nur Magier entziffern können (Scroll: THAW WORDS), in
  -- derselben Unterklasse wie Scroll of Intellect. Beide stehen deshalb hier und nicht bei Potions.
  { schluessel = "rollen", name = L.CAT_SCROLLS, kurz = L.CAT_SCROLLS, standard = false, beispiel = 955,
    hilfe = L.CAT_SCROLLS_HELP },
}

-- Unterklasse eines Rezepts -> Fertigkeitslinie des Berufs (wie GetProfessionInfo sie liefert)
ns.REZEPT_BERUF = {
  [1] = 165,   -- Lederverarbeitung
  [2] = 197,   -- Schneiderei
  [3] = 202,   -- Ingenieurskunst
  [4] = 164,   -- Schmiedekunst
  [5] = 185,   -- Kochkunst
  [6] = 171,   -- Alchemie
  [7] = 129,   -- Erste Hilfe
  [8] = 333,   -- Verzauberkunst
  [9] = 356,   -- Angeln
  [10] = 755,  -- Juwelierskunst
  [11] = 773,  -- Inschriftenkunde
}

ns.KATEGORIE = {}
for i, k in ipairs(ns.KATEGORIEN) do
  k.nr = i
  ns.KATEGORIE[k.schluessel] = k
end

-- Bekannte Classic-IDs je Kategorie
local LISTEN = {
  kraeuter = {
    765, 785, 2447, 2449, 2450, 2452, 2453, 3355, 3356, 3357, 3358, 3369, 3818, 3819, 3820, 3821,
    4625, 8831, 8836, 8838, 8839, 8845, 8846, 13463, 13464, 13465, 13466, 13467, 13468,
  },
  bergbau = {
    -- Erz
    2770, 2771, 2772, 2775, 2776, 3340, 3858, 4278, 5833, 7911, 10620, 11370,
    -- Stein
    2835, 2836, 2838, 7912, 12365,
    -- Barren
    2840, 2841, 2842, 3575, 3576, 3577, 3859, 3860, 6037, 11371, 12359, 12360, 12655,
    -- Edelsteine
    774, 818, 1206, 1210, 1529, 1705, 3864, 7909, 7910, 12361, 12363, 12364, 12799, 12800, 248819, 248820,
  },
  stoff = { 2589, 2592, 4306, 4338, 14047, 14256, 14342 },
  leder = { 783, 2318, 2319, 2934, 4232, 4234, 4235, 4304, 8169, 8170, 8171 },
  verzauberung = {
    10938, 10939, 10940, 10978, 10998, 11082, 11083, 11084, 11134, 11135, 11137, 11138, 11139,
    11174, 11175, 11176, 11177, 11178, 14343, 14344, 16202, 16203, 16204, 20725,
  },
  elementar = {
    7067, 7068, 7069, 7070, 7075, 7076, 7077, 7078, 7079, 7080, 7081, 7082, 7972, 10286, 12803, 12808,
  },
  -- Waffenöle und Wetzsteine. Geringes Zauber- und Manaöl führt Forever als Verzauberungsmaterial
  -- (Handelswaren, Unterklasse 12), die Liste geht vor (Patrick, 22. Dez: Zauberöl kam mit Enchanting).
  verbrauch = {
    2862, 2863, 2871, 7964, 12404, 18262, 23122, 211845,   -- Wetzsteine
    3239, 3240, 3241, 7965, 12643,                          -- Gewichtssteine
    3824, 3829,                                             -- Schatten- und Frostöl
    20744, 20745, 20746, 20747, 20748, 20749, 20750, 23123, -- Zauber- und Manaöle
  },
  kisten = {
    248549,   -- Waylaid Crate
  },
  kochen = {
    -- Fleisch, Eier, Krabben und Muscheln
    723, 729, 730, 731, 769, 1015, 1080, 1081, 1468, 2251, 2672, 2673, 2674, 2675, 2677, 2886, 2924,
    3173, 3404, 3667, 3685, 3712, 3730, 3731, 4655, 5465, 5467, 5469, 5470, 5471, 5503, 5504, 6889,
    7974, 12037, 12184, 12202, 12203, 12204, 12205, 12206, 12207, 12208, 20424,
    -- Roher Fisch
    4603, 6289, 6291, 6303, 6308, 6317, 6358, 6359, 6361, 6362, 6522, 8365, 13422, 13754, 13755, 13756, 13757,
    13758, 13759, 13760, 13889, 13893, 251524, 286152,
    -- Gewürze
    2678, 2692, 3713,
  },
}

-- Blöcke neuer Forever-Gegenstände (mit aux und Syndicator abgeglichen, 22. Dez 2026)
local BLOECKE = {
  -- Waylaid Crate: Apprentice Herbs bis Artisan Parts (248700 und 248701 gibt es im Spiel nicht,
  -- Artikelprüfung vom 22. Dez)
  { 248682, 248699, "kisten" },
  { 248702, 248713, "kisten" },
  { 248765, 248779, "kisten" },   -- Sealed Apprentice Crate bis Sealed Elite Crate
  { 262888, 262890, "kisten" },   -- Sealed Journeyman's, Expert's und Artisan's Writ
  { 264011, 264160, "kisten" },   -- Craftsman's Writ: ...
}

ns.BEKANNT = {}
for schluessel, ids in pairs(LISTEN) do
  for _, id in ipairs(ids) do ns.BEKANNT[id] = schluessel end
end
for _, b in ipairs(BLOECKE) do
  for id = b[1], b[2] do ns.BEKANNT[id] = b[3] end
end

-- Werkzeug, das nie mit einer Kategorie mitgeht, auch wenn das Spiel es als Material führt: die Ruten
-- der Verzauberer (Handelswaren, Unterklasse 12). Sonst schickt ein Verzauberer mit "Enchanting" seine
-- Rute weg. Wer sie verschicken will, legt sie mit Rechtsklick in den Brief.
ns.WERKZEUG = {}
for _, id in ipairs({ 6217, 6218, 6338, 6339, 11128, 11130, 11144, 11145, 16206, 16207 }) do ns.WERKZEUG[id] = true end

-- Beispiele für die Unterklassen der Verbrauchsgüter und ihre Kategorie: Trank, Elixier, Fläschchen,
-- Schriftrolle. Die Zahlen liefert das Spiel (Regeln.lua), so stimmen sie in jeder Fassung.
ns.VERBRAUCH_BEISPIELE = {
  { id = 13446, kategorie = "verbrauch" }, { id = 13452, kategorie = "verbrauch" },
  { id = 13510, kategorie = "verbrauch" }, { id = 955, kategorie = "rollen" },
}
