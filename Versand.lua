-- Versand: legt Gegenstände in den Brief und sendet ihn. Ein Klick, höchstens ein Brief.
-- Zustände: bereit -> packen -> senden -> bereit
-- Sicherungen vor dem Packen und noch einmal direkt vor dem Senden:
--   Briefkasten offen, nicht im Kampf, Empfänger aus dem Register, kein Gold und keine
--   Nachnahme im Postfenster des Spiels, Anhänge genau wie in der Vorschau.
-- Was der Spieler selbst angehängt hat (Rechtsklick in der Tasche beim Reiter "Send Mail"), gehört
-- zum nächsten Brief, wenn er an einen Char geht (nicht beim Verteilen).
-- Ist der Brief voll, merkt sich Pigeon Post jeden weiteren Rechtsklick für die Folgebriefe (folge).
-- Auch dann gilt: ein Klick auf den Knopf, ein Brief.
-- Gold (Patrick, 13. Nov, neue Regel 1): nur der Betrag, den der Spieler in Pigeon Post eingetippt
-- und in der Rückfrage bestätigt hat, nur an Chars aus dem Register, mit diesem einen Brief.
-- SetSendMailMoney steht nur hier, direkt vor SendMail. SetSendMailCOD wird nie aufgerufen.
local ADDON, ns = ...
local L = ns.L

local Versand = {
  zustand = "bereit",
  folge = {},   -- für die Folgebriefe angeklickt: Regeln.Platz, in der Reihenfolge der Klicks
}
ns.Versand = Versand

local PRUEF_TAKT = 0.2      -- Sekunden zwischen zwei Prüfungen der Anhänge
local PRUEF_VERSUCHE = 15   -- danach Abbruch
local SENDE_WARTEZEIT = 15  -- Sekunden bis zur Antwort des Servers
local PORTO = 30            -- Kupfer je Anhang, nur für die Vorabprüfung

local function status(text, art)
  if ns.Oberflaeche then ns.Oberflaeche:Status(text, art) end
end

local function aktualisieren()
  if ns.Oberflaeche then ns.Oberflaeche:Aktualisieren() end
end

local function protokoll(empfaenger, brief, ergebnis, fehler)
  local inhalt = {}
  for _, g in ipairs(brief) do
    table.insert(inhalt, { id = g.itemID, name = g.name, anzahl = g.anzahl })
  end
  local eintrag = {
    zeit = ns.jetzt(), von = ns.Register:Anzeigename(ns.db.chars[UnitGUID("player")]),
    an = ns.Register:Anzeigename(empfaenger), adresse = ns.Register:Adresse(empfaenger),
    ergebnis = ergebnis, inhalt = inhalt, fehler = fehler,
  }
  table.insert(ns.db.protokoll, eintrag)
  while #ns.db.protokoll > 200 do table.remove(ns.db.protokoll, 1) end
  return eintrag
end

-- Betreff: "Pigeon Post: Herbs, Mining", mit Gold ", Gold", nur Gold "Pigeon Post: Gold".
-- Das Betreff-Feld des Spiels fasst 64 Zeichen.
local BETREFF_MAX = 64
local function betreff(brief, gold)
  if #brief == 0 and (gold or 0) > 0 then return L.SUBJECT_GOLD end
  local namen, gesehen = {}, {}
  for _, g in ipairs(brief) do
    local name = g.kategorie and ns.KATEGORIE[g.kategorie].kurz or L.SUBJECT_ITEMS
    if not gesehen[name] then
      gesehen[name] = true
      table.insert(namen, name)
    end
  end
  if (gold or 0) > 0 then table.insert(namen, L.SUBJECT_GOLD_PART) end
  local text = L.SUBJECT_PREFIX .. table.concat(namen, ", ")
  if #text > BETREFF_MAX then text = string.sub(text, 1, BETREFF_MAX) end
  return text
end

-- Steht irgendwo Gold oder Nachnahme im Postfenster? Nur lesen, nie setzen.
-- Kann das Spiel es gar nicht sagen, gilt das als "ja": lieber kein Brief als ein Brief mit Gold.
local function goldImBrief()
  local betrag, gelesen = 0, false
  if GetSendMailMoney then betrag = betrag + (GetSendMailMoney() or 0) gelesen = true end
  if GetSendMailCOD then betrag = betrag + (GetSendMailCOD() or 0) end
  if MoneyInputFrame_GetCopper and SendMailMoney then
    local ok, kupfer = pcall(MoneyInputFrame_GetCopper, SendMailMoney)
    if ok then betrag = betrag + (kupfer or 0) gelesen = true end
  end
  return betrag > 0 or not gelesen
end

-- Aktuelle Anhänge im Postfenster: Platz -> { itemID, anzahl }, dazu die Anzahl
local function anhaenge()
  local t, n = {}, 0
  for i = 1, ns.Regeln.MaxAnhaenge() do
    local name, itemID, _, anzahl = GetSendMailItem(i)
    if name or itemID then
      t[i] = { itemID = itemID, anzahl = anzahl or 1 }
      n = n + 1
    end
  end
  return t, n
end

-- Stimmen die Anhänge genau mit dem Brief überein? Jeder Gegenstand liegt auf seinem Platz:
-- g.anhang (vom Spieler angehängt) oder g.ziel (von Pigeon Post angehängt).
local function anhaengePassen(brief)
  local da, n = anhaenge()
  if n ~= #brief then return false end
  for _, g in ipairs(brief) do
    local d = da[g.anhang or g.ziel]
    if not d or d.itemID ~= g.itemID or d.anzahl ~= g.anzahl then return false end
  end
  return true
end

function Versand:Beschaeftigt()
  return self.zustand ~= "bereit"
end

-- Gegenstände im Postfenster, die der Spieler selbst angehängt hat. Sie stehen in keiner Tasche
-- der Auswahl (das Spiel sperrt ihren Platz), die Daten kommen aus dem Postfenster.
function Versand:EigeneAnhaenge()
  local liste = {}
  if self.zustand ~= "bereit" then return liste end
  for i = 1, ns.Regeln.MaxAnhaenge() do
    local name, itemID, icon, anzahl, qualitaet = GetSendMailItem(i)
    if name or itemID then
      local d = itemID and ns.Regeln.Daten(itemID) or {}
      table.insert(liste, {
        eigen = true, anhang = i, itemID = itemID, name = name or d.name, icon = icon or d.icon,
        anzahl = anzahl or 1, qualitaet = qualitaet or d.qualitaet,
        kategorie = (ns.Regeln.Kategorie(itemID, d)),
      })
    end
  end
  return liste
end

-- Folgebriefe (Patrick, 22. Dez: „Ich möchte aber weiter rechtsklicken, also wenn ich über 12 Items bin,
-- dass die dann auch in der Folgemail hinzugefügt werden“). Das Spiel hängt höchstens 12 Gegenstände an.
-- Ist der Brief voll, bleibt der angeklickte Gegenstand in der Tasche und steht auf dieser Liste.
-- Rückgabe: der Gegenstand und die Nummer des Briefs, in dem er mitgeht, sonst nil
function Versand:Vormerken(tasche, platz)
  local max = ns.Regeln.MaxAnhaenge()
  local _, voll = anhaenge()
  if voll < max then return nil end
  for _, g in ipairs(ns.Regeln.Taschen()) do
    if g.tasche == tasche and g.platz == platz then
      -- Gesperrt: hängt schon im Brief. Gebunden: dazu meldet sich das Spiel selbst.
      if g.gesperrt or g.gebunden then return nil end
      local schluessel = ns.Regeln.Platz(g)
      local nr
      for i, s in ipairs(self.folge) do if s == schluessel then nr = i end end
      if not nr and not ns.db.nie[g.itemID] then
        table.insert(self.folge, schluessel)
        nr = #self.folge
      end
      return g, nr and math.ceil((voll + nr) / max)
    end
  end
end

function Versand:VormerkungLoeschen(schluessel)
  for i = #self.folge, 1, -1 do
    if self.folge[i] == schluessel then table.remove(self.folge, i) end
  end
end

-- Verschickte und weggeräumte Gegenstände von der Liste nehmen. Sonst ginge später mit, was zufällig auf
-- demselben Taschenplatz landet (zum Beispiel beim Abholen).
ns.Ereignis("BAG_UPDATE_DELAYED", function()
  if #Versand.folge == 0 then return end
  local da = {}
  for _, g in ipairs(ns.Regeln.Taschen()) do da[ns.Regeln.Platz(g)] = true end
  for i = #Versand.folge, 1, -1 do
    if not da[Versand.folge[i]] then table.remove(Versand.folge, i) end
  end
end)

-- Nimmt wieder heraus, was Pigeon Post in diesen Brief gelegt hat. Eigene Anhänge des Spielers bleiben.
function Versand:AnhaengeLeeren()
  for _, g in ipairs(self.brief or {}) do
    if g.ziel and GetSendMailItem(g.ziel) then ClickSendMailItemButton(g.ziel, true) end
  end
end

function Versand:Pruefen(empfaenger)
  if InCombatLockdown and InCombatLockdown() then return false, L.ERR_COMBAT end
  if not (MailFrame and MailFrame:IsShown()) then return false, L.ERR_MAILBOX_CLOSED end
  if not empfaenger or not ns.Register:IstEmpfaenger(empfaenger.guid) then return false, L.ERR_RECIPIENT end
  if goldImBrief() then return false, L.ERR_GOLD end
  return true
end

-- Der Knopf in der Leiste.
-- quelle: die Regel des Empfängers (Einzelbrief) oder eine Funktion, die den Brief frisch aus den
-- Taschen rechnet (Verteilen). ausgelassen: Gegenstände, die der Spieler aus diesem Brief genommen hat.
-- vorschau: der Brief, den die Leiste gerade zeigt. Weicht der echte Brief davon ab, wird nichts
-- gepackt: Der Spieler soll nur senden, was er gesehen hat.
function Versand:Klick(empfaenger, quelle, ausgelassen, vorschau, gold)
  if self.zustand ~= "bereit" then return end
  gold = math.floor(tonumber(gold) or 0)
  -- Gold nur im Einzelbrief, nie beim Verteilen
  if gold > 0 and type(quelle) ~= "table" then return status(L.ERR_GOLD_SPLIT, "fehler") end

  local ok, grund = self:Pruefen(empfaenger)
  if not ok then return status(grund, "fehler") end

  local eigene = self:EigeneAnhaenge()
  local brief
  if type(quelle) == "function" then
    -- Der Plan beim Verteilen kommt aus den Taschen und hat keinen Platz für Eigenes
    if #eigene > 0 then return status(L.ERR_ALREADY_ATTACHED, "fehler") end
    brief = quelle()
  elseif type(quelle) == "table" then
    brief = ns.Regeln.NaechsterBrief(quelle, ausgelassen, eigene, self.folge)
  else
    brief = {}
  end
  if vorschau and not ns.Regeln.GleicherBrief(brief, vorschau) then
    status(L.ERR_PREVIEW_CHANGED, "hinweis")
    return aktualisieren()
  end
  if #brief == 0 and gold <= 0 then return status(L.ERR_NOTHING, "hinweis") end
  -- "Never send" gilt immer, auch für das, was der Spieler selbst angehängt hat
  for _, g in ipairs(eigene) do
    if ns.db.nie[g.itemID] then return status(string.format(L.ERR_NEVER_ATTACHED, g.name or g.itemID), "fehler") end
  end
  if GetMoney() < math.max(1, #brief) * PORTO + gold then
    return status(gold > 0 and L.ERR_GOLD_MONEY or L.ERR_POSTAGE, "fehler")
  end

  self.gold = gold
  self:Packen(empfaenger, brief)
end

function Versand:Packen(empfaenger, brief)
  -- Postfenster auf den Reiter "Send Mail" umschalten
  if SendMailFrame and not SendMailFrame:IsShown() and MailFrameTab2 then MailFrameTab2:Click() end
  if not (SendMailFrame and SendMailFrame:IsShown()) then return status(L.ERR_SEND_TAB, "fehler") end

  self.empfaenger, self.brief = empfaenger, brief
  self.adresse = ns.Register:Adresse(empfaenger)
  self.serverFehler = nil
  self.zustand = "packen"
  aktualisieren()

  ClearCursor()
  -- Eigene Anhänge bleiben, wo sie sind. Alles andere kommt auf die freien Plätze.
  local da = anhaenge()
  local platz = 0
  for _, g in ipairs(brief) do
    if not g.anhang then
      local info = C_Container.GetContainerItemInfo(g.tasche, g.platz)
      if not info or info.itemID ~= g.itemID or (info.stackCount or 1) ~= g.anzahl or info.isLocked then
        return self:Abbrechen(L.ERR_BAGS_CHANGED)
      end
      repeat platz = platz + 1 until not da[platz]
      C_Container.PickupContainerItem(g.tasche, g.platz)
      ClickSendMailItemButton(platz)
      g.ziel = platz
      if CursorHasItem and CursorHasItem() then
        ClearCursor()
        return self:Abbrechen(L.ERR_ATTACH)
      end
    end
  end

  -- Empfänger auch im Postfenster anzeigen. Ändert ihn dort jemand, bricht Pigeon Post ab.
  if SendMailNameEditBox then SendMailNameEditBox:SetText(self.adresse) end

  self.versuche = 0
  self:AnhaengePruefen()
end

-- Wartet, bis die Anhänge im Postfenster angekommen sind, und vergleicht sie mit der Vorschau
function Versand:AnhaengePruefen()
  if self.zustand ~= "packen" then return end
  if anhaengePassen(self.brief) then return self:Senden() end
  self.versuche = self.versuche + 1
  if self.versuche >= PRUEF_VERSUCHE then return self:Abbrechen(L.ERR_MISMATCH) end
  C_Timer.After(PRUEF_TAKT, function() Versand:AnhaengePruefen() end)
end

function Versand:Senden()
  if self.zustand ~= "packen" then return end
  local ok, grund = self:Pruefen(self.empfaenger)
  if not ok then return self:Abbrechen(grund) end
  if not anhaengePassen(self.brief) then return self:Abbrechen(L.ERR_CHANGED) end
  if GetSendMailPrice and GetSendMailPrice() > GetMoney() then return self:Abbrechen(L.ERR_POSTAGE) end

  -- Adresse noch einmal frisch aus dem Register, nie aus dem Postfenster
  self.adresse = ns.Register:Adresse(self.empfaenger)
  if not self.adresse then return self:Abbrechen(L.ERR_RECIPIENT) end

  -- Gold: genau der bestätigte Betrag, gesetzt direkt vor dem Senden. Nimmt das Spiel ihn nicht an,
  -- geht nichts raus.
  local gold = self.gold or 0
  if gold > 0 then
    local preis = GetSendMailPrice and GetSendMailPrice() or PORTO
    if GetMoney() < gold + preis then return self:Abbrechen(L.ERR_GOLD_MONEY) end
    local ok, gesetzt = pcall(SetSendMailMoney, gold)
    if not ok or gesetzt == false or (GetSendMailMoney and GetSendMailMoney() ~= gold) then
      pcall(SetSendMailMoney, 0)
      return self:Abbrechen(L.ERR_GOLD_SET)
    end
  end

  self.zustand = "senden"
  self.sendeNr = (self.sendeNr or 0) + 1
  local nr = self.sendeNr
  SendMail(self.adresse, betreff(self.brief, gold), "")
  status(string.format(L.MSG_SENDING, self.adresse), "hinweis")
  aktualisieren()

  C_Timer.After(SENDE_WARTEZEIT, function()
    if Versand.zustand == "senden" and Versand.sendeNr == nr then
      -- Kommt die Bestätigung später doch noch, wird der Eintrag nachgetragen
      Versand.unklar = { eintrag = protokoll(Versand.empfaenger, Versand.brief, "unklar"), zeit = time(),
        anzahl = #Versand.brief, adresse = Versand.adresse }
      Versand:Fertig(L.ERR_NO_ANSWER, "fehler")
    end
  end)
end

-- Abbruch vor dem Senden: Anhänge zurück in die Taschen
function Versand:Abbrechen(grund)
  if self.zustand == "packen" then self:AnhaengeLeeren() end
  self:Fertig(grund, "fehler")
end

function Versand:Fertig(text, art)
  self.zustand = "bereit"
  self.brief = nil
  self.gold = nil
  status(text, art)
  aktualisieren()
end

-- Briefkasten zu. MAIL_CLOSED kommt in Forever nicht (Beta, 13. Okt), deshalb ruft die Leiste
-- das auch aus ihrem OnHide auf. Das Spiel legt Anhänge beim Schließen selbst zurück.
function Versand:BriefkastenZu()
  if self.zustand == "bereit" then return end
  if self.zustand == "senden" then
    -- Der Brief ist schon unterwegs. Die Antwort des Servers kommt trotzdem.
    return
  end
  self:Fertig(L.MSG_CLOSED, "hinweis")
end

ns.Ereignis("MAIL_SEND_SUCCESS", function()
  if Versand.zustand == "bereit" and Versand.unklar and time() - Versand.unklar.zeit < 120 then
    local u = Versand.unklar
    Versand.unklar = nil
    u.eintrag.ergebnis = "gesendet"
    local text = string.format(L.MSG_SENT, ns.anhaenge(u.anzahl), u.adresse or "?")
    ns.melde(text)
    return Versand:Fertig(text, "erfolg")
  end
  if Versand.zustand ~= "senden" then return end
  local gold = Versand.gold or 0
  local was = ns.anhaenge(#Versand.brief)
  if gold > 0 then
    was = #Versand.brief > 0 and string.format(L.ITEMS_AND_GOLD, was, ns.geld(gold)) or ns.geld(gold)
  end
  local text = string.format(L.MSG_SENT, was, Versand.adresse or ns.Register:Anzeigename(Versand.empfaenger))
  local eintrag = protokoll(Versand.empfaenger, Versand.brief, "gesendet")
  if gold > 0 then eintrag.gold = gold end
  ns.melde(text)
  Versand:Fertig(text, "erfolg")
  if gold > 0 and ns.Oberflaeche then ns.Oberflaeche:GoldGesendet() end
end)

-- Fehlermeldung des Servers merken (z. B. unbekannter Empfänger), damit sie im Protokoll steht.
-- Nur Meldungen zur Post, nicht "Nicht genug Wut" oder Ähnliches, das zufällig gleichzeitig kommt.
local POSTFEHLER
local function postFehler(nachricht)
  if not POSTFEHLER then
    POSTFEHLER = {}
    for name, wert in pairs(_G) do
      if type(name) == "string" and type(wert) == "string" and string.sub(name, 1, 9) == "ERR_MAIL_" then
        POSTFEHLER[wert] = true
      end
    end
    if ERR_NOT_ENOUGH_MONEY then POSTFEHLER[ERR_NOT_ENOUGH_MONEY] = true end
  end
  -- Ohne bekannte Texte (alter Client) lieber alles nehmen als nichts
  return next(POSTFEHLER) == nil or POSTFEHLER[nachricht] == true
end

ns.Ereignis("UI_ERROR_MESSAGE", function(_, nachricht)
  if Versand.zustand == "senden" and type(nachricht) == "string" and postFehler(nachricht) then
    Versand.serverFehler = nachricht
  end
end)

ns.Ereignis("MAIL_FAILED", function()
  if Versand.zustand ~= "senden" then return end
  local fehler = Versand.serverFehler
  protokoll(Versand.empfaenger, Versand.brief, "fehlgeschlagen", fehler)
  Versand:AnhaengeLeeren()
  -- Gesetztes Gold zurücknehmen, damit es nicht im Postfenster stehen bleibt
  if (Versand.gold or 0) > 0 and SetSendMailMoney then pcall(SetSendMailMoney, 0) end
  Versand:Fertig(fehler and (L.ERR_FAILED .. " (" .. fehler .. ")") or L.ERR_FAILED, "fehler")
end)

ns.Ereignis("MAIL_CLOSED", function() Versand:BriefkastenZu() end)

-- Neuere Clients melden das Schließen über den Interaktions-Manager (Typ 17 = Briefkasten)
ns.Ereignis("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(typ)
  local briefkasten = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo or 17
  if typ == briefkasten then Versand:BriefkastenZu() end
end)

-- Wer den Empfänger im Postfenster ändert, während Pigeon Post packt, bricht den Brief ab.
-- Ein leeres Feld zählt nicht: Das Spiel leert es selbst, nachdem ein Brief verschickt wurde,
-- und an "niemand" kann nichts gehen.
-- Dazu: Schließt der Briefkasten, während die Leiste eingeklappt ist, bekommt sie kein OnHide.
-- Deshalb auch das Verstecken des Postfensters selbst beobachten.
function Versand:NamensfeldBeobachten()
  if self.beobachtet then return end
  self.beobachtet = true
  if SendMailNameEditBox and SendMailNameEditBox.HookScript then
    SendMailNameEditBox:HookScript("OnTextChanged", function(feld)
      local text = feld:GetText()
      if Versand.zustand == "packen" and Versand.adresse
         and text and text ~= "" and text ~= Versand.adresse then
        Versand:Abbrechen(L.ERR_NAME_CHANGED)
      end
    end)
  end
  if MailFrame and MailFrame.HookScript then
    MailFrame:HookScript("OnHide", function() Versand:BriefkastenZu() end)
  end
end
