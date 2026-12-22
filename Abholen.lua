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

local function maxAnhaenge() return ATTACHMENTS_MAX_RECEIVE or 16 end

-- Kategorien zum Abholen, accountweit (ns.db.abholen.kategorien)
function A.Kategorien() return ns.db.abholen.kategorien end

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

-- Alle Anhänge im Posteingang mit Kategorie, in der Reihenfolge der Briefe.
-- Rückgabe: passende Anhänge (Kategorie angehakt, nicht ausgelassen), Menge je Kategorie (alle
-- Anhänge mit Kategorie, für die Zahlen an den Haken), Zahl der Briefe mit passenden Anhängen,
-- Zahl der Briefe mit Nachnahme.
function A.Anhaenge()
  local passend, menge, briefe, nachnahme = {}, {}, 0, 0
  if not (GetInboxNumItems and GetInboxItem) then return passend, menge, briefe, nachnahme end
  local an = A.Kategorien()
  for brief = 1, GetInboxNumItems() or 0 do
    if mitNachnahme(brief) then
      nachnahme = nachnahme + 1
    else
      local imBrief = false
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
          if z.kategorie then
            menge[z.kategorie] = (menge[z.kategorie] or 0) + z.anzahl
            local schluessel = A.Schluessel(z)
            if an[z.kategorie] and not A.ausgelassen[schluessel] and not A.liegtFest[schluessel] then
              table.insert(passend, z)
              imBrief = true
            end
          end
        end
      end
      if imBrief then briefe = briefe + 1 end
    end
  end
  return passend, menge, briefe, nachnahme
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
  self.laeuft = false
  local text = string.format(L.TAKE_DONE, ns.anhaenge(self.geholt))
  if grund then text = text .. " " .. grund end
  ns.Oberflaeche:Status(text, art or "erfolg")
  ns.Oberflaeche:Aktualisieren()
end

local function schritt()
  if not A.laeuft then return end
  if not posteingangOffen() then return A:Ende(L.TAKE_STOPPED, "hinweis") end
  if freiePlaetze() < 1 then return A:Ende(L.TAKE_BAGS_FULL, "hinweis") end
  local passend = A.Anhaenge()
  local z = passend[#passend]
  if not z then return A:Ende() end
  local schluessel = A.Schluessel(z)
  if schluessel == A.letzter then
    A.versuche = A.versuche + 1
    if A.versuche >= VERSUCHE then
      -- Das Spiel gibt ihn nicht her: liegen lassen, mit dem nächsten weiter
      A.liegtFest[schluessel] = true
      A.geholt = math.max(0, A.geholt - 1)
      A.letzter = nil
      return C_Timer.After(0, schritt)
    end
  else
    A.letzter, A.versuche = schluessel, 0
    A.geholt = A.geholt + 1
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
  if #A.Anhaenge() == 0 then return ns.Oberflaeche:Status(L.TAKE_NOTHING, "hinweis") end
  self.laeuft, self.geholt, self.letzter, self.versuche = true, 0, nil, 0
  ns.Oberflaeche:Status("", "hinweis")
  schritt()
end

-- Rechtsklick auf einen Anhang in der Vorschau: bei diesem Besuch liegen lassen
function A:Auslassen(z)
  self.ausgelassen[A.Schluessel(z)] = true
  ns.Oberflaeche:Aktualisieren()
end

-- Briefkasten zu: anhalten, Ausgelassenes vergessen
function A:BriefkastenZu()
  if self.laeuft then self:Ende(L.TAKE_STOPPED, "hinweis") end
  self.ausgelassen, self.liegtFest = {}, {}
end
