-- Oberfläche: Leiste rechts neben dem Postfenster.
-- Oben zwei Richtungen: "Send" (Post verschicken) und "Collect" (Post abholen, Abholen.lua).
-- Unter Send zwei Arten: "One character" (ein Empfänger, Kategorien zum Anhaken) und "Distribute"
-- (ein Profil verteilt auf mehrere Chars, siehe Verteilen.lua). In beiden gilt: ein Klick, ein Brief.
local ADDON, ns = ...
local L, S = ns.L, ns.Stil
local F, rgba = S.F, S.rgba

local O = {}
ns.Oberflaeche = O

-- Platz für die Sende-Arten unter den beiden großen Umschaltern (seit 1.2.0)
local ARTZEILE = 32
-- Die Kategorien stehen in zwei Spalten. Seit 1.2.0 sind es sechs Reihen statt vier, alles darunter
-- rückt um TIEFER nach unten.
local REIHEN = math.ceil(#ns.KATEGORIEN / 2)
local TIEFER = (REIHEN - 4) * 20 + ARTZEILE
local BREITE, HOEHE, RAND = 250, 494 + TIEFER, 10
local INNEN = BREITE - 2 * RAND
local SLOT, LUECKE = 35, 4
local ZEILE = 34
local LISTE_MAX = 10     -- sichtbare Zeilen der Empfängerliste, der Rest mit dem Mausrad
local PLAN_ZEILEN = 4
-- Felder der Vorschau: ein Brief hat höchstens 12 Anhänge. Beim Abholen fehlt der Empfänger, der Platz
-- reicht für eine Reihe mehr.
local FELDER_BRIEF, FELDER_POST = 12, 18
-- Abholen nach Gegenstand: Liste von hier bis über die Infozeile
local POST_ZEILE, POST_OBEN = 30, 130

-- Die beiden Richtungen. "Collect" (seit 1.2.0) holt aus dem Posteingang (Abholen.lua) und gilt nur für
-- diesen Besuch am Briefkasten. Erst war es ein drittes kleines Feld neben den Sende-Arten, dort ging es
-- unter und „One character“ lief in „Distribute“ (Patrick, 22. Dez).
local RICHTUNGEN = {
  { wert = "senden", text = L.KIND_SEND, hilfe = L.KIND_SEND_HELP, bild = "Interface\\Icons\\INV_Letter_15" },
  { wert = "sammeln", text = L.KIND_TAKE, hilfe = L.KIND_TAKE_HELP, bild = "Interface\\Icons\\INV_Misc_Bag_10" },
}
-- Die Sende-Arten, Pigeon Post merkt sich die Wahl
local ARTEN = {
  { wert = "einzeln", text = L.KIND_ONE, hilfe = L.KIND_ONE_HELP },
  { wert = "verteilen", text = L.KIND_SPLIT, hilfe = L.KIND_SPLIT_HELP },
}

-- Die Arten beim Abholen (seit 1.3.0), Pigeon Post merkt sich auch diese Wahl
local SAMMEL_ARTEN = {
  { wert = "kategorie", text = L.TAKE_BY_CATEGORY, hilfe = L.TAKE_BY_CATEGORY_HELP },
  { wert = "menge", text = L.TAKE_BY_ITEM, hilfe = L.TAKE_BY_ITEM_HELP },
}

local function ich() return UnitGUID("player") end
local function beschaeftigt() return ns.Versand:Beschaeftigt() end
local function sammeln() return O.sammelnAn == true end
local function verteilen() return ns.Verteilen.An() and not sammeln() end
local function nachMenge() return sammeln() and ns.Abholen.Art() == "menge" end
-- Reiter "Send Mail" offen? Dort legt ein Rechtsklick in der Tasche den Gegenstand in den Brief.
-- Beim Reiter "Inbox" benutzt das Spiel ihn, außer Pigeon Post schaltet den Rechtsklick dort um
-- (O:Rechtsklick).
local function sendeReiter() return SendMailFrame ~= nil and SendMailFrame:IsShown() end
-- Legt ein Rechtsklick in der Tasche gerade den Gegenstand in den Brief?
local function rechtsklickInDenBrief() return sendeReiter() or O.rechtsklickAn == true end
-- Briefe im Posteingang. Der zweite Wert zählt auch die, die bei mehr als 50 noch auf dem Server liegen.
local function postImEingang()
  if not GetInboxNumItems then return 0 end
  local anzahl, gesamt = GetInboxNumItems()
  return math.max(tonumber(anzahl) or 0, tonumber(gesamt) or 0)
end

-- Gold für den nächsten Brief (Patrick, 13. Nov: „bei seinen eigenen Twinks sollte das möglich
-- sein“, zum Beispiel Material und etwas Gold fürs Auktionshaus). Mit den Münzfeldern des Spiels
-- (MoneyInputFrameTemplate), fehlt die Vorlage: drei eigene Felder mit den Münzen des Spiels.
-- Kupfer() liefert den Betrag, Leeren() setzt ihn auf 0.
local MUENZEN = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon",
  "Interface\\MoneyFrame\\UI-CopperIcon" }
local function goldFeld(parent)
  local f = S.vorlage("Frame", parent, "MoneyInputFrameTemplate", "PigeonPostGold")
  if f and type(f.gold) == "table" and MoneyInputFrame_GetCopper then
    function f:Kupfer()
      local ok, k = pcall(MoneyInputFrame_GetCopper, self)
      return ok and tonumber(k) or 0
    end
    function f:Leeren() if MoneyInputFrame_ResetMoney then pcall(MoneyInputFrame_ResetMoney, self) end end
    if MoneyInputFrame_SetOnValueChangedFunc then
      pcall(MoneyInputFrame_SetOnValueChangedFunc, f, function() O:Aktualisieren() end)
    end
    return f
  end
  if f then f:Hide() end
  f = CreateFrame("Frame", nil, parent)
  f:SetSize(170, 22)
  f.felder = {}
  local x = 0
  for i, breite in ipairs({ 56, 34, 34 }) do
    local e = S.eingabe(f, breite, i == 1 and 6 or 2, function() O:Aktualisieren() end)
    e:SetPoint("LEFT", x, 0)
    if e.SetNumeric then e:SetNumeric(true) end
    e:HookScript("OnTextChanged", function() O:Aktualisieren() end)
    local m = f:CreateTexture(nil, "ARTWORK")
    m:SetSize(13, 13)
    m:SetPoint("LEFT", e, "RIGHT", 2, 0)
    m:SetTexture(MUENZEN[i])
    x = x + breite + 18
    f.felder[i] = e
  end
  function f:Kupfer()
    local g = tonumber(self.felder[1]:GetText() or "") or 0
    local s = math.min(tonumber(self.felder[2]:GetText() or "") or 0, 99)
    local c = math.min(tonumber(self.felder[3]:GetText() or "") or 0, 99)
    return math.max(0, math.floor(g) * 10000 + math.floor(s) * 100 + math.floor(c))
  end
  function f:Leeren() for _, e in ipairs(self.felder) do e:SetText("") end end
  return f
end

-- Gold geht nie ohne Rückfrage: Betrag und Empfänger stehen darin. "Yes" ist der Klick für genau
-- diesen Brief mit genau diesem Betrag.
local function goldFragen(betrag, name)
  if not (StaticPopup_Show and StaticPopupDialogs) then return end
  StaticPopupDialogs.PIGEONPOST_GOLD = StaticPopupDialogs.PIGEONPOST_GOLD or {
    text = L.CONFIRM_GOLD,
    button1 = L.YES,
    button2 = L.NO,
    OnAccept = function(_, daten)
      O.goldBestaetigt = daten
      O:Klick()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("PIGEONPOST_GOLD", ns.geld(betrag), name, betrag)
end

-- Allererster Brief: einmal nachfragen. "Yes" ist dann selbst der Klick für genau diesen Brief.
local function ersterBrief()
  if ns.db.sendenBestaetigt or not (StaticPopup_Show and StaticPopupDialogs) then return true end
  StaticPopupDialogs.PIGEONPOST_SENDEN = StaticPopupDialogs.PIGEONPOST_SENDEN or {
    text = L.CONFIRM_FIRST_SEND,
    button1 = L.YES,
    button2 = L.NO,
    OnAccept = function()
      ns.db.sendenBestaetigt = true
      O:Klick()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("PIGEONPOST_SENDEN")
  return false
end

-- Einzelbrief oder Verteilen umschalten. Der Rechtsklick in der Tasche gilt nur im Einzelbrief für
-- den Brief (O:Rechtsklick).
function ns.ArtWaehlen(wert)
  if beschaeftigt() then return O:Aktualisieren() end
  if ns.Abholen.laeuft then ns.Abholen:Ende(L.TAKE_STOPPED_BY_YOU, "hinweis") end
  O.sammelnAn = wert == "sammeln"
  if O.sammelnAn then
    if O.liste then O.liste:Hide() end
    -- Abholen geht beim Reiter Inbox; die Wahl von "Collect" ist der Wunsch dazu
    if sendeReiter() and MailFrameTab1 then MailFrameTab1:Click() end
    O:Rechtsklick()
    O:Status("", "hinweis")
    return O:Aktualisieren()
  end
  ns.db.verteilung.an = wert == "verteilen"
  if O.liste then O.liste:Hide() end
  O.ausgelassen = {}
  O:Rechtsklick()
  O:Status("", "hinweis")
  O:Aktualisieren()
  if ns.Fenster then ns.Fenster:Aktualisieren() end
end

-- Send oder Collect. Zurück bei Send gilt wieder die Art, die vorher gewählt war.
function ns.RichtungWaehlen(wert)
  if (wert == "sammeln") == sammeln() then return end
  if wert == "sammeln" then return ns.ArtWaehlen("sammeln") end
  return ns.ArtWaehlen(ns.Verteilen.An() and "verteilen" or "einzeln")
end

-- Die beiden großen Umschalter: Symbol und Name, der gewählte golden hinterlegt
local AN_GRUND = { 0.30, 0.21, 0.03, 1 }
local function richtungen(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(INNEN, 28)
  f.knoepfe = {}
  local breite = (INNEN - 4) / #RICHTUNGEN
  for i, r in ipairs(RICHTUNGEN) do
    local b = S.kasten(f, "Button", F.flaeche, F.rand)
    b:SetSize(breite, 28)
    b:SetPoint("LEFT", (i - 1) * (breite + 4), 0)
    b.wert = r.wert
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 8, 0)
    b.icon:SetTexture(r.bild)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.text = S.schrift(b, "GameFontNormal")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
    b.text:SetText(r.text)
    b:SetScript("OnClick", function(self) S.klick() ns.RichtungWaehlen(self.wert) end)
    b:HookScript("OnEnter", function(self) S.randFarbe(self, F.stern) end)
    b:HookScript("OnLeave", function(self) S.randFarbe(self, self.an and F.stern or F.rand) end)
    S.tooltip(b, r.text, r.hilfe)
    f.knoepfe[i] = b
  end
  function f:Setzen(wert)
    for _, b in ipairs(self.knoepfe) do
      b.an = b.wert == wert
      S.grundFarbe(b, b.an and AN_GRUND or F.flaeche)
      S.randFarbe(b, b.an and F.stern or F.rand)
      b.text:SetTextColor(rgba(b.an and F.stern or F.text))
      b.icon:SetAlpha(b.an and 1 or 0.75)
    end
  end
  return f
end

-- Ein Feld der Vorschau, wie ein Anhang im Postfenster
local function slot(parent, i)
  local s = S.kasten(parent, "Button", F.flaeche, F.rand)
  s:SetSize(SLOT, SLOT)
  local reihe, spalte = math.floor((i - 1) / 6), (i - 1) % 6
  s:SetPoint("TOPLEFT", spalte * (SLOT + LUECKE), -reihe * (SLOT + LUECKE))
  -- Innen wie ein Platz im Postfenster oder in der Tasche
  s.leer = s:CreateTexture(nil, "BACKGROUND", nil, 1)
  s.leer:SetPoint("TOPLEFT", 3, -3)
  s.leer:SetPoint("BOTTOMRIGHT", -3, 3)
  s.leer:SetTexture("Interface\\Buttons\\UI-Slot-Background")
  s.leer:SetTexCoord(0, 0.640625, 0, 0.640625)
  s.icon = s:CreateTexture(nil, "ARTWORK")
  s.icon:SetPoint("TOPLEFT", 3, -3)
  s.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  s.zahl = s:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  s.zahl:SetPoint("BOTTOMRIGHT", -2, 2)
  s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  s:HookScript("OnEnter", function(self)
    local g = self.gegenstand
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not g then
      -- Leeres Feld: sagt, wie ein einzelner Gegenstand in den Brief kommt
      if verteilen() or sammeln() or beschaeftigt() then return GameTooltip:Hide() end
      GameTooltip:SetText(L.BTN_ADD_ITEMS, 1, 1, 1)
      GameTooltip:AddLine(rechtsklickInDenBrief() and L.EMPTY_SLOT_SEND or L.EMPTY_SLOT_INBOX, F.leise[1], F.leise[2], F.leise[3], true)
      return GameTooltip:Show()
    end
    if g.ausPost then
      if not pcall(GameTooltip.SetInboxItem, GameTooltip, g.brief, g.anhang) then GameTooltip:SetText(g.name or "?") end
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L.RIGHTCLICK_LEAVE, F.leise[1], F.leise[2], F.leise[3])
      return GameTooltip:Show()
    elseif g.eigen then
      if not pcall(GameTooltip.SetSendMailItem, GameTooltip, g.anhang) then GameTooltip:SetText(g.name or "?") end
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L.ADDED_BY_YOU, F.akzent[1], F.akzent[2], F.akzent[3])
    else
      if not pcall(GameTooltip.SetBagItem, GameTooltip, g.tasche, g.platz) then GameTooltip:SetText(g.name or "?") end
      GameTooltip:AddLine(" ")
      if g.vorgemerkt then GameTooltip:AddLine(L.ADDED_BY_YOU, F.akzent[1], F.akzent[2], F.akzent[3]) end
    end
    GameTooltip:AddLine(L.RIGHTCLICK_REMOVE, F.leise[1], F.leise[2], F.leise[3])
    GameTooltip:AddLine(L.SHIFT_RIGHTCLICK_NEVER, F.leise[1], F.leise[2], F.leise[3])
    GameTooltip:Show()
  end)
  s:HookScript("OnLeave", function() GameTooltip:Hide() end)
  -- Rechtsklick: nur aus diesem Brief nehmen. Umschalt+Rechtsklick: nie wieder senden.
  -- Linksklick auf ein leeres Feld: zum Reiter "Send Mail", wenn der Rechtsklick in der Tasche hier
  -- nicht ohnehin in den Brief geht.
  s:SetScript("OnClick", function(self, taste)
    if not self.gegenstand then
      if taste == "LeftButton" and not sammeln() and not rechtsklickInDenBrief() then O:ZumSendeReiter() end
      return
    end
    if taste ~= "RightButton" then return end
    if self.gegenstand.ausPost then
      if not ns.Abholen.laeuft then ns.Abholen:Auslassen(self.gegenstand) end
      return GameTooltip:Hide()
    end
    if IsShiftKeyDown and IsShiftKeyDown() then O:NieSenden(self.gegenstand) else O:Auslassen(self.gegenstand) end
    GameTooltip:Hide()
  end)
  function s:Zeigen(g)
    self.gegenstand = g
    if g then
      self.icon:SetTexture(g.icon)
      self.icon:Show()
      self.zahl:SetText(g.anzahl > 1 and tostring(g.anzahl) or "")
      -- Selbst angehängt oder angeklickt: Rand in der Akzentfarbe, sonst in der Farbe der Qualität
      S.randFarbe(self, (g.eigen or g.vorgemerkt) and F.akzent or S.qualitaetsFarbe(g.qualitaet))
    else
      self.icon:Hide()
      self.zahl:SetText("")
      S.randFarbe(self, F.rand)
    end
  end
  return s
end

-- Großes Wahlfeld mit Name und Info, wie ein Aufklappfeld (Empfänger, Profil)
local function wahlFeld(parent, y, beiKlick)
  local w = S.kasten(parent, "Button", F.flaeche, F.rand)
  w:SetSize(INNEN, 36)
  w:SetPoint("TOPLEFT", RAND, y)
  w.stern = S.stern(w, 14)
  w.stern:SetPoint("TOPLEFT", 7, -6)
  w.name = S.schrift(w, "GameFontHighlight", F.text)
  w.name:SetPoint("TOPLEFT", 8, -5)
  w.name:SetWidth(INNEN - 40)
  w.name:SetJustifyH("LEFT")
  w.name:SetWordWrap(false)
  w.info = S.schrift(w, "GameFontHighlightSmall", F.leise)
  w.info:SetPoint("TOPLEFT", 8, -21)
  w.info:SetWidth(INNEN - 34)
  w.info:SetJustifyH("LEFT")
  w.info:SetWordWrap(false)
  w.pfeil = S.winkel(w, F.leise)
  w.pfeil:SetPoint("RIGHT", -10, 0)
  w:HookScript("OnEnter", function(self) S.randFarbe(self, F.akzent) self.pfeil:Farbe(F.akzent) end)
  w:HookScript("OnLeave", function(self) S.randFarbe(self, F.rand) self.pfeil:Farbe(F.leise) end)
  w:SetScript("OnClick", function(self) S.klick() beiKlick(self) end)
  -- Lange Beschreibungen (Profil mit vielen Zielen) sind abgeschnitten: im Tooltip ganz
  S.tooltip(w, function(self) return self.name:GetText() end, function(self) return self.info:GetText() end)
  return w
end

-- Verschieben (Patrick, 22. Dez: „damit das nicht überlagert ist mit anderen Add-ons“): Die Leiste
-- zieht man an einer freien Stelle, die Lasche für sich. Gemerkt wird der Abstand der oberen linken
-- Ecke zur oberen rechten Ecke des Postfensters, accountweit (O:Anker).
local function stelleMerken(rahmen, feld)
  if not MailFrame then return end
  local l, o = rahmen:GetLeft(), rahmen:GetTop()
  local r, mo = MailFrame:GetRight(), MailFrame:GetTop()
  if not (l and o and r and mo) then return end
  local s, ms = rahmen:GetEffectiveScale() or 1, MailFrame:GetEffectiveScale() or 1
  ns.db[feld] = {
    x = math.floor((l * s - r * ms) / s + 0.5),
    y = math.floor((o * s - mo * ms) / s + 0.5),
  }
end

local function ziehbar(rahmen, feld)
  rahmen:SetMovable(true)
  rahmen:SetClampedToScreen(true)
  rahmen:RegisterForDrag("LeftButton")
  rahmen:HookScript("OnMouseDown", function(self) self.gezogen = false end)
  rahmen:SetScript("OnDragStart", function(self)
    self.gezogen = true
    self:StartMoving()
  end)
  rahmen:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- Nicht im Layout des Spiels merken, die Stelle hält Pigeon Post selbst
    if self.SetUserPlaced then pcall(self.SetUserPlaced, self, false) end
    stelleMerken(self, feld)
    O:Anker()
  end)
end

-- Aufbau ----------------------------------------------------------------------

-- Kleines Beispiel-Material vor dem Namen (Symbol über die Gegenstands-ID, in jeder Sprache). Der
-- Name endet vor der Zahl rechts und wird notfalls gekürzt, statt hineinzulaufen (Patrick, 22. Dez:
-- „Consumables“ lief in die Zahl).
local function kategorieBild(h, k)
  local bild = k.bild or (k.beispiel and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(k.beispiel))
  if bild then
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(14, 14)
    h.icon:SetTexture(bild)
    h.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    h.icon:SetPoint("LEFT", h.box or h.kasten, "RIGHT", 2, 0)
    h.name:ClearAllPoints()
    h.name:SetPoint("LEFT", h.icon, "RIGHT", 4, 0)
  end
  h.name:SetPoint("RIGHT", h.menge, "LEFT", -2, 0)
  h.name:SetJustifyH("LEFT")
  h.name:SetWordWrap(false)
end

local function bauenEinzeln(p)
  local e = CreateFrame("Frame", nil, p)
  O.einzeln = e
  e:SetPoint("TOPLEFT", 0, -ARTZEILE)
  e:SetPoint("BOTTOMRIGHT")
  S.ueberschrift(e, L.RECIPIENT):SetPoint("TOPLEFT", RAND, -80)
  O.wahl = wahlFeld(e, -94, function()
    if #ns.Register:Empfaenger() == 0 then return ns.Fenster:Zeigen("chars") end
    if O.liste:IsShown() then O.liste:Hide() else O:ListeZeigen() end
  end)

  -- Auswahlliste, liegt über allem anderen. Mehr als 10 Chars: Mausrad.
  local liste = S.kasten(p, "Frame", F.grund, F.akzent)
  O.liste = liste
  liste:SetFrameStrata("DIALOG")
  liste:SetWidth(INNEN)
  liste:SetPoint("TOPLEFT", O.wahl, "BOTTOMLEFT", 0, -2)
  liste:SetClampedToScreen(true)
  liste:EnableMouseWheel(true)
  liste:SetScript("OnMouseWheel", function(self, delta)
    local hoechster = math.max(0, #(self.chars or {}) - LISTE_MAX)
    self.versatz = math.min(math.max((self.versatz or 0) - delta, 0), hoechster)
    O:ListeFuellen()
  end)
  liste:Hide()
  liste.fuss = CreateFrame("Button", nil, liste)
  liste.fuss:SetSize(INNEN - 2, 22)
  liste.fuss.text = S.schrift(liste.fuss, "GameFontHighlightSmall", F.leise)
  liste.fuss.text:SetPoint("LEFT", 8, 0)
  liste.fuss.text:SetText(L.MISSING_CHAR)
  liste.fuss:HookScript("OnEnter", function(self) self.text:SetTextColor(rgba(F.akzent)) end)
  liste.fuss:HookScript("OnLeave", function(self) self.text:SetTextColor(rgba(F.leise)) end)
  liste.fuss:SetScript("OnClick", function() liste:Hide() ns.Fenster:Zeigen("chars") end)
  O.zeilen = {}

  S.ueberschrift(e, L.SEND_THESE):SetPoint("TOPLEFT", RAND, -140)
  O.haken = {}
  for i, k in ipairs(ns.KATEGORIEN) do
    local h = S.haken(e, (INNEN - 6) / 2, k.kurz, k.hilfe, function(knopf, an)
      if beschaeftigt() or not O.regel then return O:Aktualisieren() end
      O.regel.kategorien[knopf.schluessel] = an
      O:Aktualisieren()
    end)
    h.schluessel = k.schluessel
    kategorieBild(h, k)
    local spalte, reihe = (i - 1) % 2, math.floor((i - 1) / 2)
    h:SetPoint("TOPLEFT", RAND + spalte * ((INNEN + 6) / 2), -154 - reihe * 20)
    O.haken[i] = h
  end
end

-- Abholen nach Gegenstand: eine Zeile mit Symbol, Name, Menge in der Post, Feld für die Stückzahl und
-- "All". Ein Klick auf die Zeile setzt den Cursor ins Feld.
local function postZeile(liste)
  local z = S.zeile(liste)
  z.icon = z:CreateTexture(nil, "ARTWORK")
  z.icon:SetSize(22, 22)
  z.icon:SetPoint("LEFT", 2, 0)
  z.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  z.alle = S.textKnopf(z, L.TAKE_ALL, 34, function()
    local v = z.eintrag
    if not v or ns.Abholen.laeuft then return end
    z.feld:ClearFocus()
    ns.Abholen:Wuenschen(v.itemID, v.wunsch >= v.menge and 0 or v.menge)
    O:Aktualisieren()
  end)
  z.alle:SetHeight(20)
  z.alle:SetPoint("RIGHT", 0, 0)
  S.tooltip(z.alle, L.TAKE_ALL, L.TAKE_ALL_HELP)
  z.feld = S.eingabe(z, 46, 5, function() O:Aktualisieren() end)
  z.feld:SetPoint("RIGHT", z.alle, "LEFT", -4, 0)
  z.feld:SetJustifyH("CENTER")
  if z.feld.SetNumeric then z.feld:SetNumeric(true) end
  z.feld:HookScript("OnTextChanged", function(self, vomSpieler)
    local v = z.eintrag
    if not vomSpieler or not v then return end
    ns.Abholen:Wuenschen(v.itemID, math.min(tonumber(self:GetText() or "") or 0, v.menge))
    O:Aktualisieren()
  end)
  z.feld:HookScript("OnEditFocusGained", function(self) if self.HighlightText then self:HighlightText() end end)
  -- Zu große Zahlen stehen danach auf der Menge in der Post
  z.feld:HookScript("OnEditFocusLost", function() O:Aktualisieren() end)
  z.name = S.schrift(z, "GameFontHighlightSmall", F.text)
  z.name:SetPoint("TOPLEFT", 29, -3)
  z.name:SetPoint("RIGHT", z.feld, "LEFT", -8, 0)
  z.name:SetJustifyH("LEFT")
  z.name:SetWordWrap(false)
  z.info = S.schrift(z, "GameFontHighlightSmall", F.leise)
  z.info:SetPoint("TOPLEFT", 29, -16)
  z.info:SetPoint("RIGHT", z.feld, "LEFT", -8, 0)
  z.info:SetJustifyH("LEFT")
  z.info:SetWordWrap(false)
  z:SetScript("OnClick", function(self) if self.eintrag and not ns.Abholen.laeuft then self.feld:SetFocus() end end)
  z:HookScript("OnHide", function(self) self.feld:ClearFocus() end)
  z:HookScript("OnEnter", function(self)
    local v = self.eintrag
    if not v then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not pcall(GameTooltip.SetInboxItem, GameTooltip, v.erster.brief, v.erster.anhang) then GameTooltip:SetText(v.name) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L.TAKE_ROW_STACKS, v.menge, O.stapelText(v.anhaenge)), F.leise[1], F.leise[2], F.leise[3])
    if v.summe > v.wunsch then
      GameTooltip:AddLine(string.format(L.TAKE_ROW_ROUNDED, v.wunsch, v.summe), F.hinweis[1], F.hinweis[2], F.hinweis[3], true)
    end
    GameTooltip:Show()
  end)
  z:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return z
end

function O.stapelText(n) return n == 1 and L.ONE_STACK or string.format(L.N_STACKS, n) end

local function postZeileFuellen(z, v)
  local andere = z.fuer ~= v.itemID
  z.fuer = v.itemID
  z.icon:SetTexture(v.icon)
  z.name:SetText(v.name)
  z.name:SetTextColor(rgba((v.qualitaet or 1) >= 2 and S.qualitaetsFarbe(v.qualitaet) or F.text))
  if v.wunsch > 0 then
    z.info:SetText(string.format(L.TAKE_ROW_SOME, v.summe, v.menge))
    z.info:SetTextColor(rgba(v.summe == v.wunsch and F.akzent or F.hinweis))
  else
    z.info:SetText(string.format(L.TAKE_ROW_NONE, v.menge))
    z.info:SetTextColor(rgba(F.leise))
  end
  -- Wer gerade tippt, behält seinen Text. Rollt die Liste weiter, gehört die Zeile einem anderen.
  if andere then z.feld:ClearFocus() end
  if not z.feld:HasFocus() then z.feld:SetText(v.wunsch > 0 and tostring(v.wunsch) or "") end
  z.alle:Aktiv(not ns.Abholen.laeuft)
end

local function bauenPostListe(s)
  local f = CreateFrame("Frame", nil, s)
  O.sammelMenge = f
  f:SetAllPoints()
  S.ueberschrift(f, L.IN_YOUR_MAIL):SetPoint("TOPLEFT", RAND, -116)
  local rechts = S.schrift(f, "GameFontHighlightSmall", F.leise)
  rechts:SetPoint("TOPRIGHT", -RAND - 6, -116)
  rechts:SetText(L.TAKE_HOW_MANY)
  local hoehe = math.floor((366 + TIEFER - 6 - POST_OBEN) / POST_ZEILE) * POST_ZEILE
  O.postListe = S.liste(f, INNEN, hoehe, POST_ZEILE, postZeile)
  O.postListe:SetPoint("TOPLEFT", RAND, -POST_OBEN)
end

-- Abholen (Collect): nach Kategorie mit eigenen Haken, accountweit, oder nach Gegenstand mit Menge
local function bauenSammeln(p)
  local rahmen = CreateFrame("Frame", nil, p)
  O.sammeln = rahmen
  rahmen:SetAllPoints()
  bauenPostListe(rahmen)
  local s = CreateFrame("Frame", nil, rahmen)
  O.sammelKategorien = s
  s:SetPoint("TOPLEFT", 0, -28)
  s:SetPoint("BOTTOMRIGHT")
  S.ueberschrift(s, L.TAKE_THESE):SetPoint("TOPLEFT", RAND, -88)
  O.sammelHaken = {}
  for i, k in ipairs(ns.KATEGORIEN) do
    local h = S.haken(s, (INNEN - 6) / 2, k.kurz, k.hilfe, function(knopf, an)
      if ns.Abholen.laeuft then return O:Aktualisieren() end
      ns.Abholen.Kategorien()[knopf.schluessel] = an
      O:Aktualisieren()
    end)
    h.schluessel = k.schluessel
    kategorieBild(h, k)
    local spalte, reihe = (i - 1) % 2, math.floor((i - 1) / 2)
    h:SetPoint("TOPLEFT", RAND + spalte * ((INNEN + 6) / 2), -102 - reihe * 20)
    O.sammelHaken[i] = h
  end
  O.sammelInfo = S.absatz(s, INNEN, F.leise)
  O.sammelInfo:SetPoint("TOPLEFT", RAND, -108 - REIHEN * 20)
end

local function bauenVerteilen(p)
  local v = CreateFrame("Frame", nil, p)
  O.verteilen = v
  v:SetPoint("TOPLEFT", 0, -ARTZEILE)
  v:SetPoint("BOTTOMRIGHT")
  S.ueberschrift(v, L.PROFILE):SetPoint("TOPLEFT", RAND, -80)
  O.profil = wahlFeld(v, -94, function(feld)
    local eintraege = {}
    local aktiv = ns.Verteilen.AktivNr()
    for i, pr in ipairs(ns.Verteilen.Profile()) do
      table.insert(eintraege, { wert = i, text = pr.name, farbe = i == aktiv and F.akzent or F.text })
    end
    table.insert(eintraege, { wert = "bearbeiten", text = L.EDIT_DISTRIBUTION, farbe = F.leise })
    S.aufklappen(feld, INNEN, eintraege, function(wert)
      if wert == "bearbeiten" then return ns.Fenster:Zeigen("verteilen") end
      if beschaeftigt() then return end
      ns.Verteilen.Waehlen(wert)
      O.ausgelassen = {}
      O:Aktualisieren()
      if ns.Fenster then ns.Fenster:Aktualisieren() end
    end)
  end)

  S.ueberschrift(v, L.LETTERS):SetPoint("TOPLEFT", RAND, -140)
  O.planAnzahl = S.schrift(v, "GameFontHighlightSmall", F.leise)
  O.planAnzahl:SetPoint("TOPRIGHT", -RAND, -140)
  O.planZeilen = {}
  for i = 1, PLAN_ZEILEN do
    local z = CreateFrame("Frame", nil, v)
    z:SetSize(INNEN, 20)
    z:SetPoint("TOPLEFT", RAND, -154 - (i - 1) * 20)
    z.name = S.schrift(z, "GameFontHighlightSmall", F.text)
    z.name:SetPoint("LEFT", 0, 0)
    z.name:SetWidth(INNEN - 96)
    z.name:SetJustifyH("LEFT")
    z.name:SetWordWrap(false)
    z.info = S.schrift(z, "GameFontHighlightSmall", F.leise)
    z.info:SetPoint("RIGHT", 0, 0)
    O.planZeilen[i] = z
  end
  O.planLeer = S.absatz(v, INNEN, F.leise)
  O.planLeer:SetPoint("TOPLEFT", RAND, -156)
end

-- Die Leiste sieht aus wie ein Fenster des Spiels, wie das Postfenster daneben: Porträt mit
-- Brieftaube, Titelleiste, versenkte Fläche. Das X klappt sie ein. Der Inhalt liegt dann 14 Pixel
-- tiefer (unter dem Porträt). Fehlt die Vorlage, bleibt sie flach wie früher.
local VERSATZ = 14
function O:Bauen()
  local p = S.vorlage("Frame", MailFrame, "PortraitFrameTemplate")
  self.echt = p ~= nil and p.SetTitle ~= nil
  if not self.echt then p = S.kasten(MailFrame, "Frame", F.grund, F.rand) end
  local versatz = self.echt and VERSATZ or 0
  self.panel = p
  p:SetSize(BREITE, HOEHE + versatz)
  p:EnableMouse(true)
  ziehbar(p, "leistePos")
  local einklappen = function() ns.db.eingeklappt = true O:Sichtbarkeit() end
  local optionen = S.textKnopf(p, L.OPTIONS, 60, function() ns.Fenster:Zeigen("einstellungen") end)
  optionen:SetHeight(20)
  S.tooltip(optionen, L.OPTIONS, L.OPTIONS_HELP)
  if self.echt then
    pcall(p.SetTitle, p, L.ADDON_NAME)
    if p.SetPortraitToAsset then pcall(p.SetPortraitToAsset, p, S.ICON) end
    local unter = S.schrift(p, "GameFontHighlightSmall")
    unter:SetPoint("TOPLEFT", 62, -34)
    unter:SetText(L.SUBTITLE_SHORT)
    local innen = S.vorlage("Frame", p, "InsetFrameTemplate")
    if innen then
      innen:SetFrameLevel((p:GetFrameLevel() or 1) + 1)
      innen:SetPoint("TOPLEFT", 4, -60)
      innen:SetPoint("BOTTOMRIGHT", -6, 4)
    end
    local zu = type(p.CloseButton) == "table" and p.CloseButton or nil
    if zu then
      zu:SetScript("OnClick", einklappen)
      S.tooltip(zu, L.COLLAPSE, L.COLLAPSE_HELP)
    end
    optionen:SetPoint("TOPRIGHT", -8, -30)
  else
    S.schatten(p)
    S.kopf(p, L.SUBTITLE_SHORT)
    local zu = S.zeichenKnopf(p, "«", einklappen)
    zu:SetPoint("TOPRIGHT", -6, -12)
    S.tooltip(zu, L.COLLAPSE, L.COLLAPSE_HELP)
    optionen:SetPoint("TOPRIGHT", -32, -13)
  end

  -- Inhalt in einem eigenen Rahmen, beim echten Fenster um VERSATZ tiefer und über der Fläche
  local c = CreateFrame("Frame", nil, p)
  c:SetPoint("TOPLEFT", 0, -versatz)
  c:SetPoint("BOTTOMRIGHT")
  if self.echt then c:SetFrameLevel((p:GetFrameLevel() or 1) + 4) end
  self.inhalt = c

  -- Senden oder Abholen, darunter beim Senden: Einzelbrief oder Verteilen
  self.richtung = richtungen(c)
  self.richtung:SetPoint("TOPLEFT", RAND, -52)
  self.art = S.segmente(c, INNEN, ARTEN, ns.ArtWaehlen)
  self.art:SetPoint("TOPLEFT", RAND, -84)
  self.sammelArt = S.segmente(c, INNEN, SAMMEL_ARTEN, function(wert)
    if not ns.Abholen.laeuft then
      ns.db.abholen.art = wert
      O:Status("", "hinweis")
    end
    O:Aktualisieren()
  end)
  self.sammelArt:SetPoint("TOPLEFT", RAND, -84)

  bauenEinzeln(c)
  bauenVerteilen(c)
  bauenSammeln(c)

  -- Nur volle Stapel: im Einzelbrief für den Empfänger, beim Verteilen für das Profil
  self.stapel = S.haken(c, INNEN, L.STACKS_FULL, L.STACKS_FULL_HELP, function(_, an)
    if beschaeftigt() then return O:Aktualisieren() end
    local wert = an and "voll" or "alles"
    if verteilen() then
      ns.Verteilen.Aktiv().stapel = wert
    elseif O.regel then
      O.regel.stapel = wert
    end
    O:Aktualisieren()
    if ns.Fenster then ns.Fenster:Aktualisieren() end
  end)
  self.stapel:SetPoint("TOPLEFT", RAND, -242 - TIEFER)

  -- Vorschau
  self.vorschauTitel = S.ueberschrift(c, L.NEXT_LETTER)
  self.vorschauTitel:SetWidth(INNEN - 50)
  self.vorschauTitel:SetJustifyH("LEFT")
  self.vorschauTitel:SetWordWrap(false)
  self.anzahl = S.schrift(c, "GameFontHighlightSmall", F.leise)
  local raster = CreateFrame("Frame", nil, c)
  self.raster = raster
  self.slots = {}
  for i = 1, FELDER_POST do self.slots[i] = slot(raster, i) end
  self:VorschauAnordnen(FELDER_BRIEF)
  -- Infozeile darf zweizeilig sein, damit das Porto nicht abgeschnitten wird
  self.info = S.absatz(c, INNEN, F.leise)
  self.info:SetPoint("TOPLEFT", RAND, -366 - TIEFER)
  -- Herausgenommene Gegenstände zurück in den Brief
  self.zurueck = S.textKnopf(c, "", 62, function()
    O.ausgelassen = {}
    O:Aktualisieren()
  end)
  self.zurueck:SetHeight(16)
  self.zurueck:SetPoint("TOPRIGHT", -RAND, -363 - TIEFER)
  S.tooltip(self.zurueck, L.PUT_BACK, L.PUT_BACK_HELP)

  -- Gold für den nächsten Brief, nur im Einzelbrief
  self.goldZeile = CreateFrame("Frame", nil, c)
  self.goldZeile:SetSize(INNEN, 22)
  self.goldZeile:SetPoint("TOPLEFT", RAND, -396 - TIEFER)
  self.goldZeile:EnableMouse(true)
  local goldText = S.schrift(self.goldZeile, "GameFontNormalSmall")
  goldText:SetPoint("LEFT", 0, 0)
  goldText:SetText(L.GOLD_ROW)
  S.tooltip(self.goldZeile, L.GOLD_ROW, L.GOLD_ROW_HELP)
  self.goldFeld = goldFeld(self.goldZeile)
  self.goldFeld:SetPoint("LEFT", 40, 0)

  -- Knopf und Meldung
  self.knopf = S.knopf(c, INNEN, 30)
  self.knopf:SetPoint("TOPLEFT", RAND, -424 - TIEFER)
  self.knopf:SetScript("OnClick", function() O:Klick() end)
  self.meldung = S.absatz(c, INNEN, F.leise)
  self.meldung:SetPoint("TOPLEFT", RAND, -460 - TIEFER)
  self.meldung:SetJustifyH("CENTER")
  -- Beim Reiter "Inbox" statt des Hinweises: ein Klick führt zum Reiter "Send Mail"
  self.einzelKnopf = S.textKnopf(c, L.BTN_ADD_ITEMS, 130, function() O:ZumSendeReiter() end)
  self.einzelKnopf:SetHeight(20)
  self.einzelKnopf:SetPoint("TOP", 0, -458 - TIEFER)
  S.tooltip(self.einzelKnopf, L.BTN_ADD_ITEMS, L.BTN_ADD_ITEMS_HELP)

  -- Eingeklappt: kleiner Knopf mit Icon am Postfenster
  local lasche = S.kasten(MailFrame, "Button", F.grund, F.rand)
  self.lasche = lasche
  lasche:SetSize(36, 36)
  local laschenIcon = lasche:CreateTexture(nil, "ARTWORK")
  laschenIcon:SetPoint("TOPLEFT", 4, -4)
  laschenIcon:SetPoint("BOTTOMRIGHT", -4, 4)
  laschenIcon:SetTexture(S.ICON)
  lasche:HookScript("OnEnter", function(self) S.randFarbe(self, F.akzent) end)
  lasche:HookScript("OnLeave", function(self) S.randFarbe(self, F.rand) end)
  ziehbar(lasche, "laschePos")
  lasche:SetScript("OnClick", function(self)
    -- Nach dem Ziehen kein Aufklappen
    if self.gezogen then self.gezogen = false return end
    S.klick()
    O:Aufklappen()
  end)
  S.tooltip(lasche, L.ADDON_NAME, function() return O.laschenHilfe or L.EXPAND_HELP end)

  -- Jedes Mal, wenn die Leiste sichtbar wird, neu rechnen. Forever meldet MAIL_SHOW, bevor das
  -- Postfenster sichtbar ist (Beta, 14. Okt); sonst bliebe die Vorschau vom letzten Besuch stehen.
  p:SetScript("OnShow", function() O:Aktualisieren() end)

  -- Briefkasten zu oder Leiste versteckt: Liste schließen, halb gepackten Brief abbrechen
  p:SetScript("OnHide", function()
    O.liste:Hide()
    if not (MailFrame and MailFrame:IsShown()) then ns.Versand:BriefkastenZu() end
  end)
  MailFrame:HookScript("OnHide", function()
    O.sitzung, O.rechtsklickAn, O.sammelnAn = false, false, false
    ns.Abholen:BriefkastenZu()
  end)
  -- Reiter gewechselt: der Hinweis unter dem Knopf hängt daran
  if SendMailFrame and SendMailFrame.HookScript then
    SendMailFrame:HookScript("OnShow", function() O:Zeile() end)
    SendMailFrame:HookScript("OnHide", function() O:Zeile() end)
  end

  -- Ein geöffneter Brief erscheint rechts neben dem Posteingang. Dann rückt die Leiste daneben.
  if OpenMailFrame and OpenMailFrame.HookScript then
    OpenMailFrame:HookScript("OnShow", function() O:Anker() end)
    OpenMailFrame:HookScript("OnHide", function() O:Anker() end)
  end
  self:Anker()
end

-- Überschrift, Zahl und Felder der Vorschau. Unten endet sie immer an derselben Stelle, mehr Reihen
-- wachsen nach oben.
function O:VorschauAnordnen(felder)
  if self.felder == felder then return end
  self.felder = felder
  local reihen = felder / 6
  local y = -286 - TIEFER + (reihen - 2) * (SLOT + LUECKE)
  self.vorschauTitel:ClearAllPoints()
  self.vorschauTitel:SetPoint("TOPLEFT", RAND, y + 14)
  self.anzahl:ClearAllPoints()
  self.anzahl:SetPoint("TOPRIGHT", -RAND, y + 14)
  self.raster:ClearAllPoints()
  self.raster:SetPoint("TOPLEFT", RAND, y)
  self.raster:SetSize(INNEN, reihen * (SLOT + LUECKE) - LUECKE)
  for i, s in ipairs(self.slots) do s:SetShown(i <= felder) end
end

-- Ohne eigene Stelle sitzen Leiste und Lasche rechts am Postfenster und rücken neben einen geöffneten
-- Brief. Hat der Spieler sie verschoben, bleiben sie an seiner Stelle, gemessen von der oberen rechten
-- Ecke des Postfensters (rücken also mit, wenn das Postfenster woanders steht).
function O:Anker()
  if not self.panel then return end
  local neben = MailFrame
  if OpenMailFrame and OpenMailFrame:IsShown() then neben = OpenMailFrame end
  local leiste, lasche = ns.db.leistePos, ns.db.laschePos
  self.panel:ClearAllPoints()
  if leiste then
    self.panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", leiste.x, leiste.y)
  else
    -- Das Porträt des echten Fensters ragt links heraus, deshalb etwas mehr Abstand
    self.panel:SetPoint("TOPLEFT", neben, "TOPRIGHT", self.echt and 14 or 4, 0)
  end
  self.lasche:ClearAllPoints()
  if lasche then
    self.lasche:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", lasche.x, lasche.y)
  else
    self.lasche:SetPoint("TOPLEFT", neben, "TOPRIGHT", 4, -40)
  end
end

-- Leiste und Lasche wieder ans Postfenster (Optionen, /pigeon reset)
function O:PositionZuruecksetzen()
  ns.db.leistePos, ns.db.laschePos = nil, nil
  self:Anker()
end

-- Empfängerliste ----------------------------------------------------------------

function O:ListeZeigen()
  local chars = ns.Register:Empfaenger()
  if #chars == 0 or beschaeftigt() then return end
  self.liste.chars, self.liste.versatz = chars, 0
  local sichtbar = math.min(#chars, LISTE_MAX)
  for i = 1, sichtbar do
    local z = self.zeilen[i]
    if not z then
      z = S.zeile(self.liste)
      z:SetSize(INNEN - 2, ZEILE)
      z:SetPoint("TOPLEFT", 1, -1 - (i - 1) * ZEILE)
      z.name = S.schrift(z, "GameFontHighlight")
      z.name:SetPoint("TOPLEFT", 8, -4)
      z.info = S.schrift(z, "GameFontHighlightSmall", F.leise)
      z.info:SetPoint("TOPLEFT", z.name, "BOTTOMLEFT", 0, -3)
      z.info:SetWidth(INNEN - 44)
      z.info:SetJustifyH("LEFT")
      z.info:SetWordWrap(false)
      -- Stern rechts: Favorit an oder aus, ohne den Char zu wählen
      z.favorit = CreateFrame("Button", nil, z)
      z.favorit:SetSize(22, 22)
      z.favorit:SetPoint("RIGHT", -6, 0)
      z.favorit.stern = S.stern(z.favorit, 16)
      z.favorit.stern:SetPoint("CENTER")
      z.favorit:SetScript("OnClick", function(self)
        S.klick()
        ns.Register:Favorit(self:GetParent().char.guid)
        O:ListeFuellen()
        O:Aktualisieren()
      end)
      S.tooltip(z.favorit, L.FAVORITE, L.FAVORITE_HELP)
      z:SetScript("OnClick", function(self)
        S.klick()
        O.wahlGuid = self.char.guid
        ns.db.gewaehlt[ich()] = self.char.guid
        O.liste:Hide()
        O:Status("", "hinweis")
        O:Aktualisieren()
      end)
      self.zeilen[i] = z
    end
  end
  for i = sichtbar + 1, #self.zeilen do self.zeilen[i]:Hide() end
  self.liste.fuss:SetPoint("TOPLEFT", 1, -1 - sichtbar * ZEILE)
  self.liste:SetHeight(sichtbar * ZEILE + 24)
  self:ListeFuellen()
  self.liste:Show()
end

function O:ListeFuellen()
  local chars, versatz = self.liste.chars or {}, self.liste.versatz or 0
  local favorit = ns.Register:Favorit()
  for i = 1, math.min(#chars, LISTE_MAX) do
    local z, c = self.zeilen[i], chars[i + versatz]
    if z and c then
      z.char = c
      z.name:SetText(ns.Register:Anzeigename(c))
      z.name:SetTextColor(rgba(S.klassenFarbe(c.klasse)))
      z.info:SetText(ns.Register:Beschreibung(c))
      z.favorit.stern:SetDesaturated(c.guid ~= favorit)
      z.favorit.stern:SetAlpha(c.guid == favorit and 1 or 0.35)
      z:Show()
    end
  end
end

-- Anzeige ---------------------------------------------------------------------

function O:Sichtbarkeit()
  if not self.panel then return end
  local zu = ns.db.eingeklappt or self.sitzungZu
  self.panel:SetShown(not zu)
  self.lasche:SetShown(zu and true or false)
  self:Rechtsklick()
  self:Aktualisieren()
end

function O:Status(text, art)
  self.statusText, self.statusArt = text, art
  self:Zeile()
end

-- Zeile unter dem großen Knopf: eine Meldung, sonst der Hinweis, wie einzelne Gegenstände in den
-- Brief kommen (Rechtsklick, beim Reiter "Inbox" auch, solange O:Rechtsklick ihn umgeschaltet hat).
-- Geht das nicht, steht dort ein Knopf, der zum Reiter "Send Mail" führt.
-- Beim Reiter "Send Mail" ist der Posteingang verdeckt: Liegen dort Briefe, nennt die Zeile ihre Zahl
-- statt des Hinweises (Patrick, 20. Nov), damit sie nicht übersehen werden. Meldungen und der Hinweis
-- auf eigene Anhänge beim Verteilen gehen vor.
function O:Zeile()
  if not self.meldung then return end
  local text, art, knopf = self.statusText, self.statusArt, false
  if (not text or text == "") and sammeln() then
    text, art = ns.Abholen.laeuft and "" or L.TAKE_HINT, "leise"
  elseif not text or text == "" then
    art = "leise"
    local post = sendeReiter() and postImEingang() or 0
    if beschaeftigt() then
      text = ""
    elseif verteilen() and #ns.Versand:EigeneAnhaenge() > 0 then
      text = L.HINT_SPLIT_ATTACHED
    elseif post > 0 then
      text, art = string.format(L.INBOX_WAITING, post == 1 and L.ONE_LETTER or string.format(L.N_LETTERS, post)), "hinweis"
    elseif verteilen() or not self.empfaenger then
      text = ""
    elseif rechtsklickInDenBrief() then
      text = L.HINT_RIGHTCLICK
    else
      text, knopf = "", true
    end
  end
  self.meldung:SetText(text)
  self.meldung:SetTextColor(rgba(F[art] or F.leise))
  self.einzelKnopf:SetShown(knopf)
end

-- Zum Reiter "Send Mail". Dort legt ein Rechtsklick in der Tasche den Gegenstand in den Brief.
function O:ZumSendeReiter()
  if not sendeReiter() and MailFrameTab2 then MailFrameTab2:Click() end
end

-- Rechtsklick in der Tasche legt den Gegenstand in den Brief, auch beim Reiter "Inbox" (Patrick,
-- 24. Nov: „ich habe aber auch manchmal nur Post im Briefkasten, die ich öffnen will, und nichts
-- verschicken möchte“; davor, 20. Nov: „aus Versehen etwas konsumiert, statt das in den Briefkasten
-- reinzustecken“). Was ein Rechtsklick in der Tasche tut, entscheidet das Spiel über
-- SetSendMailShowing: Der Reiter "Send Mail" stellt es an, der Reiter "Inbox" aus (MailFrame.lua,
-- MailFrameTab_OnClick). Solange die Leiste offen ist und "One character" gilt, stellt Pigeon Post
-- es beim Reiter "Inbox" wieder an. Dann bleibt der Posteingang offen, und ein Rechtsklick legt den
-- Gegenstand in den Brief, statt ihn zu benutzen. Er steht sofort in der Vorschau, ein Rechtsklick
-- dort legt ihn zurück. Eingeklappt und beim Verteilen (dort gehen eigene Anhänge nicht mit) gilt,
-- was das Spiel will. Seit 1.1.2; 1.1.1 hat dafür gleich den Reiter "Send Mail" geöffnet.
function O:Rechtsklick()
  self.rechtsklickAn = false
  if not (SetSendMailShowing and MailFrame and MailFrame:IsShown()) or sendeReiter() then return end
  local an = (self.panel and self.panel:IsVisible() and not verteilen() and not sammeln()) and true or false
  if pcall(SetSendMailShowing, an) then self.rechtsklickAn = an end
end

-- Leiste aufklappen (Lasche, /pigeon panel)
function O:Aufklappen()
  ns.db.eingeklappt = false
  self.sitzungZu = false
  self:Sichtbarkeit()
end

-- Empfänger dieser Sitzung: zuerst die Wahl in dieser Sitzung, dann der Favorit,
-- dann der zuletzt auf diesem Char gewählte, sonst der erste gültige
function O:EmpfaengerGuid()
  local R = ns.Register
  if R:IstEmpfaenger(self.wahlGuid) then return self.wahlGuid end
  if R:IstEmpfaenger(R:Favorit()) then return R:Favorit() end
  local zuletzt = ns.db.gewaehlt[ich()]
  if R:IstEmpfaenger(zuletzt) then return zuletzt end
  local chars = R:Empfaenger()
  return chars[1] and chars[1].guid
end

-- Einzelbrief: Empfänger, Kategorien, nächster Brief
local function anzeigenEinzeln(self)
  local guid = self:EmpfaengerGuid()
  local empf = guid and ns.db.chars[guid]
  self.empfaenger = empf
  self.regel = guid and ns.Regeln.Fuer(guid) or nil

  local w = self.wahl
  if empf then
    local favorit = guid == ns.Register:Favorit()
    w.stern:SetShown(favorit)
    w.name:SetPoint("TOPLEFT", favorit and 24 or 8, -5)
    w.name:SetText(ns.Register:Anzeigename(empf))
    w.name:SetTextColor(rgba(S.klassenFarbe(empf.klasse)))
    w.info:SetText(ns.Register:Beschreibung(empf))
  else
    w.stern:Hide()
    w.name:SetPoint("TOPLEFT", 8, -5)
    w.name:SetText(L.NO_CHARS)
    w.name:SetTextColor(rgba(F.hinweis))
    w.info:SetText(L.NO_CHARS_HINT)
  end

  -- Was der Spieler selbst angehängt oder für die Folgebriefe angeklickt hat, kommt zuerst in den Brief
  local eigene = ns.Versand:EigeneAnhaenge()
  local brief, alle, menge, reste
  if self.regel then
    brief, alle, menge, reste = ns.Regeln.NaechsterBrief(self.regel, self.ausgelassen, eigene, ns.Versand.folge)
  else
    brief, alle, menge, reste = {}, {}, {}, 0
  end
  for _, h in ipairs(self.haken) do
    h:Setzen(self.regel and self.regel.kategorien[h.schluessel])
    h.menge:SetText(menge[h.schluessel] and tostring(menge[h.schluessel]) or "")
  end
  self.stapel:Setzen(not self.regel or self.regel.stapel ~= "alles")
  local gesamt = #alle + #eigene
  return brief, gesamt, empf and 1 or 0, reste, math.ceil(gesamt / ns.Regeln.MaxAnhaenge())
end

-- Verteilen: Profil, Briefe je Empfänger, nächster Brief des Plans
local function anzeigenVerteilen(self)
  local profil = ns.Verteilen.Aktiv()
  self.profil.stern:Hide()
  self.profil.name:SetText(profil.name)
  self.profil.name:SetTextColor(rgba(F.akzent))
  self.profil.info:SetText(ns.Verteilen.Beschreibung(profil))
  self.stapel:Setzen(profil.stapel ~= "alles")

  local briefe, empfaenger, ungueltig, reste = ns.Verteilen.Plan(profil, self.ausgelassen)
  local zeilen = {}
  for _, e in ipairs(empfaenger) do
    table.insert(zeilen, { text = ns.Register:Anzeigename(e.char), farbe = S.klassenFarbe(e.char.klasse),
      info = ns.anhaenge(e.anzahl) .. "  ·  " .. (e.briefe == 1 and L.ONE_LETTER or string.format(L.N_LETTERS, e.briefe)) })
  end
  for guid in pairs(ungueltig) do
    local c = ns.db.chars[guid]
    table.insert(zeilen, { text = c and ns.Register:Anzeigename(c) or L.TARGET_UNKNOWN, farbe = F.hinweis,
      info = L.CANT_RECEIVE_HERE })
  end
  if #zeilen > PLAN_ZEILEN then
    local mehr = #zeilen - PLAN_ZEILEN + 1
    zeilen[PLAN_ZEILEN] = { text = string.format(L.MORE_RECIPIENTS, mehr), farbe = F.leise, info = "" }
  end
  for i, z in ipairs(self.planZeilen) do
    local e = zeilen[i]
    z:SetShown(e ~= nil)
    if e then
      z.name:SetText(e.text)
      z.name:SetTextColor(rgba(e.farbe))
      z.info:SetText(e.info)
    end
  end
  self.planLeer:SetText(#zeilen == 0 and L.PLAN_EMPTY or "")
  self.planAnzahl:SetText(#briefe > 0 and (#briefe == 1 and L.ONE_LETTER or string.format(L.N_LETTERS, #briefe)) or "")

  local erster = briefe[1]
  self.empfaenger = erster and erster.char or nil
  local alle = 0
  for _, e in ipairs(empfaenger) do alle = alle + e.anzahl end
  return erster and erster.brief or {}, alle, #empfaenger, reste, #briefe
end

function O:Aktualisieren()
  if not (self.panel and self.panel:IsVisible()) then return end
  local v = ns.Versand
  local split = verteilen()
  local holen = sammeln()
  self.richtung:Setzen(holen and "sammeln" or "senden")
  self.art:SetShown(not holen)
  self.art:Setzen(split and "verteilen" or "einzeln")
  self.sammelArt:SetShown(holen)
  self.sammelArt:Setzen(ns.Abholen.Art())
  -- Nach Gegenstand steht die Liste an der Stelle der Vorschau
  local liste = nachMenge()
  self.sammelKategorien:SetShown(not liste)
  self.sammelMenge:SetShown(liste)
  for _, r in ipairs({ self.raster, self.vorschauTitel, self.anzahl }) do r:SetShown(not liste) end
  self:VorschauAnordnen(holen and FELDER_POST or FELDER_BRIEF)
  self.einzeln:SetShown(not split and not holen)
  self.verteilen:SetShown(split)
  self.sammeln:SetShown(holen)
  self.stapel:SetShown(not holen)
  if holen then return self:AnzeigenSammeln() end

  local brief, alle, empfaengerZahl, reste, briefe
  if split then
    brief, alle, empfaengerZahl, reste, briefe = anzeigenVerteilen(self)
  else
    brief, alle, empfaengerZahl, reste, briefe = anzeigenEinzeln(self)
  end
  -- Während Pigeon Post packt oder sendet, zeigt die Vorschau genau diesen Brief
  if v:Beschaeftigt() and v.brief then
    brief = v.brief
    self.empfaenger = v.empfaenger
  else
    self.vorschau = brief
  end
  local empf = self.empfaenger
  local gold = (not split and self.goldFeld) and self.goldFeld:Kupfer() or 0
  self.goldZeile:SetShown(not split)

  self.vorschauTitel:SetText(split and empf and string.format(L.NEXT_LETTER_TO, ns.Register:Anzeigename(empf)) or L.NEXT_LETTER)

  for i, s in ipairs(self.slots) do s:Zeigen(brief[i]) end
  local raus = 0
  for _ in pairs(self.ausgelassen or {}) do raus = raus + 1 end
  self.zurueck.text:SetText(string.format(L.PUT_BACK_N, raus))
  local undo = raus > 0 and not v:Beschaeftigt()
  self.zurueck:SetShown(undo)
  self.info:SetWidth(undo and INNEN - 64 or INNEN)
  self.anzahl:SetText(#brief > 0 and string.format(L.X_OF_Y, #brief, ns.Regeln.MaxAnhaenge()) or "")

  if not split and not empf then
    self.info:SetText("")
  elseif alle == 0 then
    -- Nichts passt. Liegt es nur an "nur volle Stapel", sagen wir das.
    self.info:SetText((reste or 0) > 0 and L.ONLY_PARTIAL_STACKS or L.NOTHING_MATCHES)
  else
    local briefText = briefe == 1 and L.ONE_LETTER or string.format(L.N_LETTERS, briefe)
    if split then
      self.info:SetText(string.format(L.SPLIT_INFO_LINE, ns.anhaenge(alle), briefText,
        empfaengerZahl == 1 and L.ONE_CHARACTER or string.format(L.N_CHARACTERS, empfaengerZahl), ns.geld(#brief * 30)))
    else
      self.info:SetText(string.format(L.INFO_LINE, ns.anhaenge(alle), briefText, ns.geld(#brief * 30)))
    end
  end
  if gold > 0 and empf then
    if #brief == 0 then
      self.info:SetText(string.format(L.INFO_GOLD_ONLY, ns.geld(30)))
    else
      self.info:SetText((self.info:GetText() or "") .. string.format(L.INFO_GOLD, ns.geld(gold)))
    end
  end

  local k = self.knopf
  local name = empf and ns.vorname(ns.Register:Anzeigename(empf)) or ""
  if v:Beschaeftigt() then
    k:Aussehen(L.BTN_WAIT, F.akzent, false)
  elseif not empf and not split then
    k:Aussehen(L.BTN_NO_RECIPIENT, F.akzent, false)
  elseif #brief == 0 and gold > 0 and not split then
    k:Aussehen(string.format(L.BTN_SEND_GOLD, ns.geld(gold), name), F.akzent, true)
  elseif #brief == 0 then
    k:Aussehen(L.BTN_NOTHING, F.akzent, false)
  else
    k:Aussehen(string.format(split and L.BTN_SPLIT_SEND or L.BTN_SEND, name), F.akzent, true)
  end
  self:Zeile()
end

-- Der große Knopf beim Abholen: anhalten, nichts zu holen oder holen
local function sammelKnopf(self, n)
  if ns.Abholen.laeuft then
    self.knopf:Aussehen(L.BTN_TAKE_STOP, F.akzent, true)
  elseif n == 0 then
    self.knopf:Aussehen(L.BTN_TAKE_NOTHING, F.akzent, false)
  else
    self.knopf:Aussehen(string.format(L.BTN_TAKE, ns.anhaenge(n)), F.akzent, true)
  end
  self:Zeile()
end

-- Abholen nach Gegenstand: alles in der Post als Liste, darunter, was die eingetippten Mengen ergeben
function O:AnzeigenPostListe()
  local liste, nachnahme = ns.Abholen.Vorrat()
  self.goldZeile:Hide()
  self.zurueck:Hide()
  self.info:SetWidth(INNEN)
  for _, s in ipairs(self.slots) do s:Zeigen(nil) end
  local stueck, stapel, gerundet = 0, 0, false
  for _, v in ipairs(liste) do
    stueck, stapel = stueck + v.summe, stapel + #v.nimmt
    if v.summe > v.wunsch then gerundet = true end
  end
  self.postListe:Setzen(liste, postZeileFuellen, postImEingang() == 0 and L.TAKE_NO_MAIL or L.TAKE_NO_ITEMS)
  local text = {}
  if stueck > 0 then
    table.insert(text, string.format(L.TAKE_INFO, ns.anhaenge(stueck), O.stapelText(stapel)))
    if gerundet then table.insert(text, L.TAKE_ROUNDED) end
  elseif #liste > 0 then
    table.insert(text, L.TAKE_PICK)
  end
  if nachnahme > 0 then table.insert(text, string.format(L.TAKE_COD, nachnahme)) end
  self.info:SetText(table.concat(text, "\n"))
  sammelKnopf(self, stueck)
end

-- Abholen nach Kategorie: was im Posteingang zu den Haken passt, die ersten 18 in der Vorschau
function O:AnzeigenSammeln()
  if nachMenge() then return self:AnzeigenPostListe() end
  local A = ns.Abholen
  local passend, menge, briefe, nachnahme = A.Anhaenge()
  local an = A.Kategorien()
  for _, h in ipairs(self.sammelHaken) do
    h:Setzen(an[h.schluessel])
    h.menge:SetText(menge[h.schluessel] and tostring(menge[h.schluessel]) or "")
  end
  self.goldZeile:Hide()
  self.zurueck:Hide()
  self.info:SetWidth(INNEN)
  self.vorschauTitel:SetText(L.IN_YOUR_MAIL)
  for i, s in ipairs(self.slots) do s:Zeigen(passend[i]) end
  local n = #passend
  self.anzahl:SetText(n > FELDER_POST and string.format(L.X_OF_Y, FELDER_POST, n) or "")
  local post = postImEingang()
  if post == 0 then
    self.sammelInfo:SetText(L.TAKE_NO_MAIL)
    self.info:SetText("")
  else
    self.sammelInfo:SetText(nachnahme > 0 and string.format(L.TAKE_COD, nachnahme) or "")
    self.info:SetText(n > 0 and string.format(L.TAKE_INFO, ns.anhaenge(n),
      briefe == 1 and L.ONE_LETTER or string.format(L.N_LETTERS, briefe)) or L.TAKE_NOTHING)
  end
  sammelKnopf(self, n)
end

-- Der große Knopf: genau ein Brief
function O:Klick()
  self.liste:Hide()
  if sammeln() then
    -- Cursor aus den Mengenfeldern nehmen, sonst landen Tasten weiter dort statt im Spiel
    for _, z in ipairs(self.postListe.zeilen) do z.feld:ClearFocus() end
    return ns.Abholen:Umschalten()
  end
  if ns.Versand:Beschaeftigt() or not ersterBrief() then return end
  if verteilen() and ns.Versand.zustand == "bereit" then
    local empf = self.empfaenger
    if not empf then return end
    local ausgelassen = self.ausgelassen
    return ns.Versand:Klick(empf, function() return ns.Verteilen.NaechsterBriefAn(empf.guid, ausgelassen) end,
      ausgelassen, self.vorschau)
  end
  -- Gold: erst die Rückfrage mit Betrag und Empfänger. Ändert sich der Betrag danach, fragt Pigeon
  -- Post noch einmal.
  local gold = self.goldFeld and self.goldFeld:Kupfer() or 0
  local bestaetigt = self.goldBestaetigt
  self.goldBestaetigt = nil
  if gold > 0 and bestaetigt ~= gold then
    local empf = self.empfaenger
    if not empf then return end
    return goldFragen(gold, ns.Register:Anzeigename(empf))
  end
  ns.Versand:Klick(self.empfaenger, self.regel, self.ausgelassen, self.vorschau, gold)
end

-- Der Brief mit Gold ist angekommen: das Feld leeren, damit nichts zweimal geht
function O:GoldGesendet()
  if self.goldFeld then self.goldFeld:Leeren() end
  self:Aktualisieren()
end

function O:NieSenden(g)
  if beschaeftigt() then return end
  ns.db.nie[g.itemID] = g.name or tostring(g.itemID)
  ns.melde(string.format(L.MSG_NEVER, g.name or g.itemID))
  if g.eigen then ClickSendMailItemButton(g.anhang, true) end
  self:Aktualisieren()
  if ns.Fenster then ns.Fenster:Aktualisieren() end
end

-- Nur aus diesem Brief nehmen, bis der Briefkasten wieder zu ist. Selbst Angehängtes geht zurück
-- in die Tasche.
function O:Auslassen(g)
  if beschaeftigt() then return end
  if g.eigen then
    ClickSendMailItemButton(g.anhang, true)
    return self:Aktualisieren()
  end
  if g.vorgemerkt then
    ns.Versand:VormerkungLoeschen(ns.Regeln.Platz(g))
    -- Ginge er sonst gleich über seine Kategorie wieder mit, wird er zusätzlich ausgelassen
    if not (g.kategorie and self.regel and self.regel.kategorien[g.kategorie]) then return self:Aktualisieren() end
  end
  self.ausgelassen = self.ausgelassen or {}
  self.ausgelassen[ns.Regeln.Platz(g)] = true
  self:Aktualisieren()
end

-- Rechtsklick in der Tasche, während der Brief schon voll ist: für die Folgebriefe merken. Das Spiel
-- meldet den Klick, bevor feststeht, ob der Gegenstand noch in den Brief ging, deshalb im nächsten Bild.
function O:TascheGeklickt(tasche, platz)
  if not (self.panel and self.panel:IsVisible()) or verteilen() or sammeln() then return end
  if not rechtsklickInDenBrief() or type(tasche) ~= "number" or type(platz) ~= "number" then return end
  C_Timer.After(0, function()
    if not (MailFrame and MailFrame:IsShown()) then return end
    local g, nr = ns.Versand:Vormerken(tasche, platz)
    if not g then return end
    if nr then
      if O.ausgelassen then O.ausgelassen[ns.Regeln.Platz(g)] = nil end
      O:Status(string.format(L.MSG_NEXT_LETTER, g.name or g.itemID, nr), "erfolg")
    else
      O:Status(string.format(L.ERR_NEVER_LISTED, g.name or g.itemID), "hinweis")
    end
    O:Aktualisieren()
  end)
end

-- Briefkasten geht auf. Forever meldet MAIL_SHOW mehrmals: Herausgenommenes und Meldung nur
-- beim ersten Mal pro Besuch zurücksetzen.
function O:Oeffnen()
  if not MailFrame then return end
  if not self.panel then self:Bauen() end
  ns.Versand:NamensfeldBeobachten()
  if not self.sitzung then
    self.sitzung = true
    self.ausgelassen = {}
    ns.Versand.folge = {}
    self.postfachGeprueft = false
    self:Status("", "hinweis")
    -- Ohne Empfänger (nur ein Char) erst einmal eingeklappt, mit Hinweis im Tooltip
    local keiner = #ns.Register:Empfaenger() == 0
    self.sitzungZu = not ns.db.autoOeffnen or keiner
    self.laschenHilfe = keiner and L.NO_CHARS_TOOLTIP or nil
  end
  -- Das Spiel stellt den Rechtsklick bei jedem Klick auf einen Reiter neu ein (auch bei MAIL_SHOW,
  -- das Forever mehrmals meldet). Danach gilt wieder O:Rechtsklick.
  if not self.reiterBeobachtet and hooksecurefunc and MailFrameTab_OnClick then
    self.reiterBeobachtet = true
    hooksecurefunc("MailFrameTab_OnClick", function()
      O:Rechtsklick()
      O:Zeile()
    end)
  end
  if not self.tascheBeobachtet and hooksecurefunc and C_Timer and C_Container and C_Container.UseContainerItem then
    self.tascheBeobachtet = true
    hooksecurefunc(C_Container, "UseContainerItem", function(tasche, platz) O:TascheGeklickt(tasche, platz) end)
  end
  self:Anker()
  self:Sichtbarkeit()
  -- Zur Sicherheit noch einmal im nächsten Bild, wenn das Postfenster sicher sichtbar ist
  if C_Timer and C_Timer.After then
    C_Timer.After(0, function()
      O:Rechtsklick()
      O:Aktualisieren()
    end)
  end
end

-- Viele Taschen-Ereignisse kurz hintereinander: nur einmal neu rechnen, und nur wenn sichtbar
local geplant = false
function O:Bald()
  if geplant or not (self.panel and self.panel:IsVisible()) then return end
  if not (C_Timer and C_Timer.After) then return self:Aktualisieren() end
  geplant = true
  C_Timer.After(0.2, function()
    geplant = false
    O:Aktualisieren()
  end)
end

-- Postfach sicher leer? Nicht, solange das Spiel es noch lädt oder ungelesene Post unterwegs ist.
local function postfachLeer()
  if not GetInboxNumItems or MailFrame.inboxBeingChecked then return false end
  return postImEingang() == 0 and not (HasNewMail and HasNewMail())
end

-- Leeres Postfach: einmal je Besuch von selbst zum Reiter "Send Mail", zu lesen gibt es ja nichts.
-- Liegt Post im Posteingang, bleibt er offen (Patrick, 24. Nov: „manchmal nur Post im Briefkasten,
-- die ich öffnen will“); im Einzelbrief legt der Rechtsklick dort trotzdem in den Brief
-- (O:Rechtsklick). 1.1.1 ist im Einzelbrief auch mit Post zum Reiter "Send Mail" gesprungen.
-- Nur wenn die Leiste offen ist: Wer sie eingeklappt hat, bekommt das Postfenster wie immer.
-- Kurz warten: Forever meldet MAIL_SHOW mehrmals und springt dabei selbst auf den Reiter "Inbox",
-- und die erste Meldung kann kommen, bevor die Post geladen ist. Danach wechselt Pigeon Post in
-- diesem Besuch nicht mehr von selbst, wer auf "Inbox" klickt, bleibt dort. Jede weitere Meldung
-- hält nur die Zahl der Briefe in der Zeile aktuell.
function O:PostfachPruefen()
  if not (self.panel and self.panel:IsVisible()) then return end
  self:Rechtsklick()
  self:Zeile()
  if sammeln() then self:Bald() end
  if self.postfachGeprueft or not (C_Timer and C_Timer.After) then return end
  self.postfachGeprueft = true
  C_Timer.After(0.3, function()
    if not (O.panel and O.panel:IsVisible()) or not postfachLeer() then return end
    O:ZumSendeReiter()
  end)
end

ns.Ereignis("MAIL_SHOW", function() O:Oeffnen() end)
ns.Ereignis("MAIL_INBOX_UPDATE", function() O:PostfachPruefen() end)
ns.Ereignis("MAIL_SEND_INFO_UPDATE", function() O:Bald() end)
ns.Ereignis("BAG_UPDATE_DELAYED", function() O:Bald() end)
ns.Ereignis("GET_ITEM_INFO_RECEIVED", function() O:Bald() end)

-- Im Tooltip jedes Gegenstands zeigen, in welche Kategorie Pigeon Post ihn einordnet
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, daten)
    if tip ~= GameTooltip or not daten or not ns.db or not ns.db.tooltip then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local ok, itemID = pcall(function() return daten.id end)
    if not ok or type(itemID) ~= "number" then return end
    local d = ns.Regeln.Daten(itemID)
    local kategorie = ns.Regeln.Kategorie(itemID, d)
    if kategorie then
      local text = L.TOOLTIP_PREFIX .. ns.KATEGORIE[kategorie].name
      if ns.db.nie[itemID] then text = text .. " " .. L.NEVER_SUFFIX end
      tip:AddLine(text, F.akzent[1], F.akzent[2], F.akzent[3])
    end
  end)
end
