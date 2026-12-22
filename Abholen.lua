-- Abholen: holt Gegenstände nach Kategorie aus dem Posteingang. Kam als eigenes kleines Add-on
-- (Briefsieb, nur für Patrick) und ist seit 1.2.0 Teil von Pigeon Post (Patrick, 22. Dez: „Wäre
-- das etwas, was man in Pigeon Post mit rein integrieren sollte?“). Ein Vorteil: dieselben
-- Kategorien wie beim Senden, auch Consumables, Crates und Recipes.
--
-- Regeln:
--   - Ein Klick startet, ein zweiter hält an. Danach geht es Anhang für Anhang im Takt, so wie das
--     Spiel die Anhänge hergibt (TakeInboxItem). Gesendet wird dabei nichts.
--   - Briefe mit Nachnahme werden nie angefasst, Gold bleibt im Brief.
--   - Schluss bei vollen Taschen, geschlossenem Briefkasten oder wenn der Reiter Inbox weg ist.
--   - Gibt das Spiel denselben Anhang dreimal nicht her (einzigartig, Taschen), bleibt er liegen.
--   - Von hinten nach vorn: Leert sich ein Brief und verschwindet, bleiben die Nummern davor gleich.
--
-- Zwei Arten (ns.db.abholen.art):
--   - "kategorie": alles aus den angehakten Kategorien
--   - "menge" (seit 1.3.0, Wunsch eines Spielers, Patrick, 22. Dez: „300 Eier … möchte aber nur 40
--     nehmen“): eine Liste aller Gegenstände in der Post, je Zeile eine Stückzahl. Das Spiel gibt nur
--     ganze Stapel her, deshalb sucht A.Stapel die passenden aus und rundet notfalls auf.
local ADDON, ns = ...
local L = ns.L

local A = {}
ns.Abholen = A

local TAKT = 0.5     -- Sekunden zwischen zwei Anhängen (wie Briefsieb, im Spiel bewährt)
local VERSUCHE = 3   -- so oft derselbe Anhang, dann bleibt er liegen

A.laeuft = false
A.geholt = 0
A.ausgelassen = {}   -- Anhänge, die der Spieler bei diesem Besuch liegen lässt (Rechtsklick)
A.liegtFest = {}     -- Anhänge, die das Spiel nicht hergibt
A.wunsch = {}        -- itemID -> Stückzahl, die noch geholt werden soll, nur für diesen Besuch

local function maxAnhaenge() return ATTACHMENTS_MAX_RECEIVE or 16 end

-- Kategorien zum Abholen, accountweit (ns.db.abholen.kategorien)
function A.Kategorien() return ns.db.abholen.kategorien end

-- Nach Kategorie oder nach Gegenstand mit Menge, Pigeon Post merkt sich die Wahl
function A.Art() return ns.db.abholen.art == "menge" and "menge" or "kategorie" end

local function mitNachnahme(brief)
  if not GetInboxHeaderInfo then return false end
  local nachnahme = select(6, GetInboxHeaderInfo(brief))
  return type(nachnahme) == "number" and nachnahme > 0
end

-- Schlüssel eines Anhangs. Mit ID und Menge, damit ein anderer Anhang am selben Platz (nachdem ein
-- Brief verschwunden ist) nicht als derselbe gilt.
function A.Schluessel(z)
  return z.brief .. ":" .. z.anhang .. ":" .. z.itemID .. ":" .. z.anzahl
end

-- Alle Anhänge im Posteingang in der Reihenfolge der Briefe, ohne die Briefe mit Nachnahme.
-- Rückgabe: Anhänge, Zahl der Briefe mit Nachnahme.
local function allePost()
  local liste, nachnahme = {}, 0
  if not (GetInboxNumItems and GetInboxItem) then return liste, nachnahme end
  for brief = 1, GetInboxNumItems() or 0 do
    if mitNachnahme(brief) then
      nachnahme = nachnahme + 1
    else
      for anhang = 1, maxAnhaenge() do
        local name, itemID, icon, anzahl, qualitaet = GetInboxItem(brief, anhang)
        if itemID then
          local d = ns.Regeln.Daten(itemID)
          local z = {
            brief = brief, anhang = anhang, itemID = itemID, name = name or d.name, icon = icon or d.icon,
            anzahl = anzahl or 1, qualitaet = qualitaet or d.qualitaet, klasse = d.klasse, unterklasse = d.unterklasse,
            ausPost = true,
          }
          z.kategorie = ns.Regeln.Kategorie(itemID, { klasse = d.klasse, unterklasse = d.unterklasse, qualitaet = z.qualitaet })
          table.insert(liste, z)
        end
      end
    end
  end
  return liste, nachnahme
end

-- Nach Kategorie. Rückgabe: passende Anhänge (Kategorie angehakt, nicht ausgelassen), Menge je
-- Kategorie (alle Anhänge mit Kategorie, für die Zahlen an den Haken), Zahl der Briefe mit passenden
-- Anhängen, Zahl der Briefe mit Nachnahme.
function A.Anhaenge()
  local alle, nachnahme = allePost()
  local passend, menge, briefe, letzterBrief = {}, {}, 0, nil
  local an = A.Kategorien()
  for _, z in ipairs(alle) do
    if z.kategorie then
      menge[z.kategorie] = (menge[z.kategorie] or 0) + z.anzahl
      local schluessel = A.Schluessel(z)
      if an[z.kategorie] and not A.ausgelassen[schluessel] and not A.liegtFest[schluessel] then
        table.insert(passend, z)
        if z.brief ~= letzterBrief then briefe, letzterBrief = briefe + 1, z.brief end
      end
    end
  end
  return passend, menge, briefe, nachnahme
end

-- Welche Stapel ergeben die gewünschte Menge? Das Spiel gibt aus der Post nur ganze Stapel her. Also
-- genau die Menge, wenn sie aus den Stapeln zusammengeht, sonst die kleinste darüber, und davon die
-- Fassung mit den wenigsten Stapeln. Gerechnet wird von hinten: Bei gleich großen Stapeln kommen die
-- aus den ältesten Briefen zuerst, die laufen auch zuerst ab.
-- Rückgabe: Liste der Stapel, Summe.
local RECHNEN_MAX = 60000
function A.Stapel(stapel, wunsch)
  if wunsch <= 0 then return {}, 0 end
  local n, gesamt, groesster = #stapel, 0, 0
  for _, z in ipairs(stapel) do
    gesamt = gesamt + z.anzahl
    groesster = math.max(groesster, z.anzahl)
  end
  if gesamt <= wunsch then return stapel, gesamt end
  local wahl, summe = {}, 0
  local grenze = wunsch + groesster - 1
  if n * grenze > RECHNEN_MAX then
    -- Sehr viel Post: einfach von hinten, bis es reicht
    for i = n, 1, -1 do
      if summe >= wunsch then break end
      table.insert(wahl, stapel[i])
      summe = summe + stapel[i].anzahl
    end
    return wahl, summe
  end
  -- anzahl[s]: wenigste Stapel für die Summe s, dabei[i][s]: Stapel i gehört dazu
  local anzahl, dabei = { [0] = 0 }, {}
  for i = n, 1, -1 do
    local w = stapel[i].anzahl
    dabei[i] = {}
    for s = grenze, w, -1 do
      local davor = anzahl[s - w]
      if davor and (not anzahl[s] or davor + 1 < anzahl[s]) then
        anzahl[s] = davor + 1
        dabei[i][s] = true
      end
    end
  end
  local s = wunsch
  while not anzahl[s] do s = s + 1 end
  summe = s
  for i = 1, n do
    if dabei[i][s] then
      table.insert(wahl, stapel[i])
      s = s - stapel[i].anzahl
    end
  end
  return wahl, summe
end

-- Nach Gegenstand: alles, was in der Post liegt, je Gegenstand eine Zeile, nach Namen sortiert.
-- Jeder Eintrag: itemID, name, icon, qualitaet, menge (in der Post), stapel, wunsch (eingetippt),
-- nimmt (die Stapel dafür) und summe (was dabei herauskommt).
-- Rückgabe: Einträge, Zahl der Briefe mit Nachnahme.
function A.Vorrat()
  local alle, nachnahme = allePost()
  local nach, liste = {}, {}
  for _, z in ipairs(alle) do
    local v = nach[z.itemID]
    if not v then
      v = { itemID = z.itemID, name = z.name or "?", icon = z.icon, qualitaet = z.qualitaet, menge = 0, anhaenge = 0, erster = z, stapel = {} }
      nach[z.itemID] = v
      table.insert(liste, v)
    end
    v.menge = v.menge + z.anzahl
    v.anhaenge = v.anhaenge + 1
    if not A.liegtFest[A.Schluessel(z)] then table.insert(v.stapel, z) end
  end
  for _, v in ipairs(liste) do
    v.wunsch = math.min(A.wunsch[v.itemID] or 0, v.menge)
    v.nimmt, v.summe = A.Stapel(v.stapel, v.wunsch)
  end
  table.sort(liste, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.itemID < b.itemID
  end)
  return liste, nachnahme
end

-- Menge für einen Gegenstand eintragen, 0 oder nil nimmt ihn wieder heraus
function A:Wuenschen(itemID, menge)
  if self.laeuft then return end
  menge = math.floor(tonumber(menge) or 0)
  self.wunsch[itemID] = menge > 0 and menge or nil
end

-- Freie Plätze in allen Taschen (mit Reagenzientasche, falls Forever sie hat)
local function freiePlaetze()
  local frei = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
  if not frei then return 99 end
  local summe = 0
  for tasche = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
    summe = summe + (tonumber((frei(tasche))) or 0)
  end
  return summe
end

local function posteingangOffen()
  if not (MailFrame and MailFrame:IsShown()) then return false end
  return InboxFrame == nil or InboxFrame:IsVisible()
end

function A:Ende(grund, art)
  if not self.laeuft then return end
  self.laeuft, self.offen = false, nil
  local text = string.format(L.TAKE_DONE, ns.anhaenge(self.geholt))
  if grund then text = text .. " " .. grund end
  ns.Oberflaeche:Status(text, art or "erfolg")
  ns.Oberflaeche:Aktualisieren()
end

-- Der nächste Anhang, immer der hinterste von denen, die noch fehlen
local function naechster()
  if A.Art() == "kategorie" then
    local passend = A.Anhaenge()
    return passend[#passend]
  end
  local wahl
  for _, v in ipairs((A.Vorrat())) do
    for _, z in ipairs(v.nimmt) do
      if not wahl or z.brief > wahl.brief or (z.brief == wahl.brief and z.anhang > wahl.anhang) then wahl = z end
    end
  end
  return wahl
end

-- Liegt der zuletzt verlangte Anhang noch an seinem Platz?
local function nochDa(z)
  local _, itemID, _, anzahl = GetInboxItem(z.brief, z.anhang)
  return itemID == z.itemID and (anzahl or 1) == z.anzahl
end

-- Nach Kategorie zählen die Anhänge, nach Gegenstand die Stückzahl, so wie eingetippt
local function zaehlt(z) return A.Art() == "menge" and z.anzahl or 1 end

local function schritt()
  if not A.laeuft then return end
  if not posteingangOffen() then return A:Ende(L.TAKE_STOPPED, "hinweis") end
  if freiePlaetze() < 1 then return A:Ende(L.TAKE_BAGS_FULL, "hinweis") end
  local z = A.offen and nochDa(A.offen) and A.offen or naechster()
  if not z then return A:Ende() end
  if z == A.offen then
    A.versuche = A.versuche + 1
    if A.versuche >= VERSUCHE then
      -- Das Spiel gibt ihn nicht her: liegen lassen, mit dem nächsten weiter
      A.liegtFest[A.Schluessel(z)] = true
      A.geholt = math.max(0, A.geholt - zaehlt(z))
      if A.Art() == "menge" then A.wunsch[z.itemID] = A.wunschVorher end
      A.offen = nil
      return C_Timer.After(0, schritt)
    end
  else
    A.offen, A.versuche = z, 0
    A.geholt = A.geholt + zaehlt(z)
    if A.Art() == "menge" then
      -- Die Felder zählen herunter: Was geholt ist, holt der nächste Klick nicht noch einmal
      A.wunschVorher = A.wunsch[z.itemID]
      local rest = (A.wunschVorher or 0) - z.anzahl
      A.wunsch[z.itemID] = rest > 0 and rest or nil
    end
  end
  TakeInboxItem(z.brief, z.anhang)
  ns.Oberflaeche:Aktualisieren()
  C_Timer.After(TAKT, schritt)
end

-- Ein Klick auf den großen Knopf: anfangen oder anhalten
function A:Umschalten()
  if self.laeuft then return self:Ende(L.TAKE_STOPPED_BY_YOU, "hinweis") end
  if not (TakeInboxItem and C_Timer and C_Timer.After) then return ns.Oberflaeche:Status(L.ERR_TAKE_MISSING_API, "fehler") end
  if not (MailFrame and MailFrame:IsShown()) then return end
  -- Abholen geht beim Reiter Inbox. Der Klick auf den Knopf ist der Wunsch dazu.
  if InboxFrame and not InboxFrame:IsVisible() and MailFrameTab1 then MailFrameTab1:Click() end
  if not naechster() then return ns.Oberflaeche:Status(L.TAKE_NOTHING, "hinweis") end
  self.laeuft, self.geholt, self.offen, self.versuche = true, 0, nil, 0
  ns.Oberflaeche:Status("", "hinweis")
  schritt()
end

-- Rechtsklick auf einen Anhang in der Vorschau: bei diesem Besuch liegen lassen
function A:Auslassen(z)
  self.ausgelassen[A.Schluessel(z)] = true
  ns.Oberflaeche:Aktualisieren()
end

-- Briefkasten zu: anhalten, Ausgelassenes und eingetippte Mengen vergessen
function A:BriefkastenZu()
  if self.laeuft then self:Ende(L.TAKE_STOPPED, "hinweis") end
  self.ausgelassen, self.liegtFest, self.wunsch = {}, {}, {}
end
