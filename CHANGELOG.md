# Änderungen in Sku-Ever

Neueste Version zuerst. Jede neue Version erhöht die Nummer um 0.01. Ab 0.29 beginnt jede Version mit einer Kurzfassung; danach steht zu jeder Änderung, was sich ändert und wie es umgesetzt ist.

## Sku-Ever 1.13 (01.01.2027)

### Kurzfassung
- Behoben: Die Route zur Wache von Theramore im Magierturm (Quest "Die Rückkehr des Königs?", Marschen von Dustwallow) endete eine Etage zu tief und führte über eine enge Wendeltreppe, an der man am Geländer hängen blieb. Jetzt endet die Route oben bei Jaina, und die Treppe hat Zwischenpunkte. Das ist Engine 19.9.
- Im Spiel getestet: Die Route vom Fuß des Turms bis zur Wache läuft ohne Stillstand durch. Eine Route von einer anderen Etage des Turms aus ist noch nicht geprüft.

### Magierturm von Theramore
Was: Die Wache hat in den Wegedaten zwei Knoten übereinander, einen auf der Etage unter Jaina und einen oben. Die Engine nahm bei diesem Ziel die untere. Außerdem verband sie zwei Punkte der Wendeltreppe mit einer einzigen langen Geraden; in einem Spielprotokoll stand der Charakter dort rund 50 Sekunden am Geländer fest.
Wie: Für die Wache ist die Etage jetzt festgelegt (die bestehende Liste der Etagenkorrekturen in EngineRoute.lua). Für die Treppe setzt die Engine drei Wegpunkte aus dem Netz als Zwischenpunkte ein, so wie schon bei der Treppe zum Greifenmeister in Sturmwind. Der Vergleich der Korrekturliste nutzt jetzt den deutschen oder den englischen Namen; vorher galt nur der deutsche.
Grenzen: Nur diese Wache und diese Treppe sind betroffen. Die Wegedaten und Skus eigene Routen sind unverändert. Ob es im Turm weitere enge Stellen gibt, ist nicht geprüft.

### Downloads
- Sku-Ever-1.13.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu (EngineRoute.lua, Engine_Index.lua, Versionsnummer).
- Alle SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.12.

## Sku-Ever 1.12 (31.12.2026)

### Kurzfassung
- Behoben: Ziele, deren Name Anführungszeichen enthält, fehlten in den Ziellisten der Engine. Betroffen waren 42 Ziele in 11 Gebieten, zum Beispiel "Übelwind" Bennic (Quest "Das kriminelle Element" auf der Insel Zephras) und Kenneth "Kirby" Millstead. Sie stehen jetzt in den Listen und sind per Route erreichbar. Das ist Engine 19.8.
- Im Spiel getestet: "Übelwind" Bennic wird gefunden und erreicht. Die übrigen ergänzten Ziele sind im Spiel noch nicht einzeln geprüft.

### Ziele mit Anführungszeichen im Namen
Was: Beim Bau der Ziellisten wurde jede Zeile übersprungen, deren Name ein maskiertes Anführungszeichen enthält. Das Skript, das die Quest-Markierungen setzt, hatte denselben Fehler. Dadurch fehlten die Ziele ganz, und bei Quests wie "Das kriminelle Element" kam man nicht zum Anführer.
Wie: Die Bau-Skripte lesen solche Namen jetzt richtig. In den Spielordner wurden nur die fehlenden 42 Zeilen ergänzt, bestehende Einträge und ihre Quest-Markierungen bleiben unverändert. Gebiete: Zephras, Hyjal, Flusslande, Elwynn/Sturmwind, Ashenvale, Mulgore, Tanaris/Silithus, Tausend Nadeln, Alteracgebirge/Arathihochland/Vorgebirge von Hillsbrad, Schlingendorntal, Eisenschmiede/Dun Morogh/Loch Modan/Sumpfland.
Grenzen: Sku-eigene Routen und Wegpunkte sind unverändert.

### Downloads
- Sku-Ever-1.12.zip (nur die Versionsnummer), Sku-Ever-Spielordner.zip, SkuPacks.zip und die ZIPs SkuEngineEK, HY, KA, KM, KS, KT, NB, RG, SV, ZE und ZW sind neu.
- Die übrigen SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.11.

## Sku-Ever 1.11 (30.12.2026)

### Kurzfassung
- Behoben: Beim Fliegen mit dem Greifenmeister sagte Sku bei jedem Zonenwechsel "Ihr macht das zu schnell" an, meist doppelt. Im Flug wird diese Meldung jetzt nicht mehr vorgelesen.
- Behoben: Quest "Geschrumpfte Riesen" (und "Schon wieder geschrumpfte Riesen") in Feralas hatte kein Questziel. Die geschrumpften Kreaturen hatten in den Daten keinen Ort. Jetzt sind ihre Orte eingetragen.
- Beides ist im Spiel noch nicht getestet. Die Syntax der Dateien ist geprüft.

### Taxiflug: Meldung "Ihr macht das zu schnell"
Was: Beim Zonenwechsel im Flug meldet das Spiel selbst seinen Kanal Allgemein ab und neu an, und der Server drosselt das mit "Ihr macht das zu schnell" (Fehler 543). Im Fluglog belegt: Die Meldung kam bei jedem Zonenwechsel, 2 bis 4 Sekunden danach. Sku hat sie vorgelesen. Jetzt bleibt sie im Taxiflug stumm, außerhalb des Fluges ist sie weiter hörbar.
Wie: SkuCore/UIErrors.lua, früh in UIErrorEventHandler, nur auf WoW Forever.
Grenzen: Die Ursache liegt im Spiel, nicht in Sku. Es fällt nur das Vorlesen weg. Die Fehlernummer 543 ist nur aus dem Log belegt.

### Quest "Geschrumpfte Riesen" in Feralas
Was: Das Ziel der Quest sind Schrumpfüberreste, die von den geschrumpften Kreaturen kommen. Diese hatten in Skus geladenen Daten keinen Ort, deshalb gab es kein Ziel. Betroffen sind die Quests 7003 und 7725. Die Riesen sind die Klippenriesen im Nordwesten von Feralas, etwa bei 39,3 / 22,9.
Wie: SkuDB/assets/creatures_fixes.lua, fünf Einträge (14603, 14604, 14638, 14639, 14640) mit den Orten aus Skus Era-Daten.
Grenzen: Im Spiel nicht geprüft, ob das Ziel jetzt im Questmenü erscheint.

### Downloads
- Sku-Ever-1.11.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.10.

## Sku-Ever 1.10 (29.12.2026)

### Kurzfassung
- Behoben: viele Fehlermeldungen und blockierte Aktionsleisten im Kampf, wenn Questie installiert ist.
- Behoben: In Instanzen ließ sich das Fenster von Lehrern nicht bedienen. Bei Händlern ist dieselbe Stelle abgesichert.
- Die Lösung für die Aktionsleisten ist im Spiel beim Umschalten der Leistenseite geprüft, noch nicht im Kampf. Lehrer und Händler sind noch nicht im Spiel getestet.

### Aktionsleisten
Was: Questie zeigt nach jedem Laden eine Sprechblase zu seinem umgebauten Reisetagebuch, bis man sie wegklickt. Solange sie offen war, wurden die Aktionsleisten des Spiels beim Wechsel der Leistenseite oder der Zone gestört. Im nächsten Kampf kamen dann Fehlermeldungen in Serie. Sku markiert diese Einführungshinweise von Questie jetzt beim Laden als gelesen. Sonst ändert Sku an Questie nichts.
Wie: tMarkQuestieHintsSeen in SkuCore/actionPageForever.lua setzt Questie.db.global.journeyHintsSeen.

### Lehrer und Händler in Instanzen
Was: Das Spiel hält Namen von Figuren in Instanzen geheim. Sku kam beim Lehrer damit nicht zurecht und baute das Menü nicht auf. Jetzt steht dort eine allgemeine Bezeichnung statt des Namens.
Wie: Prüfung mit Sku.IsSecret in SkuCore/trainerForever.lua und SkuCore/merchantForever.lua.

### Downloads
- Sku-Ever-1.10.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.09.

## Sku-Ever 1.09 (29.12.2026)

### Kurzfassung
- Die Taste für das nächste Questziel (Alt H) ist in Instanzen abgeschaltet und sagt dort "In Instanzen nicht verfügbar".
- "Questziel" wird in Instanzen nicht mehr an den Gegnernamen angehängt.
- Aktuelle Quests sind in Instanzen immer alphabetisch sortiert, die Sortierung lässt sich dort nicht verstellen.
- Behoben: Strg Umschalt F3 (Fehlersuche) konnte das Spiel aufhängen. Die Taste ist ab Werk nicht mehr belegt.
- Nur außerhalb des Spiels geprüft, noch nicht im Spiel getestet.

### Instanzen
Was: Als Instanz zählen Dungeon, Schlachtzug, Schlachtfeld und Arena. Dort gibt es keine Spielerposition, und das Spiel hält die Gegnernamen geheim. Alt H führte deshalb zu Fehlern und suchte Gegner aus der offenen Welt. Alle eigenen Einstellungen bleiben gespeichert und gelten draußen wieder.
Wie: Sku.InInstance in Core.lua, benutzt in SkuQuest/QuestTarget.lua, SkuQuest/Options.lua und SkuMob/Core.lua. Der Vergleich mit dem Zielnamen in Alt H verträgt jetzt auch außerhalb von Instanzen geheime Namen.

### Fehlersuche (Strg Umschalt F3)
Was: Mit eingeschalteter Ausgabe im Chat las Sku die eigenen Fehlersuche-Zeilen vor, und jedes Vorlesen erzeugte neue Zeilen, ohne Ende. Jetzt stehen diese Zeilen nur noch im Chatfenster des Spiels und werden von Sku nicht mehr vorgelesen.
Wie: dprint in Core.lua, SkuChat:DEFAULT_CHAT_FRAME_AddMessage in SkuChat/Core.lua.
Grenzen: Die Vorgabe ohne Taste gilt für neue Profile. Wer die Taste schon hat, behält sie und kann sie im Menü für die Tasten löschen.

### Downloads
- Sku-Ever-1.09.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.08.
- Nach dem Update genügt /reload.

## Sku-Ever 1.08 (28.12.2026)

### Kurzfassung
- Behoben: Mit Questie 12.22 fehlten die Questie-Einstellungen unter Addons, AddOn-Einstellungen. Questie hat dort keine AceConfig-Tabelle mehr, deshalb fand Sku nichts zum Anzeigen. Jetzt liest Sku Questies neue Einstellungsdaten direkt und zeigt alle Reiter wieder an.
- Behoben: Im Menü Addons, Questie sagte "Chatmitteilungen" nie, ob es an oder aus ist. Jetzt gibt es "Chatmitteilungen", "Gruppe" und "Schlachtzug" als Ein/Aus-Schalter, die ihren Zustand im Namen tragen. Die fünf Schalter darunter (Quest angenommen, abgebrochen, Fortschritt, abgeschlossen, Gegenstände) zeigen jetzt ebenfalls "Ein" oder "Aus".
- Im Spiel getestet: das Questie-Menü (Chatmitteilungen, Gruppe, Schlachtzug, Schalter). Die Ansicht in AddOn-Einstellungen ist nur außerhalb des Spiels mit Questies echten Daten geprüft. Ob Questie dann wirklich in Gruppe oder Schlachtzug mitteilt, ist nicht geprüft. Questie sendet nur, solange man in einer Gruppe oder einem Schlachtzug ist.

### Questie in AddOn-Einstellungen
Was: Questie 12.22 zeichnet seine Einstellungen mit eigenen Daten statt mit AceConfig. Der Eintrag Questie fehlte deshalb in Addons, AddOn-Einstellungen. Jetzt erscheinen alle Reiter. Unterstützt sind Ein/Aus, Auswahllisten (auch Schieberegler als Stufenliste), Textfelder und Knöpfe. Zusammengehörige Auswahlpunkte sind eine Auswahl. Gesperrte Einträge stehen als "inaktiv" im Menü, Farbwähler als "nicht unterstützt". Scheitert das Speichern, sagt Sku es an.
Wie: SkuCore/addonOptions.lua, neuer Abschnitt "Questie native-options adapter". Greift nur, wenn Questie keine eigene AceConfig-Tabelle mehr hat. Ältere Questie-Versionen laufen unverändert.
Grenzen: Farbwähler gehen nicht. Nur WoW Forever geprüft.

### Questie-Menü: Zustand von Chatmitteilungen, Gruppe und Schlachtzug
Was: Das Auswahlmenü für die Kanäle sagte den Zustand nicht an, der Cursor stand beim Öffnen immer auf "Aus". Jetzt sind "Chatmitteilungen", "Gruppe" und "Schlachtzug" Ein/Aus-Einträge wie die anderen Schalter in Sku ("Gruppe;Ein"). Enter schaltet um, man bleibt stehen und hört den neuen Zustand. Gruppe an und Schlachtzug an ergibt Questies Wert "beides"; beide aus ergibt "aus". Schaltet man "Chatmitteilungen" aus und wieder ein, kommt der zuletzt gewählte Kanal zurück, sonst "Gruppe".
Wie: SkuCore/Options.lua (SkuCore:QuestieMenuBuilder), SkuOptions:MakeToggleNode. Der zuletzt gewählte Kanal steht in SkuCore, QuestieAnnounceChannel.
Grenzen: Wirkt auf alle Clients mit Questie, getestet nur auf WoW Forever.

### Downloads
- Sku-Ever-1.08.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.07.
- Nach dem Update genügt /reload.

## Sku-Ever 1.07 (27.12.2026)

### Kurzfassung
- Neu im Schnellmenü, ganz unten: "Sku Standard für Zielansagen einstellen". Einmal Enter stellt alles, was beim Anvisieren gesagt wird, auf eine erprobte Einstellung, in Sku und im Spiel.
- Danach gilt: Name und Stufe bei Gegnern, keine Spielernamen beim Zielwechsel, und das Leben des Ziels als Zahl, die in Zehnerschritten mitläuft.
- Nur WoW Forever. Außerhalb des Spiels geprüft, noch nicht im Spiel getestet.

### Sku Standard für Zielansagen einstellen
Was: Der Punkt setzt die ganze Ziel Ansage (im Kampf, nicht im Kampf, auf Abfrage), die weiteren Zieloptionen und im Spiel die Kampfansagen: an, ohne Zielnamen, Leben des Ziels alle 10 Prozent. Er hilft auch, wenn trotz ausgeschalteter Ziel Ansage weiter Spielernamen kommen: Die spricht dann das Spiel selbst ("Zielname ansagen"), und dafür gab es in Sku keinen Schalter mehr. Die Taste "Ziel ansagen" kommt auf Plus (Haupttastatur). Eine andere Taste, die dort lag, wird zur zweiten Taste. Ist Plus schon belegt, bleibt die Belegung, und Sku sagt es.
Wie: SkuMob/Options.lua (SkuMob.TA:ApplySkuStandard), Menüpunkt in SkuZOptions/Core.lua.
Grenzen: Der Punkt überschreibt die eigenen Einstellungen zur Zielansage ohne Rückfrage, für das ganze Profil. Im Kampf geht er nicht, das sagt Sku dann. Stimmen, Tempo, Lautstärke und die weiche Zielerfassung bleiben, wie sie sind.

### Downloads
- Sku-Ever-1.07.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.06.
- Nach dem Update genügt /reload.

## Sku-Ever 1.06 (27.12.2026)

### Kurzfassung
- Behoben: Wer bei laufender Route nur nachsah, wie weit ein anderes Ziel ist ("Route" oder "Nahe Route" einer Quest, "Nahe Routen" eines Wegpunkts), und das Menü ohne Auswahl schloss, verlor seine Route am nächsten Punkt mit "Route folgen beendet". Jetzt läuft sie weiter.
- Behoben: Die Taste "Zu Einheit drehen" fand einen Gegner, der schon vor dir stand, oft nicht und drehte dich von ihm weg. Jetzt findet sie ihn.
- Neu im Installer: AtlasLoot Continued 13392 (WoW Forever), 13391 (Anniversary) und 13389 (Classic Era).
- Beide Behebungen sind im Spiel getestet, noch auf dem Stand 0.93, nicht mit 1.05 zusammen. Nur WoW Forever.

### Routenlisten ansehen, ohne die laufende Route zu beenden
Was: Die Listen "Route" und "Nahe Route" (Questmenü unter Ziel, Annahme und Abgabe, auch in der Questdatenbank) und "Nahe Routen" eines Wegpunkts schrieben schon beim Ansehen in die Daten der laufenden Route. Jetzt merken sie sich das Ziel unter dem Cursor getrennt; erst Enter startet die neue Route, wie bisher mit "aktuelles folgen beendet". Enter auf "liste leer" tut nichts, die Route läuft weiter. Mitbehoben: "Auswählen" nach "Nahe Routen", die Listen "Letzte", "Alle aktueller Kontinent" und "Aktuelle Karte Entfernung mit Auto" konnten ein vorher nur angesehenes Ziel starten, und der Leichenlauf konnte das Ziel einer früheren Route übernehmen, wenn es keinen Weg zur Leiche gab.
Wie: SkuNav/Options.lua und SkuQuest/Options.lua (Merkzettel SkuNav.menuRoute, übernommen von SkuNav:TakeMenuRoute in SkuNav/Core.lua). Die alte Sicherung, die eine überschriebene Route zurückholen sollte (BackupFollowState) und nicht immer griff, ist ausgebaut, ebenso die Absicherung dagegen in SkuNav/Detour.lua.
Grenzen: Im Spiel getestet sind "Route" ansehen mit Escape bei laufender Engine-Route, "Route" und "Nahe Routen" mit Enter und der Engine-Eintrag einer Quest. Nicht im Spiel gesehen: "Nahe Route" der Quest, "Nahe Routen" mit Escape, "Auswählen" und "Letzte" nach einem angesehenen Ziel.

### Zu Einheit drehen
Was: Die Taste (SKU_KEY_TURNTOUNIT1, Ziel ab Werk "target") dreht dich, bis die Namensplakette des Ziels ins Bild kommt. Ein Gegner, der schon im Bild ist, muss dafür einmal hinaus und wieder hinein. Die Suche drehte bei der Vorgabe des Spiels (cameraYawMoveSpeed 180) nur etwa 270 Grad und fand ihn dann nicht. Jetzt dreht sie gut einen vollen Kreis.
Wie: SkuCore/turnToUnit.lua, Suchzeit aus cameraYawMoveSpeed (400 Grad, mindestens 1,5 und höchstens 4 Sekunden, geteilt durch die eingestellte Geschwindigkeit).
Grenzen: Die Drehung zu einem Gegner hinter dir dauert einen Hauch länger als bisher. Im Spiel getestet mit einer Jägerin: 18 Suchen, alle fanden den Gegner, danach sofort schießen ging.

### Downloads
- Sku-Ever-1.06.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 1.05.
- Der Installer bringt neuere Fassungen von AtlasLoot Continued mit: 13392 für WoW Forever, 13391 für Anniversary, 13389 für Classic Era. Die Stellen, die Sku von AtlasLoot nutzt, sind gleich geblieben (im Code nachgelesen, nicht im Spiel geprüft). AtlasLoot öffnet nach dem Update beim ersten Einloggen einmal sein Fenster "What's new".
- Nach dem Update WoW neu starten, damit auch die neue AtlasLoot-Fassung sicher ganz geladen wird. Für Sku allein genügt /reload.

## Sku-Ever 1.05 (27.12.2026)

### Kurzfassung
- Quests aus dem Datenpaket, deren Geber oder Abgabe-NPC in Skus Tabelle keinen Ort hatte, zeigen jetzt einen Ort im Questbuch. Beispiel: "Der Kopf des Hexendoktors" (Abgabe bei Erzmagier Lan'dalock in Dalaran) hatte keine Abgabe.
- Betroffen waren sieben NPCs: Erzmagier Lan'dalock, Groundskeeper Lomar, Minor Manifestation of Water, Mor'vek, Deathstalker Agent, Sulhasa und Griniblix the Spectator.
- Im Spiel bestätigt für "Der Kopf des Hexendoktors". Die übrigen sechs NPCs sind nicht einzeln geprüft. Nur WoW Forever. Wer 1.04 hat: nach dem Update neu starten oder /reload.

### Orte für Quest-NPCs ohne Spawn
Was: Skus Tabelle führt einige NPCs nur als Platzhalter ("[UNUSED] ...") ohne Ort. Das Datenpaket ergänzt Sku nur dort, wo Sku nichts hat, und lieferte Orte nur für Gebiete, die Sku nicht kennt. Quests, die bei so einem NPC beginnen oder enden, hatten deshalb im Questbuch keinen Geber oder keine Abgabe. Jetzt trägt das Datenpaket für diese sieben NPCs die Orte aus Questie Forever nach.
Wie: SkuPacks/DataPack_ForeverQuests.lua (Abschnitt npcSpawns, sieben Zeilen neu, alles andere unverändert). Der Lader füllt sie nur in eine leere Spawn-Tabelle. Die Nachbearbeitung läuft beim Bau des Datenpakets mit (navpack/mk_npcspawnfill.py) und betrifft nur Geber und Abgabe-NPCs des Pakets, keine Platzhalter allgemein.
Grenzen: Nur Quests des Datenpakets. NPCs, die Questie Forever selbst ohne Ort führt, bleiben ohne Ort.

### Downloads
- Sku-Ever-1.05.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu.
- Die übrigen ZIPs und der Installer sind unverändert gegenüber 1.04.

## Sku-Ever 1.04 (26.12.2026)

### Kurzfassung
- Strg+Z (nächsten unbesuchten Wegpunkt gleichen Namens wählen) geht jetzt auch bei Engine-Zielen.
- Questbuch und Quest-Töne zeigen in WoW Forever keine Quests mehr, die es in Forever nicht gibt (Skus Daten stammen aus TBC/Lichking). Ein Menüschalter erlaubt, das abzuschalten.
- Fehlerbehebung beim Tod (Weg zur Leiche): Nach einer Engine-Route brach Skus Leichenlauf mit dem Fehler "Core.lua:2741: attempt to index field '?' (a nil value)" ab, die Wegpunkte zur Leiche fehlten.
- Alles ist im Spiel noch nicht getestet. Wer 1.03 hat: nach dem Update neu starten oder /reload. Nur WoW Forever.

### Strg+Z bei Engine-Zielen
Was: Nach einem Engine-Ziel (Eintrag "Name;Art;Engine" aus Umschalt+F9 oder eine Engine-Route aus Umschalt+F10) wählt Strg+Z jetzt den nächsten nicht besuchten Engine-Spawn desselben Namens, auch im Auto-Weiter-Modus. Hat Sku selbst einen Wegpunkt dieses Namens, gewinnt der nähere von beiden, bei Gleichstand Sku. Besucht ist der Spawn, an dem man stand (bis 15 Yard), als man die Taste drückte; es gelten Skus Einstellungen für "besucht merken" und Ablaufzeit. Reichweite wie die Routenlisten.
Wie: SkuNav/EngineRoute.lua (Umhüllung von GetClosestWaypointFromBaseName und SelectWP). Skus Core.lua bleibt unverändert. Der gewählte Spawn wird erst beim Auswählen ein temporärer Wegpunkt.
Grenzen: Wie bei Sku wird der Wegpunkt nur gewählt, es startet keine neue Engine-Route. Engine-Ziele, die nach Skus Namensschema ("Name;Rolle;Gebiet;…") benannt sind, nimmt die Taste noch nicht mit. Nur im Offline-Test geprüft (Elwynn, sechs verschiedene Spawns nacheinander), im Spiel nicht.

### Quests, die es in Forever nicht gibt
Was: Im Questbuch (verfügbare Quests) und bei den Quest-Hinweistönen fehlen Quests, die Questie Forever nicht kennt. Questie ist die Quelle (QuestieDB.QuestPointers), es gibt keine eigene Liste, ein Questie-Update wirkt also von selbst. Bei Zweifel wird angezeigt: Questie fehlt oder ist noch nicht fertig geladen, oder die Tabelle ist unplausibel klein. Im Quest-Menü gibt es den Schalter "Quests ausblenden, die es in Forever nicht gibt" (Standard an).
Wie: SkuQuest/Options.lua, neue Funktion SkuQuest:IsQuestNotInForever neben der bestehenden Questie-Prüfung in GetUnsortedAvailableQuestsTable.
Grenzen: Eine Quest, die es im Spiel gibt, die Questie aber nicht kennt, wird ebenfalls ausgeblendet (Schalter aus = wie vorher). Im Spiel nicht getestet, ob die Questie-Tabelle zur Laufzeit gefüllt ist. Nach dem Umschalten des Schalters /reload.

### Weg zur Leiche (Fehlerbehebung)
Was: Starb man nach einer Engine-Route (Beispiel: Tanaris, Route zu einem Questgeber), brach Skus Leichenlauf mit "SkuNav/Core.lua:2741: attempt to index field '?' (a nil value)" ab. Die Leiche wurde nicht angesagt, und der Engine-Weg zur Leiche (Engine 19.2) startete nicht. Ursache: Sku behält nach dem Beenden der Route deren letzten Punkt als Ziel und liest ihn als Ziel des Leichenlaufs.
Wie: SkuNav/EngineRoute.lua (Engine 19.7): Solange man Geist ist, bleibt nach dem Beenden einer Route kein Routenziel zurück, und ohne laufende Route wird das alte Ziel vor Skus Leichenlauf gelöscht. Skus Code bleibt unverändert.
Grenzen: Offline mit dem Leichenweg-Test geprüft (mit und ohne laufende Route genau ein Start), im Spiel nicht.

### Downloads
- Sku-Ever-1.04.zip und Sku-Ever-Spielordner.zip sind neu.
- Die übrigen ZIPs und der Installer sind unverändert gegenüber 1.03.

## Sku-Ever 1.03 (25.12.2026)

### Kurzfassung
- Neu für WoW Forever: Das Sammlungsfenster (Taste P) ist jetzt mit Sku bedienbar. Es hat Menüs für Reittiere, Haustiere, Spielzeugkiste und Transmog-Schrank, in Forever auch für Erbstücke, sobald das Spiel den Reiter anbietet.
- P ist jetzt in Skus Standard-Tastenbelegung die Sammlung (bisher das Zauberbuch, das in Sku kein Menü hat). Bei bestehenden Charakteren setzt Sku P einmal beim Anmelden, wenn dort noch nichts oder das Zauberbuch liegt. Eine andere Belegung bleibt unangetastet.
- Wer 1.02 hat: nach dem Update neu starten oder /reload. Nur WoW Forever.

### Sammlungsfenster
Was: Reittiere und Haustiere: Liste in der Reihenfolge des Spiels, rufen oder entlassen, Favorit, auf den Cursor nehmen (für die Aktionsleiste), Filter "Gesammelt" und "Nicht gesammelt". Neue Tiere werden vor dem Rufen ausgepackt. Wenn etwas nicht geht, sagt Sku den Grund. Spielzeugkiste: Liste, Favorit, Cursor, Filter, Abklingzeit. Erbstücke: in die Tasche holen, aufwerten, Filter, "Nur meine Klasse". Transmog-Schrank: die Kategorien mit der Zahl gesammelter Aussehen (nur Lesen). Umschalt+Runter liest den Tooltip, bei Reittieren und Haustieren aus dem Tooltip des Spiels, wenn das Journal keinen Text liefert. /skusammlung öffnet das Fenster, /skusammlung diag prüft alle benutzten Spielfunktionen.
Wie: neue Datei SkuCore/collectionsForever.lua, eingehängt in SkuCore/Core.lua (drei Einträge für CollectionsJournal) und Sku.toc. Das Menü wird aus der Spiel-API gebaut, nicht aus Blizzards Fenster.
Grenzen: Im Spiel getestet sind die Reiter Reittiere, Haustiere, Spielzeugkiste und Transmog-Schrank beim Öffnen, Durchgehen, bei Zahlen, Filtern und Tooltips. Nicht im Spiel getestet sind Reittier rufen, Favorit, auf den Cursor nehmen und Erbstücke (der Reiter fehlt im Forever-Fenster des Testers). Spielzeug benutzen funktionierte beim Tester nicht; ob das am Spielzeug oder am Aufruf liegt, ist offen. Anprobieren und Sets im Transmog-Schrank gibt es nicht.

### Taste P
Was: Die Standard-Tastenbelegung (erster Start eines Accounts und "Alles zurücksetzen") legt die Sammlung auf P. Beim Anmelden setzt Sku die Taste einmal pro Charakter, nur wenn die Sammlung noch keine Taste hat und P frei ist oder noch beim Zauberbuch liegt, nie im Kampf. Danach fasst Sku die Belegung nicht wieder an. Die Readmes zur Standardbelegung (DE, EN, FR) nennen P.
Wie: SkuCore/collectionsForever.lua (Umhüllung von ResetBindings, Anmelde-Hilfe).
Grenzen: Skus Standardtabelle für die anderen Spiele bleibt unverändert.

### Downloads
- Sku-Ever-1.03.zip und Sku-Ever-Spielordner.zip sind neu.
- Die übrigen ZIPs und der Installer sind unverändert gegenüber 1.02.

## Sku-Ever 1.02 (24.12.2026)

### Kurzfassung
- Behoben: Bei manchen Questzielen (zum Beispiel Glitzerfinder Narf in der Mine von Nordhain) endete Skus Weg etwa 100 Meter vor dem Ziel, und die Engine bot keinen eigenen Weg an. Jetzt steht für solche Ziele der Engine-Eintrag in der Liste (Engine 19.6).
- Wer 1.01 hat: /reload reicht. Nur WoW Forever.

### Ziele ohne Weg bei Sku
Was: Ein Sku-Wegpunkt mit gleichem Namen blendete bisher den Engine-Eintrag aus, weil er als doppelt galt. Hat dieser Wegpunkt aber keine eigenen Verbindungen und liegt kein verlinkter Wegpunkt höchstens 30 Yard daneben, läuft Sku nur zum nächsten verbundenen Punkt und dann geradeaus. Dann bleibt der Engine-Eintrag jetzt in der Liste. Skus Routen sind unverändert.
Wie: SkuNav/EngineRoute.lua, Engine 19.6 (tSkuReaches).
Grenzen: Im Spiel bestätigt für Glitzerfinder Narf (Quest "Das große Ganze"). Wie viele weitere Ziele dadurch zusätzlich in den Listen stehen und ob die Listen langsamer werden, ist nicht gemessen.

### Downloads
- Sku-Ever-1.02.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu.
- Die übrigen ZIPs und der Installer sind unverändert gegenüber 1.01.

## Sku-Ever 1.01 (23.12.2026)

### Kurzfassung
- Neu: Neue Wegedaten für Mount Hyjal, Flusslande, Sengende Schlucht und Sumpfland (Engine 19.4).
- Behoben: Im Hinterland führte die Route zur Schamanenlehrerin Maret Firetend auf die falsche Etage, ein Dach über der Lehrerhalle, wo man nicht mehr wegkam. Jetzt endet sie auf der Etage der anderen Lehrer (Engine 19.5).
- Wer 0.99 hat: /reload reicht. Nur WoW Forever.

### Neue Wegedaten
Was: Die Wegedaten für Mount Hyjal, Flusslande, Sengende Schlucht und Sumpfland sind auf dem Stand vom 21.12.2026 (Daten von Broesel33, WoW_NavigationData, Commit 6db62f5). Die Ziellisten dieser Gebiete sind neu gebaut.
Wie: SkuEngineHY, SkuEngineRG, SkuEngineBS, SkuEngineZW und SkuPacks/Engine_Index.lua.
Grenzen: Nur am Rechner geprüft, im Spiel noch nicht. In rund 1700 Testrouten dieser vier Gebiete gingen in Hyjal 8 und in Flusslande 6 verloren: In Hyjal fehlt ein Startpunkt (Unterworfener Assistent), in Flusslande ist ein Ziel (Küstenkriecher) nicht mehr erreichbar. Sengende Schlucht und Sumpfland zeigten keinen Unterschied. In Flusslande und Sengender Schlucht gibt es etwas weniger als Questziel markierte Einträge als vorher (8213 auf 7989 und 2228 auf 2201).

### Hinterland: Maret Firetend
Was: Maret steht an einer Stelle, an der die Wegedaten zwei Etagen kennen. Die Engine nahm die obere, eine nur 0,2 Yard dünne Fläche über der Halle. Jetzt wird für sie die Etage der anderen Lehrer genommen. Alle anderen Ziele verhalten sich wie vorher.
Wie: SkuNav/EngineRoute.lua, Engine 19.5, Tabelle FLOOR_FIXES.
Grenzen: Am Rechner geprüft, im Spiel noch nicht. Dass die untere Etage die richtige ist, folgt aus den Wegedaten, bestätigt ist es nicht. Andere Ziele mit zwei Etagen in alten Gebieten sind nicht angepasst.

### Downloads
- Sku-Ever-1.01.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip, SkuEngineBS.zip, SkuEngineHY.zip, SkuEngineRG.zip und SkuEngineZW.zip sind neu.
- Die übrigen SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.99.

## Sku-Ever 0.99 (21.12.2026)

### Kurzfassung
- Neu: Erweiterte Filterfunktionen in Berufefenstern ergänzt.
- Geändert: Die Frage beim Quest-Abbrechen sagt jetzt, welche Taste was tut.
- Nur WoW Forever. Enthält alles aus 0.98.

### Erweiterte Filterfunktionen in Berufefenstern
Was: Im Berufefenster gibt es jetzt den Knopf „Filter“. Darin liegen „Filter Ressourcen vorhanden“ und je ein Schalter für orange, gelb, grün und grau. Enter schaltet ihn um: an heißt eingeblendet, aus heißt ausgeblendet. Ab Werk sind alle Stufen an. Das gilt je Charakter und je Beruf. Der Schalter „Filter Graue Rezepte ausblenden“ aus 0.98 geht darin auf; wer Grau ausgeblendet hatte, hat grau jetzt auf aus.
Wie: SkuCore/professionsForever.lua, Einstellung hiddenRecipeDifficulty.

### Quest abbrechen
Was: An die Frage wird „Mit Enter abbrechen, mit Escape die Quest nicht abbrechen.“ angehängt, bei mehreren Quests „die Quests“. Das gilt für eine Quest, alle Quests eines Gebiets und alle Quests.
Wie: SkuQuest/Core.lua, tAbandonQuestion.

### Downloads
- Sku-Ever-0.99.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.98.

## Sku-Ever 0.98 (21.12.2026)

### Kurzfassung
- Neu: Im Berufe-Fenster gibt es den Schalter "Filter Graue Rezepte ausblenden". Rezepte ohne Skillgewinn verschwinden aus der Liste.
- Behoben: Manche Ziele, zum Beispiel das Havarierte Ruderboot in Feralas, hatten "keine Route gefunden", obwohl ein Weg existiert. Jetzt endet die Route am nächsten Wegpunkt.
- Wer 0.97 hat: /reload reicht. Nur WoW Forever.

### Berufe-Fenster: Graue Rezepte ausblenden
Was: Unter "Filter Ressourcen vorhanden" steht der neue Schalter. Enter schaltet um, der Cursor bleibt stehen. Mit dem Filter verschwinden graue Rezepte und Kategorien, die dadurch leer werden. Der Schalter ist standardmäßig aus und wird pro Charakter und Beruf gemerkt.
Wie: SkuCore/professionsForever.lua.
Grenzen: Im Spiel an Lederverarbeitung geprüft. Ob die Einstellung nach /reload erhalten bleibt, ist noch nicht bestätigt.

### Ziele ohne Wegpunkt in der Nähe
Was: Hat ein Ziel keinen Wegpunkt direkt an seiner Stelle und auch keine Bodenhöhe genau dort (zum Beispiel ein Boot am Ufer), endet die Route jetzt am nächsten Wegpunkt, bis 15 Yard vom Ziel. Ziele mit Wegpunkt oder Bodenhöhe ändern sich nicht.
Wie: SkuNav/EngineRoute.lua, Engine 19.3.
Grenzen: Im Spiel bestätigt für das Ruderboot in Feralas (Quest 4125). In 600 zufälligen Zielen von Feralas hat sich keine bestehende Route geändert, drei Ziele sind neu erreichbar. Andere Gebiete sind nicht einzeln nachgeprüft.

### Downloads
- Sku-Ever-0.98.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu.
- Die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.97.

## Sku-Ever 0.97 (20.12.2026)

### Kurzfassung
- Behoben: Wer in einem neuen Gebiet mit laufender Route gestorben ist, bekam nur die Luftlinie zur Leiche. Jetzt kommt auch dann die Route zur Leiche.
- Wer 0.96 hat: /reload reicht. Nur WoW Forever.

### Weg zur Leiche
Was: In den neuen Gebieten führt Sku dich als Geist auf einer Route zu deiner Leiche, auch wenn beim Tod noch eine andere Route lief.
Wie: SkuNav/EngineRoute.lua, Engine 19.2.
Grenzen: Ohne Spiel nachgestellt und geprüft. Ein neuer Tod mit laufender Route ist im Spiel noch nicht bestätigt.

### Downloads
- Sku-Ever-0.97.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu.
- Die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.96.

## Sku-Ever 0.96 (20.12.2026)

### Kurzfassung
- Geändert: „Dringlichkeit bei wenig Leben“ der Gruppenansage hat jetzt fünf statt drei Stufen, von sehr ruhig bis extrem.
- Behoben: Bei sehr wenig Leben wurde die Nummer so kurz und leise gesprochen, dass sie untergehen konnte. Jetzt bleibt sie deutlich.
- Wer 0.95 hat: /reload reicht. Nur WoW Forever. Enthält alles aus 0.95.

### Fünf Stufen der Dringlichkeit
Was: Monitor > Gesundheit und Ressourcen > „Gruppen Gesundheit Sku Stimme“ > „Dringlichkeit bei wenig Leben“.
- Stufe 1, sehr ruhig: leise, tief und mit langen Pausen.
- Stufe 2, ruhig.
- Stufe 3, dringend (eingestellt).
- Stufe 4, Alarm: unter 40 Prozent kommt die Nummer doppelt.
- Stufe 5, extrem: unter 70 Prozent doppelt, unter 45 Prozent dreifach, fast ohne Pause.
Wer in 0.95 eine Stufe gewählt hat, behält die entsprechende: Ruhig ist jetzt Stufe 2, Dringend Stufe 3, Alarm Stufe 4. Die Hörprobe im selben Menü spielt die gewählte Stufe vor.
Wie: SkuCore/petHealth.lua, GV_URGENCY. Die Werte sind mit der Stimme David nachgemessen: Ihre Tonhöhe ändert sich nur zwischen -10 und 10, und über Tempo 7 wird ein Wort sehr kurz und deutlich leiser. Alle Stufen nutzen jetzt genau diesen Bereich.

### Downloads
- Sku-Ever-0.96.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.95.

## Sku-Ever 0.95 (20.12.2026)

### Kurzfassung
- Neu: Die Gruppenansage für Heiler mit Sku-Stimme. Sku sagt die Nummer des Gruppenmitglieds an, und du hörst, wie es ihm geht: Je weniger Leben, desto höher, schneller und öfter.
- Neu: Nummernblock-Komma sagt die ganze Gruppe einmal der Reihe nach an, auch bei vollem Leben.
- Neu: Die Taste ö schaltet zwischen Gruppenansage und Einzelansage um.
- Geändert: Blizzards Gruppenmonitor wird pro Charakter gemerkt. Er ist nach dem Update bei jedem Charakter zuerst aus. Schalte ihn dort, wo du ihn brauchst, mit ö ein.
- Wer 0.94 hat: /reload reicht. Nur WoW Forever. Enthält alles aus 0.94.

### Gruppenansage mit Sku-Stimme
Was: Im Menü Monitor > Gesundheit und Ressourcen > „Gruppen Gesundheit Sku Stimme“ stellst du „Aktiviert“ auf Ja (pro Charakter, ab Werk aus). „one“ bist du, „two“ bis „five“ sind die anderen. Wer angesagt wird, entscheidet weiter Blizzards Gruppenmonitor mit deinem Schwellenwert. Dazu gibt es Stimme, Lautstärke und „Dringlichkeit bei wenig Leben“ mit drei Stufen: Ruhig, Dringend (eingestellt) und Alarm. Alarm sagt die Nummer unter 40 Prozent doppelt. „Hörprobe von vollem zu wenig Leben“ spielt 100, 70, 50, 30 und 10 Prozent vor, auch ohne Gruppe.
Wie: SkuCore/petHealth.lua. Das Leben ist auf Forever für Addons geheim; es läuft nur durch Kurven in die Steuerbefehle der Sprachausgabe. Blizzards eigene Ansage wird dabei stumm geschaltet. Die Nummern laufen über SkuVoice:SpeakOverlap (Libs/SkuVoice-1.0) neben Skus Warteschlange, damit Chat und andere Ansagen nicht auf die Pausen warten.
Grenzen: Bricht Sku für eine wichtige Ansage oder einen Tastendruck die Sprache ab, macht die Gruppenansage nach etwa 1,5 Sekunden weiter.

### Ganze Gruppe auf Tastendruck
Was: Nummernblock-Komma sagt alle an, die da sind und leben. Die Tonhöhe folgt dem Leben, das Tempo ist für alle gleich. „Geschwindigkeit der Gruppenreihe“ geht von 1 bis 10, eingestellt ist 6. Solange die Reihe läuft, wartet die Gruppenansage. Es ist die Taste „Monitor Gruppe fortlaufende Ausgabe auslösen“, die auf Forever bisher keine Funktion hatte. Sie geht auch, wenn die Sku-Stimme nicht aktiviert ist.

### Gruppenmonitor pro Charakter
Was: Bisher galt Blizzards Gruppenmonitor für das ganze Konto. Jetzt merkt sich Sku An, Aus und Schwellenwert pro Charakter. Die Taste „Gruppenansage und Einzelansage umschalten“ schaltet ihn um; beim ersten Einschalten nimmt sie den Schwellenwert, den dein Konto vorher hatte. Bei „Einzelansage“ spricht Blizzard wieder dein eigenes Leben.
Grenzen: Blizzards Stimme und Lautstärke des Gruppenmonitors gelten weiter für das ganze Konto.

### Startbelegung der zwei Tasten
Was: Beide Tasten werden einmal pro Profil belegt, bei neuen und bei vorhandenen Installationen. Hat die Taste bei dir schon eine andere Aufgabe oder hast du selbst etwas belegt, ändert Sku nichts. Das Nummernblock-Komma war bisher die Zweittaste für „Ziel helfen“; das liegt weiter auf R. Ändern kannst du beides unter Sku Tastenbelegung > Monitor und Kampf.
Wie: SkuKeyBindsApplyFreeKeys in SkuZOptions/SkuKeyBinds.lua.

### Downloads
- Sku-Ever-0.95.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.94.

## Sku-Ever 0.94 (20.12.2026)

### Kurzfassung
- Neu: Freundschaftsanfragen stehen im Menü Geselligkeit > Kontakte und lassen sich dort annehmen, ablehnen oder blockieren.
- Neu: In der Freundesliste gibt es „Battle.net Freund hinzufügen“ für den BattleTag (mit Raute und Nummer). „freund hinzufügen“ bleibt für den Charakternamen.
- Neu: Unter Kontakte steht „Mein BattleTag“, damit du ihn weitergeben kannst.
- Neu: Bei reinen Spielfreunden gibt es „BattleTag-Anfrage senden“.
- Behoben: Freunde ohne BattleTag werden mit ihrem Namen angezeigt.
- Wer 0.93 hat: /reload reicht. Nur WoW Forever. Enthält alles aus 0.93.

### Freundschaftsanfragen
Was: Offene Anfragen mit Anzahl. Pro Anfrage „annehmen“, „ablehnen“ und „Anfragen blockieren“ (mit zweiter Bestätigung, nicht bei Spielfreund-Anfragen).
Wie: SkuCore/friends.lua. Die Aktionen laufen als sichere Makros auf deinen Tastendruck, wie bei Blizzard selbst gesperrt für Addons.
Grenzen: Blizzard gibt den Namen einer Anfrage nur geschützt heraus. Sku reicht ihn so an die Sprachausgabe weiter wie im Chat. Ob er dort wirklich gesprochen wird, ist noch nicht geprüft; sonst hörst du „Anfrage 1“, „Anfrage 2“. Annehmen, Ablehnen und Blockieren sind im Spiel noch nicht geprüft.

### Freunde hinzufügen
Was: Zwei getrennte Einträge für Battle.net-Freund (BattleTag) und Spielfreund (Charaktername). Nach der Eingabe bestätigst du mit Enter auf dem obersten Eintrag der Freundesliste.
Grenzen: Die BattleTag-Anfrage an einen Spielfreund ist im Spiel noch nicht geprüft.

### Downloads
- Sku-Ever-0.94.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.93.

## Sku-Ever 0.93 (19.12.2026)

### Kurzfassung
- Neu: Alt+Umschalt+F8 bringt dich nach einem Abstecher auf die vorherige Route zurück. Beispiel: Du läufst zu einem Questziel, gehst mit Alt+Umschalt+F5 zu einem Kupfervorkommen, baust es ab und drückst Alt+Umschalt+F8.
- Neu: Vor der automatischen Ansage einer Fundstelle kommt ein Ton (Aurasound „Hinweis 11“). Ausschalten: Einstellungen > Scan > Ressourcen Scan > „Ton bei Fundstellen“.
- Behoben: Alt+Umschalt+F5 bis F7 blieben manchmal ohne Wirkung, wenn man beim Drücken weiterlief.
- Nach dem Update WoW ganz beenden und neu starten. /reload genügt diesmal nicht.
- Nur WoW Forever. Enthält alles aus 0.92.

### Zurück zur vorherigen Route
Was: Wege zu den Schnellwegpunkten 1 bis 3 (Alt+Umschalt+F5 bis F7 als Route, Umschalt+F5 bis F7 nur mit Signal) gelten als Abstecher. Sku merkt sich, was vor dem ersten Abstecher lief; weitere Abstecher ändern daran nichts. Alt+Umschalt+F8 berechnet den Weg von deinem Standort zum alten Ziel neu, auch mitten im Abstecher. Vorher lief eine Route, ein einzelner Wegpunkt, eine Sammelroute oder eine Einheiten-Route: alles wird wieder aufgenommen. Ist nichts gemerkt, sagt Sku „Keine vorherige Route“. Vergessen wird die Route, wenn du selbst eine andere Route oder einen anderen Wegpunkt startest, nach der Rückkehr, bei jedem Ladebildschirm und bei /reload. Die Taste steht in den Tastenbelegungen unter „Schnellwegpunkte“.
Wie: Neue Datei SkuNav/Detour.lua, dazu SkuNav/EngineRoute.lua und SkuNav/Core.lua. Gemerkt werden Name und Koordinaten des Ziels, weil die Wegpunkte einer berechneten Route beim Beenden gelöscht werden.
Grenzen: Auch ein selbst gesetzter Schnellwegpunkt 1 bis 3 gilt als Abstecher und wird nicht gemerkt. Im Spiel getestet ist die Rückkehr zu einer Route aus Skus Wegenetz nach mehreren Abstechern. Noch nicht im Spiel getestet: Rückkehr zu einer Engine-Route, zu einem einzelnen Wegpunkt, zu Sammelrouten und Einheiten-Routen.

### Ton bei Fundstellen
Was: Der Ton kommt einmal je Ansage, die Ansage folgt eine halbe Sekunde später. Beim Ressourcen-Scan per Taste kommt kein Ton. Standardmäßig an.
Wie: SkuCore/minimapScanner.lua, Schalter in SkuCore/Options.lua.
Grenzen: Die Suche meldet manchmal ein Vorkommen wenige Meter neben dir, das es nicht mehr gibt, zum Beispiel direkt nach dem Abbauen. Das war schon vorher so.

### Routen zu den Schnellwegpunkten
Was: Erreichte man den nächsten Punkt der laufenden Route, während Sku den neuen Weg noch berechnete, verwarf Sku die Berechnung ohne Ansage. Umschalt+F12 bricht jetzt auch eine Route ab, die noch berechnet wird.
Wie: SkuNav/EngineRoute.lua.

### Downloads
- Sku-Ever-0.93.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.92.
- Nach dem Update WoW neu starten, weil eine neue Datei dazugekommen ist. Wer nur /reload macht, bekommt bei Alt+Umschalt+F5 bis F7 einen Fehler.

## Sku-Ever 0.92 (19.12.2026)

### Kurzfassung
- Neu: Unter „Aktuelle Quests“ steht ganz unten „Sortierungsoptionen“ (Taste Ende springt hin): „Alphabetisch“, „Nach Abgabe“, „Nach Questziel“ oder „Nach Nähe“. Sie gelten für „Alle“ und für jede Zone. Voreingestellt ist „Alphabetisch“, ohne Entfernungen.
- Neu: Bei den anderen drei Sortierungen sagt Sku hinter dem Questnamen Entfernung und Himmelsrichtung, zum Beispiel „Wolfsjagd, 120 Meter, nordost“.
- „Quests in der Nähe“ und die Einstellung dazu gibt es nicht mehr. Dasselbe leistet „Nach Nähe“.
- Neu: Unter „Ziel“, „Annahme“ und „Abgabe“ einer aktuellen Quest steht das Nächste oben, mit Entfernung und Himmelsrichtung. Erledigte Ziele stehen unten mit „Fertig“.
- Geändert: Strg+Umschalt+D bricht nur noch ab, worauf du stehst, und fragt immer vorher. Auf einer Zone bricht es alle Quests der Zone ab, auf „Alle“ alle Quests.
- Geändert: Alt+H nimmt keine Gegner mehr ins Ziel, deren Questziel schon erledigt ist.
- Nur WoW Forever. Enthält alles aus 0.91.

### Aktuelle Quests sortieren
Was: „Nach Abgabe“ stellt fertige Quests nach oben und unfertige darunter; in beiden Gruppen zählt die Entfernung zur Abgabe. „Nach Questziel“ stellt unfertige nach oben, nach Entfernung zum nächsten offenen Ziel, und fertige darunter, nach Entfernung zur Abgabe. „Nach Nähe“ mischt beide. Muss man bei einer Quest nur etwas abgeben, sagt Sku „Questabgabe“ dazu. Sku merkt sich die Wahl.
Wie: SkuQuest/Proximity.lua rechnet die Luftlinie zum nächsten bekannten Ort auf dem ganzen Kontinent, SkuQuest/Options.lua baut das Menü. Lässt sich keine Entfernung berechnen, sagt Sku „Entfernung unbekannt“; diese Quests stehen am Ende ihrer Gruppe.
Grenzen: In Instanzen und kurz nach dem Anmelden gibt es keine Entfernungen. Die Tippsuche findet auch die Himmelsrichtung; „west“ findet also nicht nur „Westfall“.

### Ziel, Annahme und Abgabe einer Quest
Was: Bisher war die Reihenfolge zufällig. In der Questdatenbank, bei Quests von Gruppenmitgliedern und bei Quest-Links im Chat bleibt alles wie bisher.
Wie: SkuQuest/Options.lua und SkuQuest/Proximity.lua. Ob ein Teilziel erledigt ist, erkennt Sku an den Fortschrittszeilen des Spiels. Ist die Zuordnung nicht sicher, gilt das Ziel als offen.

### Quests abbrechen
Was: Bisher brach Strg+Umschalt+D ohne Rückfrage die zuletzt vorgelesene Quest ab, egal wo man im Menü stand. Jetzt kommt zuerst eine Frage, zum Beispiel „Alle Quests in Sumpfland abbrechen? 2 davon sind fertig.“ Enter heißt Ja, Escape heißt Nein. Danach sagt Sku, wie viele Quests wirklich abgebrochen wurden und welche nicht. Wo keine Quest steht, sagt Sku „Keine Quest ausgewählt“.
Wie: SkuQuest/Core.lua. Vor jedem Abbruch prüft Sku, dass das Spiel genau diese Quest ausgewählt hat, und sieht danach im Questlog nach.

### Alt+H ohne erledigte Gegner
Was: Sind bei einer Quest mit zwei Gegnerarten die einen schon erledigt, nimmt Alt+H nur noch die anderen ins Ziel. Bisher blieben beide, bis die ganze Quest fertig war.
Wie: SkuQuest/QuestTarget.lua benutzt dieselbe Erkennung wie „Ziel“. Im Kampf lässt das Spiel keine Änderung der Taste zu, die neue Auswahl gilt ab Kampfende.

### Downloads
- Sku-Ever-0.92.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.91.
- Der Installer bringt neuere Fassungen von AtlasLoot Continued mit: 13135 für WoW Forever, 13134 für Anniversary, 13133 für Classic Era.
- Nach dem Update WoW neu starten, damit auch die neue AtlasLoot-Fassung sicher ganz geladen wird. Für Sku allein genügt /reload.

## Sku-Ever 0.91 (19.12.2026)

### Kurzfassung
- Behoben: In Instanzen werden Gegner wieder mit Farbnamen angesagt (Rot, Blau und so weiter), wie außerhalb.
- Behoben: Die Schlafsack-Bonus-Ansage löst keinen Fehler mehr aus, wenn das Spiel die Buffs gerade geheim hält.
- Nur WoW Forever. Enthält alles aus 0.90.

### Gegnerfarben in Instanzen
Was: In Instanzen hält das Spiel die Kennung (GUID) der Gegner geheim. Sku hat die Farbe unter dieser Kennung gespeichert und konnte deshalb keine vergeben.
Wie: aqCombat:aqCombatUnitKey entscheidet an einer Stelle, unter welchem Schlüssel eine Farbe liegt: die GUID, in Instanzen die Namensplakette. Verschwindet die Plakette, wird die Farbe frei. Genutzt von der Ansage, den Tasten zum Farbe-Setzen und dem Hindrehen zu einer Farbe (aqCombat.lua, SkuMob/Core.lua, SkuZOptions/Core.lua, turnToUnit.lua).
Grenzen: Die feindlichen Namensplaketten müssen eingeschaltet sein. War ein Gegner so weit weg, dass seine Plakette verschwunden ist, kann er danach eine andere Farbe bekommen.

### Schlafsack-Bonus-Ansage
Was: Außerhalb des Kampfes konnte beim Lesen geheimer Buffs ein Fehler auftreten.
Wie: SkuCore/buffAnnounce.lua fragt vorher beim Spiel (C_Secrets), ob die Buffs lesbar sind, und behält sonst den letzten Stand. Im Spiel noch nicht geprüft.

### Downloads
- Sku-Ever-0.91.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.90.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.90 (18.12.2026)

### Kurzfassung
- Neu: Verzauberkunst im Handelsfenster. Liegt bei einem offenen Handel ein Gegenstand des Partners im Platz „Wird nicht gehandelt“, steht er rechts vom Rezept in der Liste der Ziele, zum Beispiel „Handelsfenster: Lederstiefel von Lena“. Enter verzaubert ihn.
- Neu: Darunter steht „Handeln“. Nach dem Zauber springt der Cursor von selbst dorthin, das zweite Enter bestätigt den Handel. Das Fenster muss nicht mehr gewechselt werden.
- Fragt das Spiel, ob eine alte Verzauberung ersetzt werden soll, landet der Cursor nach „Ja“ auf „Handeln“ und nach „Nein“ wieder auf dem Gegenstand.
- Nur WoW Forever. Enthält alles aus 0.89.

### Verzaubern im Handelsfenster
Was: Bisher standen rechts vom Rezept nur eigene Gegenstände, angelegt oder in den Taschen. Fremde Gegenstände ließen sich auf WoW Forever mit Sku nicht verzaubern. Bei offenem Handel kommen jetzt oben drei Einträge dazu: „Fenster aktualisieren“, der Gegenstand des Partners und „Handeln“. Fehlt der Gegenstand oder liegt er in einem falschen Platz, sagt das der zweite Eintrag; verzaubern lässt das Spiel nur im Platz „Wird nicht gehandelt“. Die Liste folgt dem Handel von selbst, „Fenster aktualisieren“ ist nur die Reserve. Während der Zauber läuft, bestätigt „Handeln“ nichts und sagt „Die Verzauberung wird noch gewirkt“, damit der Handel nicht ohne Verzauberung durchgeht. Endet der Handel, geht der Cursor zurück auf das Rezept.
Wie: SkuCore/professionsForever.lua. Für einen Gegenstand im Handelsfenster gibt es im Spiel keine Ortsangabe, deshalb startet ein Makro die Verzauberung ohne Ziel und klickt im selben Tastendruck auf den Platz 7 des Partners. Geht eine Nachfrage des Spiels auf, merkt sich Sku die Stelle im Menü; SkuCore:CheckFrames stellt sie beim Schließen wieder her. „Handeln“ und der gleichnamige Eintrag im Handelsfenster benutzen dieselbe Funktion (SkuCore:TradeAcceptFromMenu in SkuCore/LocalMenu.lua). Texte auf Deutsch, Englisch und Französisch.

### Downloads
- Sku-Ever-0.90.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.89.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.89 (18.12.2026)

### Kurzfassung
- Auktionshaus: Preise mit Kupfer werden genau so eingestellt, wie du sie eintippst. Bisher rundete Sku jeden Preis still auf ganze Silber, mindestens 1 Silber; aus „2s 30k“ wurden 2 Silber, aus „50k“ 1 Silber.
- Gilt für Sofortkaufpreis, Preis pro Stück, Startgebot, den übernommenen Marktpreis und für eingetippte Gebote beim Kaufen.
- Nur WoW Forever. Abgesprochen mit gitana83.

### Kupfer im Auktionshaus
Was: Seit 0.38 rundete Sku jeden eingetippten Preis auf ganze Silber, weil damals eine Auktion mit Kupfer (97 und 99 Kupfer) ohne Antwort verschwand und das Auktionshaus danach bis zum nächsten Anmelden hing. Am 18.12.2026 wurden Auktionen mit Kupfer erneut eingestellt: 1 Silber 5 Kupfer bei einem Gegenstand und bei einem Handelsgut, außerdem 25 Kupfer. Alle wurden angenommen, das Auktionshaus blieb frei. Das Beispiel in der Ansage, „12g 5s 3k“, stimmt jetzt. Nebenbei behoben: Ein richtig getipptes Gebot konnte durch das Runden unter dem Mindestgebot landen, und Sku sagte „Das Gebot ist zu niedrig“.
Wie: SkuCore/auctionHouseForever.lua. Die Funktion tSilverOnly ist mit allen Aufrufen entfernt. Beim Gesamtpreis für mehrere Stück wird je Stück auf ganzes Kupfer gerundet, deshalb kann der Gesamtpreis etwas vom eingetippten abweichen; Sku sagt den tatsächlichen an. Nicht eigens getestet: 97 und 99 Kupfer, Gebote mit Kupfer und der Gesamtpreis.

### Downloads
- Sku-Ever-0.89.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.88.
- Der Installer bringt neuere Fassungen von AtlasLoot Continued mit: 13129 für WoW Forever, 13128 für Anniversary, 13126 für Classic Era.
- Nach dem Update WoW neu starten, damit auch die neue AtlasLoot-Fassung sicher ganz geladen wird. Für Sku allein genügt /reload.

## Sku-Ever 0.88 (18.12.2026)

### Kurzfassung
- Neu: Jeder Sku-Nutzer auf WoW Forever tritt dem Sku-Kanal „SkuChat“ automatisch bei, auch wenn er das Chatfenster von Blizzard nie öffnet. Das passiert 10 Sekunden nach dem Anmelden. Voraussetzung ist die Einstellung „Sku Chat Channel beitreten“, die standardmäßig an ist.
- Neu: Der Sku-Kanal steht im ersten Chatfenster einmalig auf Audio (Blizzard-TTS). Wer ihn später im Menü anders einstellt, behält seine Wahl.
- Neu: Sku sagt an, wer dem Sku-Kanal beitritt oder ihn verlässt („Name hat den Sku-Kanal betreten“ / „verlassen“). Der Forever-Client meldet das selbst nicht, deshalb vergleicht Sku die Mitgliederliste des Kanals.
- Neu: Der Befehl /skuchatdiag sagt die Kanalnummer, die Mitgliederzahl und, wie viele Meldungen angekommen sind.
- Nur WoW Forever. Enthält alles aus 0.87.

### Sku-Kanal
Was: Bisher trat Sku dem Kanal nur bei, wenn das Chatfenster von Blizzard sichtbar wurde. Wer den Chat nur über Sku liest, war deshalb oft nie im Kanal und sah ihn auch nicht in den Chat-Einstellungen. Beitritts- und Austrittsmeldungen kamen auf Forever nicht an, im TBC-Client schon.
Wie: SkuChat/Core.lua. Der Beitritt läuft zusätzlich zeitverzögert nach dem Anmelden. Den Audio-Standard setzt SkuChat:EnsureSkuChannelAudioDefault einmal je Profil. Die Ansagen kommen aus der Mitgliederliste (C_ChatInfo.GetChannelRosterInfo) bei den Listen- und Zähl-Ereignissen des Spiels. Die erste Liste nach dem Anmelden ist nur der Ausgangspunkt und wird nicht angesagt.

### Downloads
- Sku-Ever-0.88.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.87.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.87 (18.12.2026)

### Kurzfassung
- Neu: Die Taste Strg+T, die den Handel annimmt, nimmt jetzt auch eine wartende Gruppeneinladung an, auch im Kampf. Sku sagt dann „Gruppeneinladung von … angenommen“.
- Ist ein Handelsfenster offen, gilt weiter der Handel.
- Eine Einladung mit Rollenwahl (aus dem Gruppensucher) wird so nicht angenommen. Sku sagt „bitte im Menü annehmen“.
- Nur WoW Forever. Im Spiel noch nicht getestet, Rückmeldungen sind willkommen.

### Strg+T nimmt Gruppeneinladungen an
Was: Im Kampf ließ sich eine Gruppeneinladung nur über das Menü annehmen. Jetzt reicht dieselbe Taste wie beim Handel, und sie arbeitet auch im Kampf.
Wie: SkuCore/combatMenuKeys.lua (der Handelsknopf prüft vor dem Handel, ob eine Einladung wartet) und SkuCore/pendingPrompts.lua (neue Funktion AcceptPendingGroupInvite). Sie drückt den Annehmen-Knopf von Blizzards Dialog, oder antwortet direkt, wenn Sku den Dialog versteckt hat.

### Downloads
- Sku-Ever-0.87.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.86.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.86 (18.12.2026)

### Kurzfassung
- Behoben: Die Quest „Da ist was im Wasser“ in den Flusslanden zeigt jetzt ein Questziel. Vorher stand in der Zielliste nichts, wo man hinmuss.
- Das Quest-Datenpaket ist auf dem Stand von QuestieDB 1.1.15 (vorher 1.1.7): 44 Quests mehr, dazu neue NPCs, Objekte und Gegenstände.
- In den Flusslanden ist das Ziel im Spiel bestätigt. Die übrigen neuen Einträge sind nicht einzeln getestet.
- Enthält alles aus 0.85.

### Datenpaket Quest-Ziele
Was: Zu der Quest „Da ist was im Wasser“ fehlte die Quelle des Questgegenstands „Gefüllte Frischwasserphiole“. Das Objekt „Süßwasserschwall“, aus dem man das Wasser nimmt, war im Datenpaket gar nicht enthalten, deshalb hatte Sku kein Ziel. Das Paket enthält jetzt 1872 statt 1828 Quests. Zwölf Einträge sind weggefallen, weil QuestieDB sie inzwischen anders führt, das sind Kräuterobjekte und ein paar Gegenstandsquellen.
Wie: SkuPacks/DataPack_ForeverQuests.lua, neu aus QuestieDB 1.1.15 gebaut. Die Ersatznummern der bisherigen Objekte bleiben unverändert.

### Nur-Engine-Liste
Was: Die Position von Ada Gelhardt in der Liste der Engine-Ziele stimmte nicht mehr mit den Wegedaten überein und ist angepasst.
Wie: SkuNav/Packs.lua.

### Offen
- Rurik Stoutmantle (Loch Modan), Kommandant Haldrun Forgeheart (Eisenschmiede) und Thordin Coppervein stehen als NPCs in den Daten, haben aber noch kein Engine-Ziel. Dafür fehlen neue Wegedaten.

### Downloads
- Sku-Ever-0.86.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu.
- Die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.85.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.85 (17.12.2026)

### Kurzfassung
- Neuer Windows-Installer 1.8: Er lädt bei Sku nur noch die geänderten Dateien, hält die Zusatz-AddOns aktuell und sagt am Ende zu jedem AddOn, was passiert ist.
- Das WoW Login Tool aktualisiert sich ab jetzt über den Installer, zurzeit auf 4.4. Dafür ist kein neuer Installer mehr nötig.
- Behoben: Sku versteht wieder, was Questie ab 12.20 über eine Quest sagt, zum Beispiel „Verfügbar“ oder „Nicht verfügbar: Bereits abgeschlossen“.
- Im Spiel getestet mit Questie 12.21 und Login Tool 4.4. Enthält alles aus 0.84.

### Installer 1.8
Was: Bisher meldete der Installer auch dann Erfolg, wenn ein AddOn nicht geladen werden konnte, und einige Zusatz-AddOns blieben auf alten Versionen stehen. Jetzt nennt die Zusammenfassung Fehlschläge zuerst und mit Grund, dann nicht geprüfte, installierte und aktuelle AddOns. Ohne Internet sagt er nicht mehr „aktuell“, sondern „nicht geprüft“. Bei einem Fehlschlag legt er ein Protokoll auf den Desktop.
Wie: Bei einem Update vergleicht er die installierten Dateien mit dem neuen Paket und lädt nur die geänderten. Der Vergleich kann bei Sku etwa eine Minute dauern. AtlasLoot Continued, Details und BugGrabber folgen einer Versionsliste, die mit jeder Sku-Version kommt. Questie, Deadly Boss Mods, BugSack und GTFO holt er in der neuesten Fassung. QuestieTrace, der Datensammler aus dem Questie-Paket, wird nicht neu installiert.

### WoW Login Tool
Was: Der Installer holt das Login Tool und seine Versionsnummer jetzt aus der Veröffentlichung von Sku TBC und bietet eine neue Fassung beim Start an. Läuft das Tool gerade, ersetzt er nichts und sagt das. Die eigenen Einstellungen bleiben erhalten.
Wie: installer/SkuInstaller/LoginToolInstaller.cs. Der Link auf der Download-Seite zeigt auf dieselbe Datei.

### Questie ab 12.20
Was: Questie hat die Abfrage geändert, über die Sku erfährt, ob eine Quest verfügbar ist. Dadurch fehlte der Satz von Questie in den Quest-Angaben, und gesperrte Quests standen wieder in den Listen.
Wie: SkuQuest/Options.lua erkennt die Fassung und fragt passend. Ältere Questie-Fassungen gehen weiter.

### Downloads
- Sku-Ever-Installer.exe ist neu (Version 1.8). Der installierte Updater bietet das Update auf 1.8 beim nächsten Start selbst an.
- Sku-Ever-0.85.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip und die SkuEngine-ZIPs sind unverändert gegenüber 0.84.
- Nach dem Update von Sku genügt Neuladen mit /reload. Hat der Installer auch andere AddOns erneuert, das Spiel einmal ganz beenden und neu starten.

## Sku-Ever 0.84 (17.12.2026)

### Kurzfassung
- Neu: Im Menü jedes Aktionsleisten-Buttons gibt es jetzt den Punkt „Reittiere“. Dort stehen alle Reittiere aus deiner Sammlung, und du kannst jedes auf den Button legen.
- Ohne Reittier steht im Untermenü „Kein Reittier vorhanden“.
- Im Spiel getestet. Enthält alles aus 0.83.

### Reittiere auf der Aktionsleiste
Was: Auf WoW Forever stehen Reittiere in einer eigenen Sammlung und nicht im Zauberbuch. Deshalb ließen sie sich bisher nicht auf einen Button legen. Jetzt hat das Button-Menü neben Zauberbuch, Gegenständen und Makros den Punkt „Reittiere“, alphabetisch sortiert. Ein Button mit Reittier wird mit dem Namen des Reittiers angesagt. Die Texte gibt es auf Deutsch, Englisch und Französisch.
Wie: SkuCore/Options.lua (MountsMenuBuilder). Die Liste kommt aus der Reittier-Sammlung des Spiels (C_MountJournal), sonst aus der älteren Begleiter-Liste (GetCompanionInfo „MOUNT“). Neuer Text: L["No mount available"].

### Downloads
- Sku-Ever-0.84.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.83.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.83 (16.12.2026)

### Kurzfassung
- Neu: Sku sagt „Lagerfeuer in Reichweite, hinsetzen“, sobald du nah genug an einem Lagerfeuer bist.
- Neu: Im Gemütlichen Schlafsack sagt Sku „Schlafsack-Bonus 1 Prozent“, „2 Prozent“ und „3 Prozent“.
- Beide Ansagen kommen auch, wenn die Buff-Ansagen ausgeschaltet sind, aber nicht im Kampf.
- Beide sind im Spiel noch nicht getestet.

### Lagerfeuer und Schlafsack
Was: Den Radius eines Lagerfeuers bekam man nicht mit, und beim Schlafsack wusste man nicht, welche Stufe man schon hat.
Wie: SkuCore/buffAnnounce.lua (nur WoW Forever). Das Feuer wird am Buff „Welcoming Campfire“ erkannt, der Schlafsack am Buff „Gut erholt“.

### Downloads
- Sku-Ever-0.83.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.82.
- Wer schon 0.82 hat, kann nach dem Update mit /reload neu laden. Von einer älteren Version aus das Spiel einmal ganz beenden und neu starten.

## Sku-Ever 0.82 (15.12.2026)

### Kurzfassung
- Die automatische Kraut- und Erzsuche (Fundstellen) beendet einen Fundpunkt jetzt wie einen erreichten Sku-Wegpunkt: Erreicht-Ton, „Angekommen am Wegpunkt“, Beacon aus.
- Ein Fundpunkt gilt ab etwa 4 Metern als erreicht (vorher 1 Meter, das traf man kaum).
- Der Schnellwegpunkt, zu dem du gerade gehst, wird nicht mehr von einem neuen Fund überschrieben. Neue Funde gehen auf die anderen Schnellwegpunkte.
- Die Ansage nennt jetzt den Schnellwegpunkt zu jedem Fund, zum Beispiel „Silberblatt Schnellwegpunkt 1 Nordwest 20 Meter“.
- Im Spiel getestet: Größe 4, die Nummer in der Ansage und dass ein gewählter Schnellwegpunkt stehen bleibt. Noch nicht getestet: Ende des Fundpunkts, wenn die Pflanze gepflückt ist.

### Fundstellen (Kräuter und Erz)
Was: Bisher bekam jeder neue Fund Schnellwegpunkt 1, 2, 3 der Reihe nach. Dadurch sprang das Ziel, zu dem man gerade ging, auf einen anderen Ort, und der Beacon blieb am alten Platz. Außerdem war der Fundpunkt so klein, dass man ihn beim Pflücken fast nie traf und er nie endete.
Wie: SkuCore/minimapScanner.lua (nur WoW Forever).

### Downloads
- Sku-Ever-0.82.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.81.
- Wer schon 0.81 hat, kann nach dem Update mit /reload neu laden. Von einer älteren Version aus das Spiel einmal ganz beenden und neu starten.

## Sku-Ever 0.81 (14.12.2026)

### Kurzfassung
- Behoben: Gegenstände aus der Reagenzientasche (zum Beispiel Stoff) lassen sich jetzt per Post verschicken.
- Die Reagenzientasche zählt jetzt auch in der Gegenstandsliste für die Tastenbelegung und bei Gegenstands-Auren.
- Neu: Sku sagt „Satt-Buff erhalten“ mit der Dauer, wenn du nach dem Essen den Buff „Satt“ bekommst.
- Post und Satt-Ansage sind im Spiel getestet, die Gegenstandsliste und die Auren noch nicht.

### Reagenzientasche
Was: Sku hat an mehreren Stellen nur die normalen Taschen durchsucht. Unter „Gegenstände anhängen“ fehlte deshalb alles, was in der Reagenzientasche lag. Dasselbe galt für die Gegenstandsliste bei der Tastenbelegung und für Anzahl und Abklingzeit bei Gegenstands-Auren.
Wie: SkuCore/Options.lua und SkuAuras/Core.lua (auf WoW Forever bis NUM_TOTAL_EQUIPPED_BAG_SLOTS).

### Satt-Buff-Ansage
Was: Nach dem Essen kommt die Ansage, sobald der Buff da ist. Sie kommt auch, wenn die allgemeinen Buff-Ansagen ausgeschaltet sind, und soll auch beim Nachessen bei laufendem Buff kommen. Erkannt wird der Buff am Namen „Satt“ bzw. „Well Fed“.
Wie: SkuCore/buffAnnounce.lua.

### Downloads
- Sku-Ever-0.81.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.80.
- Wer schon 0.79 oder 0.80 hat, kann nach dem Update mit /reload neu laden. Von einer älteren Version aus das Spiel einmal ganz beenden und neu starten.

## Sku-Ever 0.80 (14.12.2026)

### Kurzfassung
- Behoben: In der Begleiter Aktionsleiste (Umschalt+F11) kam unter „Begleiter“ bei manchen Befehlen eine Fehlermeldung. Jetzt stehen dort die Befehle, die auf der Leiste liegen, auch die neueren wie „Zum Ziel bewegen“ und „Helfen“.
- Neu: Befehle, die nicht auf der Begleiterleiste liegen (etwa Angreifen oder Bleiben), stehen im Untermenü „Nicht auf der Leiste“ und lassen sich von dort wieder auf einen Knopf legen.
- Zauber, Gegenstände und Makros kommen im Menü der Aktionsleisten nur noch auf einen Knopf, wenn das Spiel sie hergibt. Sonst bleibt der Knopf, wie er war, und Sku sagt „gerade nicht möglich“. Bisher wurde der Knopf in diesem Fall still geleert.
- Behoben: Nach dem Zuweisen oder bloßen Überfahren eines Begleiter-Befehls oder eines Makros fragte „Tastenbelegung“ nicht nach einer Taste, sondern legte den Befehl oder das Makro auf den Knopf.
- Im Spiel mit einem Jäger getestet.

### Begleiter Aktionsleiste
Was: Unter jedem Knopf bot das Untermenü „Begleiter“ sechs feste Befehle an, auch solche, die gar nicht auf der Leiste lagen; bei diesen kam eine Fehlermeldung. Jetzt stehen dort die Befehle, die gerade auf der Leiste liegen. Fehlen welche, folgt am Ende das Untermenü „Nicht auf der Leiste“ mit den übrigen Befehlen aus dem Zauberbuch des Begleiters; Eingabe legt den Befehl auf den gewählten Knopf, der bisherige Inhalt fällt von der Leiste.
Wie: SkuCore/Options.lua (tPetControlActions, tPetBookCommands, tPlacePetBookCommand).

### Zauber, Gegenstände und Makros auf Knöpfe legen
Was: Sku nimmt erst auf und legt nur hin, wenn das Aufgenommene wirklich am Mauszeiger hängt. Sonst bleibt der Knopf unverändert, und Sku sagt zuerst „gerade nicht möglich“, dann den Knopf. Das kommt etwa, wenn ein Gegenstand nicht mehr da ist oder ein Makro inzwischen gelöscht oder umbenannt wurde. Gilt für die Spielerleisten und die Begleiterleiste.
Wie: SkuCore/Options.lua (tCursorToAction, tPetCursorToSlot, tSayNotPossible).

### Tastenbelegung
Was: Wurde unter einem Knopf ein Begleiter-Befehl oder ein Makro zugewiesen oder nur überfahren, blieb er vorgemerkt, und „Tastenbelegung“ legte ihn danach erneut auf den Knopf. Jetzt startet die Belegung.
Wie: SkuCore/Options.lua (die Vormerkungen werden beim Zurückgehen und nach jeder Auswahl gelöscht).

### Downloads
- Sku-Ever-0.80.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.79.
- Wer schon 0.79 hat, kann nach dem Update mit /reload neu laden. Von einer älteren Version aus das Spiel einmal ganz beenden und neu starten, weil mit 0.79 neue Dateien dazugekommen sind.

## Sku-Ever 0.79 (13.12.2026)

### Kurzfassung
- Neue Engine 19.1 mit aktuellen Wegedaten von WowNav (Schlingendorntal, Eschental, Brachland, Arathihochland, Desolace, Dun Morogh, Östliche Pestländer, Riverglades, Tirisfal, Westfall, Winterquell).
- Lange Routen werden im Hintergrund berechnet. Das Spiel läuft dabei weiter; dauert es länger, sagt Sku „Route wird berechnet“.
- Sichere Routen machen jetzt auch einen größeren Bogen um deutlich höherstufige Gegner und umgehen Wachen der Gegenfraktion.
- Zwei neue Einstellungen in den Navigationsoptionen, beide von Haus aus aus: „Sichere Routen auch in alten Gebieten“ und „Möglichst wenige Gebietswechsel“.
- Ohne Spiel geprüft, im Spiel erst wenig getestet.

### Sichere Routen
Mit „Sichere Routen auch in alten Gebieten“ werden Engine-Routen in der alten Welt länger (im Schnitt etwa 10 bis 30 Prozent) und das Berechnen dauert länger. Skus eigene Routen bleiben unverändert.

### Außerdem
Die Liste der NPCs, die nur die Engine kennt, passt zu den neuen Wegedaten.

### Downloads
- Sku-Ever-0.79.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip und die SkuEngine-ZIPs sind neu (Engine-Nummer 19.1).
- Der Installer ist unverändert.
- Nach dem Update das Spiel einmal ganz beenden und neu starten, weil neue Dateien dazugekommen sind. Neuladen reicht nicht.

## Sku-Ever 0.78 (12.12.2026)

### Kurzfassung
- Behoben: Im Wasser gab es keine Engine-Ziele und keine Engine-Routen. Jetzt führt Sku auch beim Schwimmen (Engine 18.20).
- Manche Gewässer haben in den Wegedaten keinen Ausstieg ans Ufer. Dort kann weiterhin keine Route kommen.
- Offline an Stichproben in 17 Gebieten geprüft, im Spiel erst einmal. Enthält alles aus 0.77.

### Engine-Routen beim Schwimmen
Was: Schwimmst du, nimmt die Engine das Wassernetz der Wegedaten: Die Zielliste ist auch im offenen Wasser gefüllt, die Route beginnt an einem Wasserpunkt oder am nächsten Ausstieg, und die Etagenfrage entfällt.
Wie: SkuNav/EngineRoute.lua (tSwimming, tWaterStarts).

### Downloads
- Sku-Ever-0.78.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip und die SkuEngine-ZIPs sind neu (Engine-Nummer 18.20, die Wegedaten sind unverändert).
- Der Installer ist unverändert gegenüber 0.77.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.77 (12.12.2026)

### Kurzfassung
- Hotfix für die Mineraliensuche und die Kräutersuche: Vorkommen in der Nähe werden jetzt zuverlässig angesagt.
- Die Suche nutzt nun alle Ressourcen-Wegpunkte von Sku. Vorher kannte sie nur einen kleinen Teil der Vorkommen.
- Neu: Auch Fischschwärme und Truhen werden angesagt, wenn die passende Suche eingeschaltet ist.
- Im Spiel mit der Mineraliensuche getestet. Enthält alles aus 0.76.

### Fundstellen-Suche
Was: Ist eine Suche eingeschaltet (Kräuter, Mineralien, Fische oder Schätze), sagt Sku Vorkommen in der Nähe von selbst mit Name, Richtung und Entfernung an und setzt die Schnellwegpunkte 1 bis 3. Bisher prüfte Sku dafür nur die Vorkommen, die in den Routendaten standen. Im Wald von Elwynn waren das zum Beispiel 18 von 107 Kupfervorkommen. Jetzt prüft Sku alle Vorkommen, die es auch als Ressourcen-Wegpunkte kennt. Die 25 nächsten sind in jeder Prüfung dabei, weiter entfernte wechseln sich ab. Geprüft wird alle 3 Sekunden, nicht im Kampf.
Was noch: Ein Fund wird erst wieder angesagt, wenn er verschwunden war und neu erscheint. Die Ansage "Maus auf Objekt" wiederholt sich durch die Prüfung nicht mehr.
Wie: SkuCore/minimapScanner.lua (GatherWatchCheck). Die Vorkommen kommen aus den Objektdaten und den Routendaten und werden einmal je Kontinent in kleinen Schritten sortiert.

### Ressourcen-Scan per Taste
Was: Findet der Scan nichts, prüft Sku zusätzlich alle bekannten Vorkommen, bevor "Nichts gefunden" kommt.
Wie: SkuCore/minimapScanner.lua (MinimapScanProcessResults).

### Downloads
- Sku-Ever-0.77.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.76.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.76 (12.12.2026)

### Kurzfassung
- Schneller: Die Liste "Nahe Routen" (Shift F9, Wegpunkt wählen) wird beim Durchgehen mit den Pfeiltasten nicht mehr ständig neu berechnet.
- Schneller: Die Prüfung auf verfügbare Quests geht nur noch die Quests der eigenen Zone durch statt aller Quests des Spiels.
- Im Spiel getestet. Enthält alles aus 0.75.

### Nahe Routen
Was: Die Liste wurde beim Durchgehen bis zu zweimal pro Sekunde komplett neu gebaut, jedes Mal mit Wegpunktsuche und Routensuche. Nötig ist das nur, solange Wegpunktdaten noch laden. Jetzt bleibt die Liste stehen, bis neue Wegpunktdaten da sind oder man sich mehr als 40 Meter entfernt hat.
Wie: SkuNav/Options.lua (tNearbyRoutesUnchanged), SkuZOptions/templates.lua (MaybeRebuildVolatile fragt VolatileUnchanged). Andere Listen, die sich selbst auffrischen, bleiben unverändert.

### Verfügbare Quests
Was: Beim Questen ging Sku bis zu einmal pro Sekunde alle rund 6500 Quests durch, um die der eigenen Zone zu finden. Jetzt werden sie einmal nach der Zone des Questgebers sortiert. Die Ergebnisse bleiben gleich.
Wie: SkuQuest/Options.lua (tGetQuestsByZone, GetUnsortedAvailableQuestsTable).

### Downloads
- Sku-Ever-0.76.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.75.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.75 (12.12.2026)

### Kurzfassung
- Neu: Fundstellen-Suche. Bei eingeschalteter Kräuter- oder Erzsuche sagt Sku gefundene Kräuter und Erze mit Name, Richtung und Metern an. Standardmäßig an.
- Neu: Die Funde einer Ansage liegen auf Schnellwegpunkt 1, 2 und 3 (Umschalt+F5 bis F7).
- Neu: Alt+Umschalt+F5 bis F7 startet eine Route zum Schnellwegpunkt 1 bis 3.
- Behoben: Der Schalter "Wegpunkte für Kräuter und Bergbau anzeigen" führte bei laufender Route zu "zu viele Fehler".
- Im Spiel nur wenig getestet. Enthält alles aus 0.74.

### Fundstellen-Suche
Was: Alle 3 Sekunden prüft Sku bekannte Fundstellen in der Nähe. Liegt dort ein Punkt auf der Minikarte, kommt die Ansage. Ausschalten: Einstellungen > Scan > Ressourcen Scan > "Fundstellen automatisch prüfen".
Wichtig: Gefundene Punkte überschreiben Schnellwegpunkt 1 bis 3, auch selbst gesetzte. Liegt zufällig ein anderer Punkt auf einer bekannten Fundstelle, wird er als Kraut oder Erz benannt. Ob das Spiel dabei stockt, ist im Spiel noch nicht gemessen.
Wie: SkuCore/minimapScanner.lua, SkuNav/EngineRoute.lua, SkuCore/Options.lua.

### Route zu den Schnellwegpunkten
Was: Alt+Umschalt+F5, F6, F7. Sku nimmt die Engine-Route, sonst die nahe Route; unter 15 Metern nur das Signal. Die Tasten lassen sich in den Tastenbelegungen unter "Schnellwegpunkte" ändern.
Wie: SkuNav/EngineRoute.lua, SkuNav/Core.lua, SkuZOptions/SkuKeyBinds.lua, Sprachdateien.

### Fehler beim Wegpunkte-Schalter
Was: Der Schalter beendet eine laufende Route jetzt vorher.
Wie: SkuNav/Options.lua.

### Downloads
- Sku-Ever-0.75.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.74.

## Sku-Ever 0.74 (12.12.2026)

### Kurzfassung
- Schneller: In der Navigation (Shift F9, Shift F10 und das Navigationsmenü) und im Questbuch spricht Sku den Eintrag sofort, wenn man mit den Pfeiltasten durch die Liste geht.
- Geändert: In diesen Menüs sagt Sku kein "plus" mehr an. Alle anderen Menüs bleiben, wie sie sind.
- Schneller: "Nächstes Questziel ins Ziel nehmen" (Alt H) belastet das Spiel im Hintergrund viel weniger. Die Taste arbeitet wie bisher.
- Im Spiel getestet. Enthält alles aus 0.73.

### Navigation und Questbuch sprechen sofort
Was: Bisher baute Sku das Untermenü eines Eintrags komplett auf, bevor es den Namen sprach. Das Ergebnis diente nur der Frage, ob hinter dem Namen "plus" angesagt wird. Bei einem Einstiegspunkt unter Shift F10 waren das jedes Mal eine Routensuche und mehr als tausend Ziele. Jetzt wird der Name sofort gesprochen, und das Untermenü entsteht erst bei Pfeil rechts. Pfeil rechts selbst dauert so lange wie bisher.
Wie: SkuZOptions/Core.lua (SkuOptions:SkipsChildPreview, VocalizeCurrentMenuName). Ein Menü meldet sich mit dem Merkmal noChildPreview an seinem obersten Eintrag an: SkuNav/Options.lua (UpdateQuickRootEntry, MenuBuilder), SkuQuest/Options.lua (MenuBuilder). Ausgelassen wird der Aufbau nur bei dynamischen Einträgen, denn die werden beim Hineingehen ohnehin neu gebaut.

### Alt H mit weniger Abfragen
Was: Damit Alt H auch im Kampf funktioniert, hält Sku im Hintergrund eine Liste der nächsten Questkreaturen bereit. Bisher wurden dafür bei jedem Questereignis und alle 40 Meter sämtliche Questkreaturen des Questlogs neu ermittelt und vermessen, bei vollem Questlog über tausend, auch im Stehen und auf dem Flug. Jetzt merkt sich Sku die Kreaturen, bis eine Quest dazukommt, wegfällt oder fertig wird, und prüft beim Laufen nur noch die der eigenen Zone. Im Stehen und auf dem Flug wird nichts mehr neu gebaut. Beim Tastendruck wird die Reihenfolge weiterhin frisch berechnet.
Wie: SkuQuest/QuestTarget.lua (Zwischenspeicher tCache, Questlog-Stand tQuestLogKey, Taktgeber in tEnsureDriver).

### Downloads
- Sku-Ever-0.74.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.73.
- Nach dem Update genügt Neuladen mit /reload.

## Sku-Ever 0.73 (12.12.2026)

### Kurzfassung
- Behoben: Die Qualität (Schlecht, Verbreitet, Selten, Episch und so weiter) steht wieder hinter dem Gegenstandsnamen: in den Taschen, bei der Ausrüstung, bei Shift Pfeil runter, bei AtlasLoot und im Auktionshaus. Gilt, wenn "Qualität anzeigen" eingeschaltet ist.
- Neu: Geht ein Würfelfenster auf, spielt Sku sofort einen kurzen Ton. Bei mehreren Gegenständen kommt je Gegenstand ein Ton, 0,3 Sekunden versetzt, so lassen sie sich zählen.
- Neu: Der Tooltip im Würfelfenster nennt die Qualität hinter dem Namen, und die Würfelansage liest sie aus dem Gegenstandslink.
- Nur ohne Spiel geprüft. Enthält alles aus 0.72.

### Qualität hinter dem Namen
Was: Sku las die Qualität aus dem Farbcode im Gegenstandslink. WoW Forever schreibt dort keinen Farbcode, sondern die Qualitätsnummer, zum Beispiel "cnIQ4" für episch. Sku fand deshalb nie eine Qualität und sagte keine an. Jetzt liest Sku diese Nummer. Fehlt sie im Link, fragt Sku das Spiel nach der Qualität des Gegenstands.
Wie: SkuUtil.lua (SkuUtil:ItemQualityString). Alle Stellen, die die Qualität ansagen, nutzen diese eine Funktion.

### Ton beim Würfelfenster
Was: Die Würfelansage wartet kurz und stellt sich in die Sprachausgabe. Kamen gleichzeitig andere Ansagen, wurde sie oft abgeschnitten. Der neue Ton läuft als eigene Tondatei im Sku-Klangkanal und wird von keiner Ansage abgeschnitten. Er stammt aus dem Beacon-Klangset Notification_soft_100 (von vorn, nah) und liegt fest im Addon, er braucht also keine installierten Klangsets. Die Sprachansage kommt unverändert danach.
Wie: SkuCore/lootRoll.lua (Ton in LootRoll.OnStart, Qualität im Tooltip und in der Ansage), neue Datei SkuCore/assets/audio/loot_roll.mp3.

### Downloads
- Sku-Ever-0.73.zip und Sku-Ever-Spielordner.zip sind neu.
- SkuPacks.zip, die SkuEngine-ZIPs und der Installer sind unverändert gegenüber 0.72.
- Nach dem Update reicht Neuladen nicht: Die neue Tondatei kennt das Spiel erst nach einem Neustart von WoW.

## Sku-Ever 0.72 (09.12.2026)

### Kurzfassung
- Questbuch und "Nahe Routen" in den neuen Gebieten (zum Beispiel Flusslande): Steht ein Ziel auf mehreren Etagen, gibt es jetzt wie in der Zielliste pro Etage einen Eintrag "Name, Ebene i von N". Die Route endet auf der gewählten Etage.
- Vorher führte der Eintrag ohne Etage immer zur untersten Etage, auch wenn der NPC weiter oben steht (zum Beispiel im Fort bei Demar Brant und Ashe Amberhall).
- Nur Forever und nur in den neuen Engine-Gebieten (Zephras, Hyjal, Shen'dralas, Flusslande, Dalaran-Kasten). Alles andere bleibt wie in 0.71.
- Im Spiel angesehen: Die Etagen-Einträge erscheinen im Questbuch und die Route zu einer gewählten Etage wird berechnet. Weitere Rückmeldungen sind willkommen.
- Engine 18.19. Enthält alles aus 0.71.

### Ziel-Etage im Questbuch (Engine 18.19)
Was: Die Zielliste (Shift-F10) bot Ziele auf mehreren Etagen schon als "Ebene i von N" an. Das Questbuch und "Nahe Routen" kannten das nicht und schickten die Route ohne Etagenangabe immer zur untersten Etage. Jetzt nutzen alle dieselbe Etagenerkennung (feste Zielknoten oder Höhenbänder), das Questbuch findet die Etagen über Namen und Position (kleine Abweichungen sind erlaubt) und gibt die gewählte Etage an die Route weiter.
Wie: SkuNav/EngineRoute.lua (gemeinsame Etagenerkennung, `Engine:TargetFloors` mit Name, gewählte Etage auch bei Höhenbändern), SkuNav/Options.lua (ein Eintrag je Etage unter den Sku-Einstiegspunkten und in "Nahe Routen"), SkuPacks/Engine_Index.lua und die Engine-tocs (Revision 18.19). Die Zielliste selbst ist unverändert (offline verglichen, gleiche Einträge).

### Downloads
- Sku-Ever-0.72.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip und alle SkuEngine-ZIPs sind neu (in den Engine-ZIPs ändert sich nur die Revisionsnummer 18.19).
- Der Installer ist unverändert gegenüber 0.71.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.71 (07.12.2026)

### Kurzfassung
- Wildtierausbildung: Alle lernbaren Fertigkeiten lassen sich jetzt wählen und lernen, auch die, die im Spielfenster unterhalb des Rands standen (zum Beispiel Natürliche Rüstung Rang 6).
- Wildtierausbildung: Hinter dem Rang stehen jetzt die Kosten in Ausbildungspunkten, wie in Sku TBC.
- Lagerfeuer: Nach einer Minute am Feuer sagt Sku "Lagerfeuer-Buff erhalten" mit dem Namen des Buffs, auch wenn die Buff-Ansagen aus sind.
- Übersichtsseite: Unter Allgemein steht nach der EP-Info die durchschnittliche Gegenstandsstufe, wie in Sku TBC.
- Im Spiel getestet: Lernen in der Wildtierausbildung, Ausbildungspunkte, Lagerfeuer-Ansage, Gegenstandsstufe.
- Enthält alles aus 0.70.

### Wildtierausbildung
Was: Blizzards Liste baut nur Zeilen für das, was in ihr Fenster passt. Fertigkeiten weiter unten waren in Sku sichtbar, ließen sich aber nicht lernen, weil das Spiel das Lernen über eine von einem Addon verschobene Liste sperrt. Jetzt ist die Liste so hoch, dass Blizzard selbst für jede Fertigkeit eine Zeile baut; Sku verschiebt nichts mehr. Außerdem nennt jeder Eintrag die Kosten in Ausbildungspunkten.
Wie: SkuCore/trainerForever.lua (Haken auf die Höhe der Liste innerhalb von Blizzards eigenem Aufbau, nur beim Wildtierausbilder; Klassen- und Berufslehrer unverändert; Idee aus dem Beast-Training-Fix von SuuUI).

### Lagerfeuer-Ansage
Was: Wer eine Minute am Lagerfeuer sitzt, bekommt einen Buff, der eine Stunde hält. Bisher kam dazu keine Ansage, weil die allgemeinen Buff-Ansagen von Haus aus aus sind. Jetzt kommt die Ansage immer, und nie doppelt.
Wie: SkuCore/buffAnnounce.lua (Zauber 1229741).

### Gegenstandsstufe
Was: In Sku TBC stand die durchschnittliche Gegenstandsstufe in der Gearscore-Zeile. Gearscore läuft auf Forever nicht, deshalb gibt es jetzt eine eigene Zeile mit demselben Wert wie im Charakterfenster.
Wie: SkuZOptions/Core.lua (nur auf Forever).

### Downloads
- Sku-Ever-0.71.zip und Sku-Ever-Spielordner.zip sind neu. Alle anderen Pakete und der Installer sind unverändert gegenüber 0.70.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.70 (06.12.2026)

### Kurzfassung
- Talente: Hat ein Talent Voraussetzungen, nennt der Tooltip jetzt genau, welche Talente vorher gelernt sein müssen, zum Beispiel "Benötigt Blumm". Bereits erfüllte Vorgänger stehen mit "erfüllt" dabei. Blizzards allgemeine Zeile "erfordert vorherige Talente" entfällt.
- Im Spiel getestet: Anzeige bei Talenten mit Voraussetzung.
- Enthält alles aus 0.69.

### Talent-Voraussetzungen
Was: Im Talentfenster (Taste N) stand bei gesperrten Talenten nur, dass vorherige Talente fehlen, aber nicht welche. Jetzt steht im Tooltip des Talents, welche Vorgänger nötig sind. Das gilt auch für Entweder-oder-Talente. Der Name im Menü bleibt kurz.
Wie: SkuCore/talentsForever.lua (die Vorgänger werden aus den Verbindungen des Talentbaums gesammelt), neue Texte "Benötigt" und "erfüllt" in den Locales deDE, enUS, frFR.

### Downloads
- Sku-Ever-0.70.zip und Sku-Ever-Spielordner.zip sind neu. Alle anderen Pakete und der Installer sind unverändert gegenüber 0.69.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.69 (05.12.2026)

### Kurzfassung
- Routen über Gebietsgrenzen: Die Engine routet jetzt auch in ein Nachbargebiet einer anderen Engine-Gruppe, zum Beispiel vom Rotkammgebirge in die Flusslande. Vorher kam "keine Route".
- Flugmeister der Nachbargebiete stehen in den Ziellisten und nennen ihr Gebiet wie Skus Flugmeister, zum Beispiel "Gretchen Mayberry;Greifenmeisterin;Flusslande".
- Weg zur Leiche: Wo Sku keine eigenen Routen hat (die neuen Gebiete), führt die Engine jetzt einen Weg zur Leiche statt eines einzigen weit entfernten Wegpunkts in Luftlinie.
- Im Spiel getestet: Weg zur Leiche in den Flusslanden und die Route vom Rotkammgebirge in die Flusslande. Das Anlaufen der Nachbar-Flugmeister ist noch ungetestet.
- Enthält alles aus 0.68.

### Routen in Nachbargebiete (Engine 18.15)
Was: Die Engine lud nur die Wegedaten der Gruppe, in der man steht. Liegt das Ziel in einer Nachbargruppe, wird deren Wegedaten jetzt dazugeladen und die Route geht über die Übergänge zwischen den Gebieten. Eine sichere Route ins neue Gebiet gibt es, sobald dessen Monsterdaten im Hintergrund vorbereitet sind, bis dahin die kürzeste.
Grenzen: Ziele in Nachbargebieten nur bis zur eingestellten Routenreichweite. Laden eines Nachbargebiets 0,1 bis 0,3 Sekunden, eine Route 0,1 bis 1 Sekunde. "Route zum Ziel" im Questbuch bleibt auf das eigene Gebiet beschränkt.
Wie: SkuNav/EngineRoute.lua, SkuPacks/Engine_Index.lua (neue Flugmeister-Liste SkuEngineFlight).

### Flugmeister mit Gebiet (Engine 18.16)
Was: Flugmeister aus dem Engine-Katalog und aus Nachbargebieten heißen in den Listen "Name;Rolle;Gebiet", wie Skus Flugmeister. Je Name steht nur der nächste in der Liste.
Wie: SkuNav/EngineRoute.lua, Gebiet beim Bau der Engine-Daten aus dem Wegenetz bestimmt.

### Weg zur Leiche (Engine 18.17 und 18.18)
Was: Skus Leichenlauf kennt nur Skus eigene Routen. Ohne Sku-Route setzte er den Schnellwegpunkt 4 auf die Leiche, eine Luftlinie von bis zu mehreren tausend Metern. Dann rechnet jetzt die Engine den Weg zur Leiche und startet ihn wie eine Engine-Route ("Einheiten Route folgen gestartet"). Als Geist gibt es keine sichere Route, weil Monster Geister nicht angreifen. Wo Sku selbst eine Route zur Leiche hat, bleibt alles wie bisher. Nach einem Neuladen als Geist wartet die Route, bis Skus Wegpunkte geladen sind.
Wie: SkuNav/EngineRoute.lua (hängt sich an SkuNav:ProcessPlayerDead), nur unter Forever. Skus Dateien sind unverändert.

### Downloads
- Sku-Ever-0.69.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip und alle SkuEngine-ZIPs sind neu (in den Engine-ZIPs ändert sich nur die Revisionsnummer 18.18).
- Der Installer ist unverändert gegenüber 0.68.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.68 (04.12.2026)

### Kurzfassung
- Neu: Die Chat-Meldung der Quest-Beacons nennt den Questgeber, zum Beispiel "Quest verfügbar: Name (12 Meter Nord) Questgeber Rethiel der Sumpfhüter".
- Behoben: Weniger "script ran too long" im Kampf und in Dungeons durch Quest-Beacons und Kartenabfrage.
- Behoben: "Änderungen anwenden" im Talent- und Vermächtnisbaum gibt keinen Fehler mehr.
- Geändert: Shift Pfeil runter auf einem Talent liest den Tooltip des Spiels: Rang, nächster Rang und Voraussetzungen.
- Alles nur in der Simulation oder ohne Spiel geprüft.

### Questgeber in der Chat-Meldung
Was: Hinter Entfernung und Richtung steht "Questgeber" und der Name. Bei "Quest verfügbar" ist es, wer die Quest vergibt, bei "Quest für Abgabe", wer sie annimmt. Beginnt die Quest an einem Gegenstand, etwa einem Steckbrief, steht dessen Name dort. Ohne Namen bleibt die Meldung wie bisher.
Wie: SkuQuest/Core.lua (tQuestGiverName, startedBy oder finishedBy aus der Questdatenbank), neuer Text "Quest giver" in locales.

### Quest-Beacons im Kampf
Was: Bei jeder Änderung im Questlog, zum Beispiel einem Kill für ein Questziel, baute Sku für jede verfügbare Quest im Gebiet die ganze Questbeschreibung und las sie nie. Das lief im Kampf zu lange. Die Beschreibung entsteht jetzt nur noch, wenn eine Quest im Menü geöffnet wird. Beacons und Chat-Meldung kommen unverändert sofort.
Wie: SkuQuest/Options.lua (GetUnsortedAvailableQuestsTable).

### Kartenabfrage in Dungeons
Was: Nennt das Spiel keine passende Karte, zum Beispiel in einem Dungeon, durchsuchte Sku bei jeder Abfrage die ganze Gebietstabelle. Das Ergebnis wird jetzt gemerkt und erst nach 30 Sekunden oder bei einem Gebiets- oder Untergebietswechsel neu gesucht. In der Simulation: 101 Abfragen brauchen eine Suche statt 101, mit denselben Ergebnissen.
Wie: SkuNav/Geo.lua (GetBestMapForUnit mit Zwischenspeicher für die Rückfallsuche).

### Änderungen anwenden
Was: Nach "Änderungen anwenden" im Vermächtnisbaum kam ein Fehler, weil der Menüeintrag kein Spielfenster hatte. Die Punkte wurden vermutlich trotzdem übernommen. Alle drei Stellen dieser Art sind abgesichert. Anwenden und Rückgängig behalten den Cursor auf dem Eintrag.
Wie: SkuZOptions/Core.lua, SkuCore/talentsForever.lua.

### Talent-Tooltip
Was: Shift Pfeil runter las auf einem Talent nur die Zauberbeschreibung des ersten Rangs. Jetzt liest Sku den Tooltip, den das Spiel beim Berühren des Talents zeigt, mit Rang, Wirkung des aktuellen und des nächsten Rangs und den Voraussetzungen. Ohne Tooltip bleibt es bei der Zauberbeschreibung. Im Spiel noch nicht geprüft.
Wie: SkuCore/talentsForever.lua (tButtonTooltip).

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.68.zip: Ordner Sku.
- SkuPacks.zip, die SkuEngine-Gruppen und der Installer sind unverändert gegenüber 0.67.

## Sku-Ever 0.67 (02.12.2026)

### Kurzfassung
- Erfolge: Bei den Erkundungs-Erfolgen (zum Beispiel "Erkundet Elwynn") hat jede noch offene Teilzone den Eintrag "Route dorthin". Er startet eine Route zu dieser Teilzone.
- Hinter jeder offenen Teilzone steht die Entfernung in Metern, bei eingeschalteter Richtungsansage auch die Richtung.
- Ist die Ebene unklar (zum Beispiel in Sturmwind), fragt Sku mit je einem Eintrag pro Ebene nach.
- Sobald das Spiel die Teilzone als erkundet meldet, sagt Sku "<Teilzone> erkundet". Diese Ansage ist noch ungetestet.
- Im Spiel getestet sind Route, Ebenenfrage und Entfernung in Elwynn, Sturmwind und einem Gebiet in Kalimdor.

### Erkundung: Route zu offenen Teilzonen
Was: Der Spiel-Client nennt nur schon erkundete Gebiete. Die Flächen der Teilzonen kommen deshalb aus Blizzards Tabelle WorldMapOverlay (Forever-Stand 1.60.1.71139); 1055 Flächen sind hinterlegt. Die Route zielt auf den erreichbaren Punkt, der der Mitte der Fläche am nächsten liegt, und fällt bei Flächen aus Wasser oder Fels auf Wegepunkte der Engine in der Fläche zurück.
Grenzen: Die Route läuft nur in Gebieten, die die Engine kennt, und nur innerhalb der Gruppe, in der du gerade bist. In einer offline Prüfung mit den echten Engine-Daten waren 547 von 550 Flächen erreichbar. Es fehlen drei in den Östlichen Pestländern. Hyjal wurde nicht geprüft, für Shen'dralas liefert Blizzards Tabelle keine Flächen. 26 von 1081 Flächen sind ausgelassen, weil die Tabelle dafür keine gültige Fläche hat.
Wie: SkuCore/achievementsForever.lua, nur unter Forever aktiv. Skus eigene Routen sind unverändert.

### Downloads
- Sku-Ever-0.67.zip und Sku-Ever-Spielordner.zip sind neu.
- Installer, SkuPacks.zip und die SkuEngine-ZIPs sind unverändert gegenüber 0.66.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.66 (01.12.2026)

### Kurzfassung
- Questbuch: Gruppenquests sind unter "Aktuelle Quests" am Titel erkennbar, mit dem Zusatz (Elite), (Dungeon) oder (Schlachtzug).
- Jäger: Beim Totstellen sagt Sku die verbleibende Zeit an, "Totstellen 100", dann 90, 80 und so weiter bis 0.
- Die Ansage für Erschöpfung in tiefem Wasser läuft wieder.
- Im Spiel getestet sind der Elite-Zusatz und die ersten Totstellen-Ansagen (100 und 90). Die Erschöpfungs-Ansage ist noch ungetestet.

### Questbuch: Gruppenquests am Titel
Was: Unter "Aktuelle Quests" steht hinter dem Titel, ob es eine Elite-, Dungeon- oder Schlachtzugsquest ist. Erkennung und Wörter wie im Questbuch des Spiels.
Wie: SkuQuest/Options.lua. Nur unter Forever aktiv.

### Totstellen und Erschöpfung
Was: Die Zeitbalken-Ansagen wurden unter Forever nie gestartet, weil sie am dort abgeschalteten Lebens- und Energiemonitor hingen. Sie laufen jetzt unabhängig davon. Totstellen: sofort 100, dann alle 10 Prozent (etwa alle 36 Sekunden) bis 0; nach dem Aufstehen ist Ruhe. Erschöpfung: alle 6 Sekunden.
Wie: SkuCore/aq.lua. Der neue Antrieb ist nur unter Forever aktiv.

### Downloads
- Sku-Ever-0.66.zip und Sku-Ever-Spielordner.zip sind neu.
- Installer, SkuPacks.zip und die SkuEngine-ZIPs sind unverändert gegenüber 0.65.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.65 (01.12.2026)

### Kurzfassung
- Gebäude mit mehreren Stockwerken: Sku merkt sich beim Laufen, in welchem Stockwerk du bist, und fragt nach, wenn mehrere möglich sind, statt zu raten. Anlass war die Taverne in Beutebucht.
- Engine 18.14: neues Wegenetz für die Dunkelküste und neue Ziellisten in 15 Gebietsgruppen.
- Quest-Datenpaket neu aus QuestieDB 1.1.7.
- Im Spiel getestet ist die Taverne in Beutebucht. Andere Gebäude und die neuen Wegedaten sind noch nicht im Spiel getestet.

### Stockwerke in Gebäuden
Was:
- Das Spiel nennt keine Höhe. Sku führt das Stockwerk jetzt beim Laufen mit, auch ohne Route.
- Wo mehrere Stockwerke möglich sind, kommt die Ebenenfrage. Sie kommt deshalb öfter als vorher.
- Die Ebenenfrage nennt eine Person in der Nähe des Stockwerks, wenn es eine gibt.
- Ein Gespräch mit einem NPC zeigt Sku das Stockwerk.
- Eine laufende oder beendete Route setzt dich nicht mehr in ein anderes Stockwerk: "angekommen" gilt nur am Ende der Route, und ein Gespräch mit einem NPC zählt mehr als die Route.
- Beutebucht: Skus Einstiegspunkte verschwinden nicht mehr, wenn ein nur über die Engine erreichbarer NPC auf einem anderen Stockwerk steht.
- Bekannt offen: In der Taverne ist eine Engine-Route vom Erdgeschoss aus einmal vor dem ersten Punkt hängen geblieben. Die Ursache ist noch nicht geklärt.
Wie: SkuNav/EngineRoute.lua, SkuNav/Options.lua, SkuNav/Packs.lua. Nur unter Forever aktiv.

### Engine 18.14: Wegedaten und Datenpaket
Was: Neuer Stand von Broesels WowNav-Daten (29.11.): Dunkelküste mit neuem Wegenetz (steile Hänge), neue Ziellisten in 15 Gebietsgruppen, neue Monsterdaten für Riverglades. Das Quest-Datenpaket ist neu aus QuestieDB 1.1.7 (1828 Quests, 3503 NPCs und 808 Objekte, die Sku selbst fehlen).
Wie: SkuEngine*/Engine_Targets_*.lua, SkuEngineKA/Engine_Data_Darkshore.lua, SkuEngineRG/Engine_Danger_RG.lua, SkuPacks/Engine_Index.lua (Revision 18.14), SkuPacks/DataPack_ForeverQuests.lua.

### Downloads
- Sku-Ever-0.65.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip und alle 20 SkuEngine-ZIPs sind neu.
- Installer unverändert gegenüber 0.64.
- Nach dem Update reicht Neuladen.

## Sku-Ever 0.64 (30.11.2026)

### Kurzfassung
- Cooldown Manager, Meine Zauber: "bereit" wird nur noch für Zauber angesagt, die du selbst benutzt hast.

### Meine Zauber: falsche Ansage behoben
Was: Nach Gezielter Schuss kam auch die Ansage für Mehrfachschuss, obwohl er nicht benutzt wurde. Das konnte jeden Zauber treffen, den ein anderer Zauber mitsperrt. Jetzt kommt die Ansage nur für den Zauber, den du gewirkt hast (im Spiel bestätigt). Nach dem Neuladen der Oberfläche wird eine schon laufende Abklingzeit nicht mehr angesagt. Angelegte Gegenstände sind unverändert.
Wie: SkuCore/spellReady.lua.

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.64.zip: Ordner Sku.
- Alle anderen Pakete und der Installer sind unverändert gegenüber 0.63.
- Wer 0.63 hat: nach dem Update reicht Neuladen.

## Sku-Ever 0.63 (30.11.2026)

### Kurzfassung
- Cooldown Manager: neues Menü mit Meine Auren, Aura hinzufügen, Meine Zauber und Meine Gegenstände.
- Neue Ansage: Ein Gruppenmitglied hat deinen Buff verloren (außerhalb des Kampfes, mit Gruppennummer).
- Neue Ansage: Dein Heilzauber über Zeit ist im Kampf auf einem Gruppenmitglied weg.
- Wildtierausbildung: Fehler aus 0.62 behoben, Lernen klappt wieder.
- Sturmwind: bessere Engine-Route beim Pfeil- und Bogenhändler.
- Die neuen Ansagen sind neu und noch wenig im Spiel getestet.

### Cooldown Manager: neues Menü
Was:
- Meine Auren: die Auren, die du überwachst (nur gelernte). Je Aura wählbar: Ansage wenn weg, Ansage wenn aktiv, Nicht mehr überwachen.
- Aura hinzufügen: neue Aura aufnehmen, gelernte zuerst. Ansagen und Töne lassen sich dabei gleich einstellen.
- Meine Zauber: Ansage, wenn ein Zauber wieder bereit ist.
- Meine Gegenstände: Ansage, wenn ein Buff von Essen, Elixier oder Fläschchen weg ist; Ansage, wenn ein Trank wieder bereit ist (anfangs aus); angelegte Gegenstände mit Abklingzeit.
- Je Ansage sind mehrere Töne wählbar, dazu auf Wunsch der Name.
- "Oberfläche neu laden" steht immer als letzter Eintrag.
- Kein falsches "fehlt" mehr, wenn das Spiel die Anzeige gerade ausblendet.
- Die erste Änderung öffnet nicht mehr das Umbenennen-Fenster des Spiels, das alle Tasten festhielt.
- Der Cooldown Manager wird für jeden Charakter einmal selbst eingeschaltet.

Wie: SkuCore/cooldownManagerForever.lua, auraEnd.lua, neu spellReady.lua und itemWatch.lua. Meine Zauber nutzt Ideen aus WowVision, mit Erlaubnis.

### Gruppenbuff-Ansage (neu)
Was: Verliert ein Gruppenmitglied einen Buff von dir, der eine Minute oder länger hält, sagt Sku zum Beispiel den Namen des Buffs, "fehlt bei" und die Gruppennummer. Nur eigene Buffs, nur außerhalb des Kampfes; läuft er im Kampf aus, kommt die Meldung danach. Von Anfang an an, abschaltbar unter Einstellungen, Module.
Wie: neu SkuCore/groupBuffs.lua.

### HoT-Ansage (neu)
Was: Ist im Kampf Verjüngung, Nachwachsen, Erneuerung oder Machtwort: Schild von dir auf einem Gruppenmitglied weg, sagt Sku den Zauber, "weg" und die Gruppennummer. Auf dir selbst bleibt sie still, wenn Meine Auren denselben Zauber schon meldet. Das Spiel verrät im Kampf nur die Anzahl deiner Auren; welcher Zauber weg ist, leitet Sku aus deinen Zaubern ab. Von Anfang an an, abschaltbar unter Einstellungen, Module.
Wie: neu SkuCore/hotWatch.lua. Idee zum Zählen im Kampf aus WowVision, mit Erlaubnis.

### Wildtierausbildung: Fehler aus 0.62 behoben
Was: Das Verlängern der Liste aus 0.62 konnte das Lernen sperren. Es ist wieder entfernt, Lernen klappt (im Spiel bestätigt). Eine Fertigkeit, die im Spielfenster zu weit unten liegt, lässt sich damit wie vor 0.62 nicht auswählen.
Wie: SkuCore/trainerForever.lua.

### Sturmwind: Pfeil- und Bogenhändler (Engine 18.11)
Was: Engine-Routen führen dort durch den Durchlass.
Wie: SkuNav/EngineRoute.lua.

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.63.zip: Ordner Sku.
- SkuPacks.zip und die SkuEngine-Gruppen: nur die Engine-Nummer ist jetzt 18.11.
- Der Installer ist unverändert gegenüber 0.62.
- Nach dem Update das Spiel ganz neu starten.

## Sku-Ever 0.62 (29.11.2026)

### Kurzfassung
- Abtei Nordhain: Engine-Routen führen mittig durch die Tür bei Marshal McBride.
- Ist das Ziel ein neuer NPC, den nur die Engine anläuft, nennen die Einstiegspunkte die nächsten Ziele.
- Wildtierausbildung: Liegt eine Fertigkeit im Spielfenster zu weit unten, kann Enter die Liste verlängern (im Spiel noch nicht bestätigt).

### Tür bei Marshal McBride (Engine 18.10)
Was: Engine-Routen aus dem Raum bei Marshal McBride und hinein führen jetzt über einen Punkt vor und einen hinter der Tür, statt schräg am Türrahmen hängen zu bleiben.
Wie: SkuNav/EngineRoute.lua (NARROW_DOORS, tNarrowDoors).

### Einstiegspunkte bei neuen NPCs (Engine 18.9)
Was: Ist das Ziel ein neuer NPC, den nur die Engine anläuft (zum Beispiel Tordrin Sternblade), nennen die Einstiegspunkte nahe Ziele wie Marshal McBride statt weit entfernter Kräuter oder Tiere.
Wie: SkuNav/EngineRoute.lua (Engine:EntryPoints), SkuNav/Options.lua.

### Wildtierausbildung: Liste verlängern
Was: Das Spielfenster zeigt nur die obersten Zeilen. Eine neue Fertigkeit darunter ließ sich nicht auswählen. Ihr Eintrag sagt jetzt "Enter verlängert die Liste"; ein zweites Enter wählt die Fertigkeit aus. Nach jedem Lernen kann der Schritt erneut nötig sein. In dieser Version im Spiel noch nicht bestätigt.
Wie: SkuCore/trainerForever.lua (sicherer Knopf SkuTrainerGrow vergrößert Blizzards Liste, Sku blättert nicht selbst).

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.62.zip: Ordner Sku.
- SkuPacks.zip und die SkuEngine-Gruppen: nur die Engine-Nummer ist jetzt 18.10.
- Der Installer ist unverändert gegenüber 0.61.

## Sku-Ever 0.61 (29.11.2026)

### Kurzfassung
- Behoben: Sortieren und aufräumen funktioniert auch in der Reagenzientasche.
- Behoben: Beim Beenden einer Route bleiben die Quest-Beacons an.

### Reagenzientasche sortieren
Was: Sortieren und aufräumen tat in der Reagenzientasche nichts, solange die Bank geschlossen war. Sku hielt die Tasche beim Sortieren für ein Bankfach. Jetzt wird sie wie die anderen Taschen sortiert, auch bei "alle Taschen". Alle Bankfächer werden nur bei offener Bank sortiert. In der Simulation geprüft, im Spiel noch nicht.
Wie: SkuCore/LocalMenu.lua (tSortBagEligible nutzt SkuCore:IsBankContainerId statt fester Taschennummern).

### Quest-Beacons beim Routenende
Was: Seit 0.59 löschte das Beenden einer Route auch alle Quest-Beacons, und sie wurden nicht gleich neu angelegt. Jetzt bleiben sie an, gelöscht werden nur die übrigen Beacons. In der Simulation geprüft, im Spiel noch nicht.
Wie: SkuNav/Core.lua (SelectWP mit leerem Namen).

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.61.zip: Ordner Sku.
- SkuPacks.zip, die SkuEngine-Gruppen und der Installer sind unverändert gegenüber 0.60.

## Sku-Ever 0.60 (28.11.2026)

### Kurzfassung
- Behoben: Atlas Loot zeigt auf WoW Forever die Forever-Inhalte, und die Gegenstände haben wieder Tooltips.
- Neu: Die Wildtierausbildung hat die Ansicht "noch nicht lernbar" und sagt, welche Stufe dem Tier fehlt.

### Atlas Loot auf WoW Forever
Was: Die Listen zeigten nur Classic-Inhalte oder "Keine Daten". Jetzt kommen sie aus den Forever-Daten von AtlasLoot Continued: Instanzen, Schlachtzüge, PvP, Ruf, Sammlungen und Berufe, ohne Zwischenstufe für die Erweiterung, und auch die Suche findet sie. Gegenstände und Zauber lesen ihren Tooltip wieder vor, vorher gab es dabei einen Fehler. Im Spiel geprüft: Instanzliste, Boss und Gegenstände mit Tooltip. Suche, PvP, Ruf, Sammlungen und Berufe sind im Spiel noch nicht geprüft.
Gut zu wissen: Für die Schlachtzüge hat AtlasLoot noch keine Daten, dort steht "Leer". Der Eintrag "Upgrades for you" ist in Sku ebenfalls leer.
Wie: SkuCore/alIntegration.lua, nur für WoW Forever.

### Wildtierausbildung
Was: Die Anzeige hat drei Ansichten: noch lernbar, noch nicht lernbar und schon gelernt. Ist das Tier für eine Fertigkeit zu niedrig, steht sie unter "noch nicht lernbar" mit der benötigten und der aktuellen Stufe. Der irreführende Zusatz "erst andere lernen" ist weg. Liegt eine lernbare Fertigkeit im Spielfenster zu weit unten, kann Sku sie weiterhin nicht auswählen und sagt das.
Wie: SkuCore/trainerForever.lua, SkuCore/Core.lua.

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.60.zip: Ordner Sku.
- SkuPacks.zip, die SkuEngine-Gruppen und der Installer sind unverändert gegenüber 0.59.

## Sku-Ever 0.59 (28.11.2026)

### Kurzfassung
- Behoben: Shift F12 beendet die Route wieder vollständig. Vorher konnte der Beacon des Wegpunkts weitertönen, besonders am Questgeber, und eine neue Route lief dann parallel.

### Shift F12 schaltet alle Beacons ab
Was: Beim Beenden einer Route werden alle laufenden Beacons gelöscht. Die Schleife dafür übersprang jeden zweiten Beacon. Lief neben dem Routen-Beacon noch ein weiterer, etwa ein Quest-Beacon am Questgeber, blieb der Wegpunkt-Beacon oft übrig. Er tönte weiter, ohne dass Sku ihn noch kannte, und eine neue Route lief neben ihm her. Jetzt werden alle Beacons sicher gelöscht.
Wie: SkuNav/Core.lua (SelectWP mit leerem Namen): erst die Namen aller Beacons sammeln, dann jeden löschen, statt in der schrumpfenden Liste vorwärts zu laufen.

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.59.zip: Ordner Sku.
- SkuPacks.zip, die SkuEngine-Gruppen und der Installer sind unverändert gegenüber 0.58.

## Sku-Ever 0.58 (27.11.2026)

### Kurzfassung
- Neu: Bei 157 neuen Quest- und Dienst-NPCs bieten die Routenlisten im selben Gebiet die Engine-Route an, weil der Sku-Weg dorthin hängen bleiben kann.
- Neu: Direkt an so einem NPC gibt es nur Engine-Einstiegspunkte, und zwar die nächstgelegenen Ziele.
- Behoben: Nach einer Treppe beginnt die nächste Engine-Route auf der richtigen Ebene.
- Engine 18.8.

### Neue NPCs über die Engine
Was: Neue Forever-NPCs sind mit Skus Wegenetz nur durch eine gerade Linie verbunden, die durch Wände oder über Höhen führen kann. Bei 157 solchen NPCs (191 Standorte), zu denen die Engine hinfindet, stehen im selben Engine-Gebiet nur noch die Engine-Einträge in den Listen. Aus anderen Gebieten bleibt Skus Route. In der Ansicht "nur Sku-Routen" fehlen diese NPCs dort. Skus eigene Routen sind unverändert. Im Spiel geprüft in Menethil, die übrigen Standorte nur ohne Spiel.
Wie: SkuNav/Packs.lua (ENGINE_ONLY_SPAWNS), SkuNav/Core.lua, SkuNav/Options.lua, SkuQuest/Options.lua, SkuNav/EngineRoute.lua.

### Einstiegspunkte bei diesen NPCs
Was: Wer höchstens 15 Meter neben so einem NPC steht, bekommt in Shift-F10, "Nahe Routen" und den Questmenüs nur Engine-Einstiegspunkte. Das sind dort die nächstgelegenen Ziele, auch solche, die Sku kennt. Weiter weg bleiben Skus Einstiegspunkte, nur der NPC selbst ist keiner mehr. Kann die Engine das Ziel nicht erreichen, bleibt alles wie bisher.
Wie: SkuNav/Packs.lua (SkuEntryCandidates, AtEngineOnlySpot), SkuNav/EngineRoute.lua (EntryPoints).

### Richtige Ebene nach einer Engine-Route
Was: Die Engine merkt sich jetzt beim Laufen die Höhe und behält sie nach Ankunft oder Abbruch. Vorher galt oft noch die Höhe vom Start, und die nächste Route lief zum Beispiel nach einer Treppe ins Hindernis. Wer ohne Engine-Route die Ebene wechselt, wird nicht erkannt. Nach dem Neuladen fragt die Engine bei mehreren Ebenen wie bisher.
Wie: SkuNav/EngineRoute.lua (Engine:TrackHeight), nach dem Vorbild von WowVision.

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.58.zip: Ordner Sku.
- SkuPacks.zip und alle 20 SkuEngine-Gruppen: Engine 18.8.
- Der Installer ist unverändert gegenüber 0.56.

## Sku-Ever 0.57 (27.11.2026)

### Kurzfassung
- Behoben: Engine-Routen in Sturmwind führen nicht mehr über das Gelände unter der Stadt; der Weg zum Hafen ist dadurch oft deutlich kürzer.
- Behoben: Das Ziel "Am Schiff nach Auberdine" findet wieder eine Route.
- Behoben: Die Route zum Greifenmeister in Sturmwind führt am Aufgang über die Treppe.
- Neu: Engine-Routen durch begehbare Portale führen bis in das Portal hinein.
- Geändert: Nach Einloggen oder Neuladen sind in den Routenlisten immer alle Routen aktiv.
- Übersichtsseite: Spieler, Gruppe und Raid werden mit Nachnamen genannt.
- Engine 18.3.

### Sturmwind: Wege unter der Stadt (Engine 18.2)
Was: Eine Route konnte auf dem Gelände unter der Stadt beginnen oder enden und dadurch sehr lange Umwege nehmen. An wenigen Stellen fragt die Route jetzt nach der Ebene. Manche längeren Routen können noch einzelne Zwischenpunkte unter der Stadt enthalten. Außerdem liegen die beiden Ziele am Schiff nach Auberdine wieder auf dem Anleger.
Wie: SkuNav/EngineRoute.lua (BURIED_TERRAIN, tFloorBands) und SkuEngineEK/Engine_Targets_EK.lua.

### Sturmwind: Aufgang zum Greifenmeister (Engine 18.1)
Was: Die Route führte auf einem geraden Stück an einer Nische vorbei, in der man hängen blieb. Sie folgt jetzt dem Verlauf der Treppe.
Wie: SkuNav/EngineRoute.lua (STAIR_REPAIRS).

### Begehbare Portale (Engine 18.3)
Was: Eine Engine-Route konnte kurz vor dem Auslöser eines Portals enden. Sie bekommt jetzt einen zusätzlichen Punkt im Portal, zum Beispiel in Sturmwind und zwischen Rut'theran und Darnassus. Bisher nur ohne Spiel geprüft. Skus eigene Routen sind nicht betroffen.
Wie: SkuNav/EngineRoute.lua (tPortalPoint), nach der Portallogik von WowVision.

### Routenlisten: Sku-Ansicht nur bis zum Neuladen
Was: Strg und Pfeil runter schaltet weiterhin zwischen allen Routen und nur Sku-Routen. Die Wahl gilt jetzt bis zum nächsten Einloggen oder Neuladen. Die Sku-Ansicht bleibt außerdem erhalten, während man in der Liste sucht; vorher kamen dabei die Engine-Einträge zurück.
Wie: SkuZOptions/Core.lua (SkuOptions.onlySkuRoutes, KeepOnlySkuView).

### Übersichtsseite: ganzer Name
Was: Auf Forever haben Charaktere einen Nachnamen. Die Übersicht nennt bei Spieler, Gruppe und Raid jetzt den ganzen Namen.
Wie: SkuZOptions/Core.lua (tOverviewFullName).

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.57.zip: Ordner Sku.
- SkuPacks.zip und alle 20 SkuEngine-Gruppen: Engine 18.3.
- Der Installer ist unverändert gegenüber 0.56.

## Sku-Ever 0.56 (26.11.2026)

### Kurzfassung
- Neu: In den neuen Gebieten (Insel Zephras, Hyjal, Shendralas, Riverglades, Dalaran) führen Engine-Routen jetzt möglichst an Monstern vorbei. Abschaltbar unter Einstellungen, Navigation.
- Behoben: Manche neuen NPCs, zum Beispiel am Greifenmeister im Hafen von Menethil, wurden an einen weit entfernten Wegpunkt hinter Wänden angehängt.
- Engine 18.0.

### Neu: Sichere Routen in den neuen Gebieten
Was: Eine Route darf bis zu 50 Prozent länger sein als die kürzeste, wenn sie dafür seltener an Stellen vorbeiführt, an denen Monster stehen. Ist die sichere Route länger, kommt nach dem Start "Sichere Route, X Meter Umweg". Der Schalter heißt "Sichere Routen in neuen Gebieten", steht unter Einstellungen, Navigation, und ist eingeschaltet. Im Kampf wird die kürzeste Route berechnet. In der alten Welt ändert sich nichts, ausgenommen der Bereich Dalaran. Die Monsterdaten eines Gebiets werden nach dem Betreten in kleinen Schritten im Hintergrund vorbereitet; eine Route direkt nach dem Einloggen kann deshalb einige Sekunden dauern. In Testrechnungen ohne Spiel sank die Strecke in Monsternähe in den neuen Gebieten um etwa 55 bis 85 Prozent, bei etwa 15 bis 35 Prozent längerem Weg. In Hyjal, Shendralas und Riverglades fehlt bei den meisten Monstern die Höhenangabe.
Wie: Die Sicherheitsfunktion stammt aus dem Wegenetz-Rechner von WowNav (SkuPacks/Engine_NavNetwork.lua, ergänzt um N.PrepareDanger). SkuNav/EngineRoute.lua schaltet sie nur in den neuen Gebieten ein und bereitet die Daten vor, etwa 3 Millisekunden pro Bild, nie im Kampf. Neu sind die Dateien Engine_Danger_*.lua in den Gruppen ZE, HY, SD, RG und NB. Der Schalter steht in SkuNav/Options.lua und SkuCore/Options.lua.

### Behoben: neue NPCs an weit entfernten Wegpunkten
Was: NPCs und Objekte aus den Datenpaketen werden jetzt an den nächsten Wegpunkt angehängt, auch wenn dieser in einem Untergebiet liegt, etwa in einem Hafen, einem Gasthaus oder einem Stadtteil. Vorher zählte nur die Zone selbst, und der Weg konnte unnötig durch Gebäude oder Stockwerke führen. Skus eigene Routen und Wegpunkte bleiben unverändert.
Wie: SkuNav/Packs.lua, AttachPackSpawns: Für Spawns zählen auf Forever zusätzlich die Wegpunkte der Untergebiete der Zone.

### Downloads
- Sku-Ever-Spielordner.zip: komplett.
- Sku-Ever-0.56.zip: Ordner Sku.
- SkuPacks.zip und alle 20 SkuEngine-Gruppen: Engine 18.0.
- Der Installer (1.7) ist unverändert gegenüber 0.55.
- Nach dem Update das Spiel komplett neu starten, weil neue Dateien dazukommen.

## Sku-Ever 0.55 (26.11.2026)

### Kurzfassung
- Neu: Im Navigationsmenü schaltet Strg Pfeil runter zwischen Sku Routen und allen Routen um, mit Ansage in Sku-Stimme. Die Wahl bleibt gemerkt.

### Neu: Strg Pfeil runter, Sku Routen oder alle Routen
Was: Strg Pfeil runter in einer Zielliste mit Engine-Einträgen sagt "Sku Routen" oder "alle" und blendet die Engine-Einträge aus oder wieder ein. Die Wahl gilt für jede Liste und bleibt nach Reload erhalten. Pfeil rechts aus einer Liste mit Engine-Einträgen oder in eine solche sagt den Stand, zum Beispiel vom Einstiegspunkt aus. Besteht eine Liste nur aus Engine-Einträgen, kommt "Sku Routen leer" und die Liste bleibt, wie sie ist. Die Ansage nutzt Skus aufgenommene Wörter und läuft gleichzeitig mit dem Listeneintrag; vorher wurde die Ansage "Nur Sku" vom Listeneintrag abgeschnitten.
Wie: SkuZOptions/Core.lua: Die Wahl steht im Profil unter SkuNav.onlySkuRoutes. ToggleOnlySkuView schaltet sie um und gibt die Ansage zurück; neu SkuOptions:OnlySkuAfterRight wendet die Wahl nach Pfeil rechts an und prüft beide Ebenen auf Engine-Einträge (auch ausgeblendete). Der Tastenhandler spricht die Ansage nach dem Listeneintrag über SkuOptions.Voice:OutputString.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.55.zip: mit der Änderung.
- Installer (1.7), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.54.

## Sku-Ever 0.54 (26.11.2026)

### Kurzfassung
- Behoben: Die Gildenbank sagte viele Plätze als leer an, obwohl dort etwas lag, und manche Gegenstände nur als Platznummer und Anzahl ohne Namen.

### Behoben: Gildenbank, leere Plätze und Gegenstände ohne Namen
Was: Im Gildenbankfach werden jetzt die Gegenstände des Fachs angesagt, das offen ist. Jeder belegte Platz nennt den Namen des Gegenstands, auch wenn das Spiel ihn noch nicht geladen hat. Ein geleerter Platz gilt sofort als leer.
Wie: SkuCore/LocalMenu.lua, Build_GuildBankFrame: Das offene Fach kommt von GetCurrentGuildBankTab statt vom Haken der Reiter-Knöpfe, der im Fenster von Forever nicht stimmt; dadurch wurde oft Fach 1 gelesen. Die Platzdaten am Blizzard-Knopf werden bei jedem Aufbau neu angelegt statt weitergeführt. Der Tooltip bekommt vor SetGuildBankItem einen Besitzer; ist er leer, kommt der Name aus dem Gegenstands-Link.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.54.zip: mit der Änderung.
- Installer (1.7), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.53.

## Sku-Ever 0.53 (26.11.2026)

### Kurzfassung
- Neu: Monitor, Ziel Ansage. Was beim Anvisieren gesagt wird, ist wählbar für Spieler, freundliche NPCs, Gegner, Begleiter und Totems, im Kampf und außerhalb, und eigens für die Taste "Ziel ansagen". Blizzards eigene Zielnamen-Ansage schaltet Sku einmal aus.
- Neu: Monitor, Gesundheit und Ressourcen (ganz oben). Blizzards Audiounterstützung nach eigener Gesundheit, Ressourcen, Ziel, Gruppe und Debuffs geordnet, dazu die Gesundheit des Begleiters mit Taste, Automatik und Hungerhinweis. Der Eintrag im Schnellmenü entfällt.
- Behoben: Der Kampfmonitor sagte "Ziel gewonnen" und "Ziel verloren" im Kampf ununterbrochen an.
- Behoben: Zwei Einheiten mit verborgener Kennung galten als dieselbe. Die weiche Zielerfassung und "Ziel des Ziels" arbeiten dadurch jetzt auch in Instanzen.

### Neu: Monitor, Ziel Ansage
Was: Aus "Ziel Optionen" wird "Ziel Ansage" mit dieser Reihenfolge: Auf Standard zurücksetzen; Zielansage im Kampf; Zielansage nicht im Kampf; Ziel auf Abfrage (oben die Taste "Ziel ansagen", früher "Aktuelles hard target ausgeben", darunter Im Kampf und Außerhalb des Kampfes); Weitere Zieloptionen (Ton bei Ziel im Kampf, Sku-Symbole automatisch setzen, Nur Schlachtzugsymbol, Schlachtzugsymbole wiederholen, Generische Namen, Gegnerstatus Kampf). In jedem Zweig gibt es Spieler, Freundliche NPCs, Gegner, Begleiter und Totems mit Schaltern je Angabe: Name, Titel, Realm, Gilde, Stufe, Selten/Elite/Boss, Rasse, Klasse, Geschlecht, Fraktion, Gruppenrolle, PvP, Abwesend, Nicht stören, Beherrscht, Reaktion, Kreaturentyp, Kreaturenfamilie, Quest-Boss, Questziel, Von anderen beansprucht, Passiv, Besitzer, Ziel im Kampf, Tot, je nach Art. Die Standardwerte werden je Profil einmal gesetzt; außerhalb des Kampfes sagt die Taste alles, im Kampf die mittlere Fassung. Ist ein Schlachtzugsymbol lesbar, kommt sein Name, ist es verborgen, nur die Zahl vor dem Namen. Sku-Symbole automatisch setzen ist jetzt standardmäßig an. Generische Namen ("du selbst", "dein Begleiter", "party 2") ist standardmäßig aus. Die Schalter "Freundliche und feindliche Spieler ansagen", "Spieler mit generischen Beschreibungen ansagen", "Im Kampf bei Spielern Reaktion und Stufe nicht ansagen" und "Blizzard Zielname automatisch regeln" entfallen. Die Blizzard-Ansage "Zielname ansagen" sprach in jeder Instanz jedes Ziel an, auch Gruppenmitglieder; Sku schaltet sie einmal je Profil aus und spricht verborgene Namen selbst.
Wie: SkuMob/Options.lua: SkuMob.TA mit Teile-Liste, Standardwerten, gespeicherter Auswahl (profile.SkuMob.targetAnnounce) und Menü. SkuMob/Core.lua: PLAYER_TARGET_CHANGED setzt die Ansage aus den Lesern tTAReaders zusammen; verborgene Teile gehen über SpeakSecretText, sonst Sku-Stimme, wenn alle Wörter aufgenommen sind, sonst Blizzard-Stimme. Die Taste ruft PLAYER_TARGET_CHANGED("QUERY") (SkuZOptions/Core.lua). SkuMob:SwitchOffBlizzardTargetName ersetzt ApplyBlizzardTargetName. SkuCore:RebindSkuKey (SkuCore/Options.lua) für "Taste belegen". Menüeintrag in SkuCore/aq.lua, Startprofil angepasst, Tastenname in den drei Sprachdateien.

### Neu: Monitor, Gesundheit und Ressourcen
Was: Ganz oben im Monitor: Allgemeine Einstellungen (Audiounterstützung an/aus, Stimme, Geschwindigkeit, Lautstärke, Kampfbeginn, Kampfende, Ansage wenn du anvisiert wirst); Eigene Gesundheit Blizzard Monitor (mit Herzschlag bei niedriger Gesundheit); Eigene Ressource (Mana/Wut/Energie) Blizzard Monitor; Zweite Ressource Blizzard Monitor; Ziel Gesundheit Blizzard Monitor; Begleiter Gesundheit (Taste "Gesundheit des Pets ausgeben", automatische Ansage im Kampf und deren Abstand, Tier Hunger ansagen); Gruppen Gesundheit Blizzard Monitor; Eigene Debuffs Blizzard Monitor. "Optionen Audiounterstützung" im Schnellmenü und die beiden Begleiter-Einträge unter Einstellungen, Allgemein entfallen. Der Hungerhinweis war unter Forever bisher nicht erreichbar. Punkte, die der Client nicht anbietet, zeigen "Leer".
Wie: SkuCore/gameOptions.lua: GameOptions:CAAGeneralMenuBuilder und CAASectionMenuBuilder (Abschnitte als Listen der Blizzard-Variablen, je mit den untergeordneten Zeilen) ersetzen AudioAssistMenuBuilder. SkuCore/aq.lua: neuer erster Eintrag in Aq:MonitorMenuBuilder (nur Forever). SkuCore:InjectSkuKeyEntry (SkuCore/Options.lua) für den Tasteneintrag.

### Behoben: Kampfmonitor, Ziel gewonnen und verloren im Dauerton
Was: Mit eingeschaltetem Kampfmonitor kamen im Kampf ununterbrochen "Ziel gewonnen" und "Ziel verloren". Jetzt kommen sie nur bei einem lesbaren Wechsel.
Wie: SkuCore/aqCombat.lua: Derselbe Gegner wird pro Durchlauf über mehrere Einheiten gelesen (Ziel, Ziel des Begleiters, Ziel des Ziels ...), und Forever verbirgt die Bedrohungswerte auf manchen davon. Ein verborgener Wert galt als "tankt nicht" und kippte den gemerkten Zustand bei jedem Lesen. Jetzt gilt er als unbekannt (tThreatHidden): keine Warnung, der letzte bekannte Stand bleibt.

### Behoben: Zwei verborgene Kennungen galten als dieselbe Einheit
Was: Die weiche Zielerfassung blieb in Instanzen oft stumm, freundliche weiche Ziele mit verborgener Kennung wurden ganz übergangen, und "Ziel des Ziels" kam beim Zielwechsel in Instanzen nie.
Wie: Core.lua: Sku.SameGUID (gleich nur, wenn beide Kennungen lesbar sind) und Sku.SameUnit (fragt das Spiel mit UnitIsUnit). SkuMob/Core.lua: weiche Ziele mit Sku.SameUnit gegen das feste Ziel, softfriend mit UnitExists. SkuCore/aqCombat.lua: Ziel des Ziels mit Sku.SameUnit, Elite-Prüfung auf den Gegner; Tode in der Gruppe und Begleiter mit Sku.SameGUID. SkuAuras/Core.lua: Zwischenspeicher der Auren mit Sku.SameGUID.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.53.zip: mit den Änderungen.
- Installer (1.7), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.52.

## Sku-Ever 0.52 (25.11.2026)

### Kurzfassung
- Behoben (Forever): Wer sich im Dungeonbrowser einträgt und eine Einladung mit Rollenwahl bekommt, hörte nur den Ton. Jetzt gibt es dafür ein Sku-Menü "Gruppeneinladung" mit "Annehmen als <Rolle>" und "Ablehnen".
- Berichtigung zu 0.51: Das dort beschriebene Menü "Dungeon-Einladung" gilt einem Fenster, das es auf Forever nicht gibt. Es hat nichts bewirkt.
- Geändert (Forever): Auf Engine-Routen zählt ein Zwischenpunkt erst bei 1 Meter als erreicht. Vorher waren es bei der Einstellung "Auto" bis zu 4 Meter, wodurch Ecken zu früh abgeschnitten wurden. Skus eigene Routen bleiben unverändert.

### Behoben: Gruppeneinladung mit Rollenwahl (Forever)
Was: Eine Einladung, die Rollen mitbringt, zeigt Blizzard in einem eigenen Fenster (LFGInvitePopup) und nicht in der normalen Einladungsabfrage. Sku kannte das Fenster nicht. Jetzt springt das Menü hinein: je möglicher Rolle ein Eintrag "Annehmen als ...", darunter "Ablehnen". Enter auf einer Rolle wählt genau diese Rolle und nimmt an; mehrere Rollen gleichzeitig lassen sich dort nicht wählen. Wird das Menü ohne Antwort geschlossen, lässt sich die Einladung unter "Lokal" wieder öffnen. Nach der Antwort bleibt kein alter Einladungseintrag zurück.
Wie: SkuCore/LocalMenu.lua (Build_LFGInvitePopup), SkuCore/Core.lua (Fensterliste, Namens- und Aufbau-Tabelle), SkuCore/pendingPrompts.lua (offene Einladung). Aus Blizzards Oberflächencode abgeleitet und offline geprüft; mit einer echten Einladung noch nicht getestet.

### Geändert: Erreicht-Reichweite auf Engine-Routen (Forever)
Was: Die Wegpunkte einer Engine-Route liegen an Ecken und Engstellen; die Navigationsdaten sehen dafür meist 0,5 bis 1 Meter vor. Zwischenpunkte zählen jetzt bei 1 Meter, unabhängig von der eingestellten Reichweite. Der letzte Punkt (das Ziel) richtet sich weiter nach der Einstellung. Die Ansagen "nah" und "weit" bleiben auf Engine-Routen stumm.
Wie: SkuNav/Core.lua (IsFollowingEngineRoute, ProcessCheckReachingWp, UpdateStandardWpReachedRange), SkuNav/Options.lua (Merkmal an der Route). Offline geprüft; im Spiel noch nicht getestet.

## Sku-Ever 0.51 (24.11.2026)

### Kurzfassung
- Neu (Forever): Eine Dungeonfinder-Einladung ("Dungeon bereit") erscheint jetzt als Sku-Menü. Vorher war nur der Ton zu hören, das Fenster blieb unsichtbar. Annehmen und Ablehnen gehen direkt aus dem Menü; nach der Antwort zeigt eine Statuszeile, wie viele Spieler bereit sind.
- Behoben (Forever): Das Wildtierausbildungs-Fenster (aus dem Zauberbuch) zeigte unter "noch lernbar" auch schon Gelerntes, und "schon gelernt" war leer. Die beiden Listen sind jetzt getrennt.
- Engine 17.8: Ziele aller 20 Engine-Gruppen neu aus Brösels Navigationsdaten (Stand 23.11., QuestieDB 1.1.5). Mehr Questgeber und Ziele, vor allem in Tanaris, Un'Goro, Silithus, Mount Hyjal, Shen'dralas und Riverglades. Wegenetze und Höhen sind unverändert.
- Datenpaket aktualisiert auf QuestieDB 1.1.6: 1822 Quests, 3482 NPCs, 803 Objekte, 9090 Gegenstände.

### Neu: Dungeonfinder-Einladung (Forever)
Was: Wenn der Dungeonfinder eine Gruppe gefunden hat, öffnet Blizzard ein Bestätigungsfenster ("Dungeon bereit"). Sku kannte dieses Fenster nicht, daher gab es nur den Ton. Jetzt springt das Menü hinein: Dungeonname und Rolle werden angesagt, "Annehmen" und "Ablehnen" lassen sich direkt wählen. Nach der Antwort steht eine Zeile "Warte auf die anderen Spieler, x von y bereit".
Wie: SkuCore/LocalMenu.lua (neuer Aufbau für LFGDungeonReadyPopup), SkuCore/Core.lua (Eintrag in der Fensterliste, Namenstabelle und Aufbau-Tabelle). Im Spiel bestätigt. Die Rollenwahl-Abfrage (LFGRoleCheck) ist noch nicht abgedeckt.

### Behoben: Wildtierausbildung, Listen (Forever)
Was: Das Spiel meldet bereits gelernte Tierfertigkeiten als "lernbar". Dadurch zeigte die Ansicht "noch lernbar" auch Gelerntes, und "schon gelernt" blieb leer. Jetzt entscheidet Sku selbst, was schon bekannt ist, und trennt die beiden Ansichten. Eine leere Liste sagt "Nichts mehr lernbar" bzw. "Noch nichts gelernt". Höhere Ränge, die außerhalb der sichtbaren Fensterzeilen liegen, bleiben schwer erreichbar (Blizzards Scrollen aus Addon-Code sperrt das Lernen).
Wie: SkuCore/trainerForever.lua (Trennung nach bekannt/unbekannt), SkuCore/Core.lua (ApplyTrainerFilters). Im Spiel bestätigt.

### Engine 17.8
Was: Neue Zieldaten für alle Engine-Gruppen (EK, ZW, KD, SV, SS, BS, NA, NB, NC, KR, KA, KF, KM, KT, KS, KZ, ZE, HY, SD, RG) aus Brösels WoW_NavigationData (Stand fcbe940). Wegenetze, Höhen und Engine-Code sind unverändert. Quest-Markierungen sind überall gleich geblieben oder gestiegen; nur in der Brennenden Steppe (3) und bei Teufelswald/Winterquell/Mondlichtung (10) sind einige Ziele nach Änderungen in Questie keine Questziele mehr.
Wie: SkuEngineXX/Engine_Targets_XX.lua, X-EngineRevision 17.8 in den tocs, SkuEngineRevision 17.8 in SkuPacks/Engine_Index.lua. Im Spiel geprüft (Sturmwind/Elwynn und Zephras: Revision 17.8 geladen, Routen gefunden, keine Fehler); die übrigen Gruppen laden erst beim Besuch.

### Datenpaket QuestieDB 1.1.6
Was: Questie hat Quests, NPCs, Objekte und Gegenstände aktualisiert (u. a. Quest-XP, Fraktionen einiger NPCs, Übersetzungen). Das Datenpaket ist neu aus 1.1.6 gebaut (vorher 1.1.4: 1818 Quests, 3478 NPCs, 802 Objekte).
Wie: SkuPacks/DataPack_ForeverQuests.lua. Beim Laden im Spiel bestätigt (3482 Kreaturen, 1822 Quests, keine Fehler).

## Sku-Ever 0.50 (22.11.2026)

### Kurzfassung
- Datenpaket aktualisiert auf QuestieDB 1.1.4 (Questie 12.12.0): 1818 Quests (vorher 1713), 3478 NPCs, 802 Objekte, 9090 Gegenstände. Neue und korrigierte Questgeber, Abgaben und Ziele, aktualisierte Quest-XP und Übersetzungen.
- Behoben (Forever): Fehler "attempt to index field '?' (a nil value)" in SkuNav/Core.lua beim Anlegen temporärer Wegpunkte, zum Beispiel "Einheiten;Route" beim Folgen einer Einheit.

### Datenpaket QuestieDB 1.1.4
Was: Questie hat Quests, NPCs, Objekte und Gegenstände aktualisiert. Das Datenpaket ist neu aus 1.1.4 gebaut. Gegenüber dem vorigen Stand sind 105 Quests, 504 NPCs, 155 Objekte und 113 Gegenstände neu; 309 NPCs sind entfallen, weil Questie sie aus seiner NPC-Datenbank genommen hat. Es fehlt keine Quest. Die Engine-Zielkataloge bleiben auf Engine 17.7 (QuestieDB 1.1.3).
Wie: SkuPacks/DataPack_ForeverQuests.lua. Beim Laden im Spiel bestätigt (3478 Kreaturen, 1818 Quests, keine Fehler).

### Behoben: Temporäre Wegpunkte (Forever)
Was: Wird ein temporärer Wegpunkt gelöscht, bleibt in der Liste eine Lücke. Beim Neuanlegen wurde der letzte Index mit "#" bestimmt, der bei Lücken nicht verlässlich ist; der Zugriff lief dann ins Leere und warf den Fehler. Auch ein bereits gelöschter Eintrag, den der Cache noch kannte, löste ihn beim Aktualisieren aus. Jetzt wird der neue Index aus dem höchsten vorhandenen berechnet, und ein fehlender Eintrag wird beim Aktualisieren neu angelegt.
Wie: SkuNav/Core.lua, SetWaypoint (Zweig für temporäre Wegpunkte). Die Datei ist syntaktisch geprüft; im Spiel ist der Ablauf noch nicht noch einmal nachgestellt worden.

## Sku-Ever 0.49 (21.11.2026)

### Kurzfassung
- Behoben (Forever): Ein einzeln gewähltes Engine-Ziel (Eintrag mit dem Zusatz "Engine" in der Wegpunktliste) wurde sofort wieder gelöscht. Die Taste zum Drehen zum Wegpunkt tat nichts, der Wegpunkt ließ sich nicht erreichen. Jetzt bleibt der gewählte Wegpunkt bis zum Ankommen oder Abwählen bestehen.

### Behoben: Einzelnes Engine-Ziel (Forever)
Was: Engine-Ziele sind temporäre Wegpunkte. Die Hauptschleife löscht temporäre Wegpunkte alle 0,1 s, solange keine Route verfolgt wird. Ein einzeln gewähltes Ziel war dadurch in derselben Sekunde wieder weg; Drehen zum Wegpunkt und Signalton hatten keine Daten. Beim Folgen einer Route trat das nicht auf. Jetzt behält ClearWaypointsTemporary den gerade gewählten temporären Wegpunkt; er wird erst entfernt, wenn er abgewählt oder ein anderer gewählt wird.
Wie: SkuNav/Core.lua, ClearWaypointsTemporary. Nur unter Forever aktiv. Im Spiel bestätigt (Zephras: Ziel gewählt, Drehung auf 0,0 Grad genau, Ziel erreicht).

## Sku-Ever 0.48 (21.11.2026)

### Kurzfassung
- Neu (Forever): Freundschaftsanfragen per Battle.net: im Chat-Flüstermenü und in der Freundesliste ein Schritt mit Strg+Enter. Im Ziel-Menü gibt es den Eintrag "Freundschaftsanfrage senden" (dort noch nicht im Spiel geprüft).
- Behoben (Forever): Wildtierausbildung. Das Lernen wurde vom Spiel verweigert (Fehler "BuyTrainerService() verboten"). Das Fenster zeigt jetzt nur noch Lernbares; ein Eintrag "Anzeige" schaltet auf "schon gelernt" (nur zum Lesen) um.
- Behoben: Makros auf der Aktionsleiste wurden mit "Makro unbekannt" angesagt, jetzt mit ihrem Namen.
- Behoben (Forever): Hänger beim Öffnen der Routenlisten etwa alle 10 Minuten.
- Engine 17.7: neue Ziele (neue NPCs und Questgeber) in allen Engine-Gruppen, aus QuestieDB 1.1.3 und den WowNav-Daten vom 21.11. In Zephras, Hyjal, Shen'dralas und Riverglades sind jetzt auch die Quest-Markierungen und die Questie-Spawns vollständig, das Datenpaket hat zusätzliche deutsche Namen.

### Neu: Freundschaftsanfrage (Forever)
Was: Auf Forever ist die alte Charakter-Freundesliste aus, ein Freund ist eine Battle.net-Anfrage. Im Chat-Menü einer Zeile sendet der Eintrag "Absender zur Freundesliste hinzufügen" die Anfrage jetzt direkt mit Strg+Enter und sagt "Freundschaftsanfrage gesendet". In der Freundesliste und im Ziel-Menü (Eintrag "Freundschaftsanfrage senden") ist es ein sicheres Makro auf einem zweiten Enter, damit das Öffnen des Menüs nichts versendet. Im Kampf wird nur der Name vorgemerkt.
Wie: SkuChat/Core.lua, SkuCore/friends.lua (FriendRequestMacro), SkuMob/Options.lua. Nur unter Forever aktiv. Im Spiel bestätigt: Chat-Flüstermenü und Freundesliste. Das Ziel-Menü ist noch nicht geprüft.

### Behoben: Wildtierausbildung (Forever)
Was: Beim Wildtierlehrer war das Lernen gesperrt, sobald man im Fenster geblättert hatte. Das Spiel meldet dann ADDON_ACTION_FORBIDDEN für BuyTrainerService, weil die Zeile durch Skus Blättern verändert ist. Jetzt setzt Sku den Filter des Fensters auf "lernbar": Blizzard baut die Liste selbst auf, es wird nicht mehr geblättert. Der Eintrag "Anzeige" am Anfang der Liste schaltet auf "schon gelernt" um (zum Nachlesen, nichts auswählbar). Beim Öffnen steht die Anzeige immer auf "noch lernbar". Die Liste bleibt alphabetisch. Berufs- und Klassenlehrer sind unverändert.
Wie: SkuCore/trainerForever.lua (tAddViewToggle), SkuCore/Core.lua (ApplyTrainerFilters). Nur unter Forever aktiv. Im Spiel bestätigt (Lernen, Umschalten).

### Behoben: Makro-Ansage
Was: Ein Makro auf der Leiste wurde als "Makro unbekannt" angesagt, weil die Nummer aus GetActionInfo auf Forever nicht immer ein Makro-Index ist. Jetzt wird zusätzlich der Name über den Platz der Leiste gelesen. Nur wenn die bisherige Abfrage keinen Namen liefert, deshalb ändert sich auf anderen Clients nichts.
Wie: SkuCore/Options.lua, ButtonContentNameHelper (neuer Parameter aSlot, GetActionText). Im Spiel bestätigt.

### Behoben: Hänger bei Routenlisten
Was: Die Liste der benannten Positionen wurde nach 600 Sekunden verworfen und beim nächsten Aufruf in einem Stück neu gesammelt (gemessen: 1,7 Sekunden Stillstand). Jetzt bleibt sie gültig, bis sich ein Wegpunkt ändert oder die Gruppe wechselt, und wird nach 600 Sekunden nur im Hintergrund in kleinen Häppchen aufgefrischt.
Wie: SkuNav/EngineRoute.lua (WarmNamedPositions, NAMED_REFRESH_S). Nur unter Forever aktiv.

### Engine 17.7 und Datenpaket
Was: Broesels WowNav-Daten (Stand 21.11.) haben neue Zieldaten, die Wegenetze sind unverändert. Alle Engine-Gruppen sind mit QuestieDB 1.1.3 neu gebaut (nur Engine_Targets_*.lua, Wegedaten byte-gleich). Zephras, Hyjal, Shen'dralas und Riverglades hatten bisher kaum Quest-Markierungen und nur wenige Ziele; sie sind jetzt wie Zephras vollständig (Hyjal 162 auf 4041 Ziele, Shen'dralas 154 auf 3763, Riverglades 740 auf 3439, Zephras 8295 auf 8576). Das Datenpaket hat rund 200 geänderte Einträge, vor allem deutsche NPC-Namen und 174 Quest-Korrekturen.
Wie: SkuEngine*/Engine_Targets_*.lua, SkuPacks/Engine_Index.lua (Revision 17.7), SkuPacks/DataPack_ForeverQuests.lua.

### Downloads
- Sku-Ever-0.48.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip und alle 20 SkuEngine-ZIPs sind neu.
- Installer unverändert gegenüber 0.47.

## Sku-Ever 0.47 (20.11.2026)

### Kurzfassung
- Behoben (Forever): An der Grenze zweier Engine-Gruppen (zum Beispiel Brachland und Tausend Nadeln, auch auf Flügen und Schiffen) hingen die Routenlisten und das Questbuch teilweise mehrere Sekunden, und es kamen Fehlermeldungen "script ran too long".
- Passagen jenseits der Reichweite: Die Liste zeigt jetzt bis zu zwölf an die Zone grenzende Passagen (vorher sechs), damit auch weiter entfernte Übergänge wie Eschental nach Brachland erscheinen.
- Datenpaket aus QuestieDB 1.1.3: 56 Quests, 24 NPCs, 4 Objekte und 11 Gegenstände mehr, Korrekturen an vielen weiteren.

### Behoben: Ruckler und Fehler an Gruppengrenzen
Was: Die Engine lädt für die Zone, in der du stehst, die Wegedaten. An Grenzen, wo sich die Zonenrahmen zweier Gruppen überlappen, lud sie Zonen der Nachbargruppe nach, entlud sie aber beim nächsten Aufruf sofort wieder. Das wiederholte sich jede Sekunde und dekodierte die Zonen jedes Mal neu. Folge waren lange Listenaufbauten und BugGrabber-Fehler "script ran too long".
Wie: SkuNav/EngineRoute.lua, tUnloadOtherGroups: Zonen, in deren Rahmen deine Position liegt, bleiben geladen, und eine Gruppe, die in den letzten 90 Sekunden benutzt wurde, wird nicht entladen. Dazu prüft ein kleiner Timer alle 3 Sekunden, ob sich deine Gruppe geändert hat, und wärmt die neue Gruppe im Hintergrund vor (Engine:Preload), auch wenn das Spiel keinen Zonenwechsel meldet. Nur unter Forever aktiv.

### Geändert: mehr Passagen jenseits der Reichweite
Was: Die Liste hatte nur die sechs nächsten angrenzenden Passagen gezeigt, die Passage Eschental nach Brachland fehlte deshalb. Jetzt sind es bis zu zwölf. Es kommen weiter nur Passagen, die an die Zone grenzen, in der du stehst.
Wie: SkuNav/Core.lua, GetAllMetaTargetsFromWp5, tPassagesWanted 12. Nur unter Forever aktiv.

### Datenpaket aus QuestieDB 1.1.3
Was: Das Forever-Datenpaket wurde aus der neuen QuestieDB 1.1.3 neu gebaut: 1713 Quests (+56), 3283 NPCs (+24, 6 entfallen), 647 Objekte (+4), 8977 Gegenstände (+11, 9 entfallen), dazu geänderte Angaben bei 182 Quests, 1252 NPCs, 123 Objekten und 440 Gegenständen.
Wie: navpack/build_dbpack.py und mk_questfill.py, Datei SkuPacks/DataPack_ForeverQuests.lua.

### Downloads
- Sku-Ever-0.47.zip, Sku-Ever-Spielordner.zip und SkuPacks.zip sind neu.
- Installer und alle Engine-Gruppen sind unverändert gegenüber 0.46.

## Sku-Ever 0.46 (20.11.2026)

### Kurzfassung
- Neu (nur Forever): Mit Strg+Pfeil runter blendet man in den Ziellisten (F9/F10 und Shift-F9/F10) alle Engine-Einträge aus und sieht nur Skus eigene Ziele. Ein zweites Strg+Pfeil runter bringt die vorherige Liste zurück. Das funktioniert auch auf einer mit Textfilter gesuchten Liste.
- Neu (nur Forever): In großen Zonen werden Passagen (Zonenübergänge) auch jenseits der Reichweite von 3000 m angezeigt, aber nur die, die an die Zone grenzen, in der man gerade ist.
- Wildtierausbildung (Fenster im Zauberbuch mit den Ausbildungspunkten) ist alphabetisch sortiert.
- Engine 17.6: Sumpfland (Wetlands) und die Anleger von Menethil neu aus den aktuellen Daten von Broesel33.

### Neu: Nur Sku-Ziele mit Strg+Pfeil runter
Was: In den Zielisten blendet Strg+Pfeil runter alle Einträge mit dem Zusatz Engine aus. Zweiter Druck stellt die Liste wieder her. Links, Rechts, Enter oder Tippen heben die Ansicht auf wie einen Textfilter. Die Questlisten sind nicht betroffen.
Wie: SkuZOptions/Core.lua, Funktion ToggleOnlySkuView, nutzt dieselben Listen wie der Textfilter, es wird nichts neu gebaut, nur ausgeblendet. Nur unter Forever aktiv.

### Neu: Passagen jenseits der Reichweite
Was: Ist man in einem Gebiet, das größer ist als die eingestellte Reichweite, fehlten die Passagen am Rand der Zone in der Liste. Jetzt erscheinen bis zu sechs Passagen, die an die aktuelle Zone grenzen, auch wenn sie weiter weg sind. Routen zu ihnen werden ebenfalls berechnet.
Wie: SkuNav/Core.lua, GetAllMetaTargetsFromWp5: Die Wegsuche läuft über die Grenze hinaus weiter, bis genug angrenzende Passagen gefunden sind (Obergrenze der Suche eingebaut), alle anderen Ergebnisse bleiben bei der Reichweite. Nur unter Forever aktiv.

### Geändert: Wildtierausbildung alphabetisch
Was: Die Liste im Fenster der Wildtierausbildung ist nach Namen sortiert.
Wie: SkuCore/trainerForever.lua, Sortierung beim Aufbau der Liste (nur Pet-Ausbildung).

### Engine 17.6: Sumpfland und Menethil
Was: Die Wegedaten und Ziele für Sumpfland wurden neu aufgebaut (Stand von Broesel33 vom 16.11.2026), dazu Nähte zu Loch Modan und Arathi. Anleger und Schiffe in Menethil liegen auf den neuen Anlegern. Die Engine bietet die Ziele Anleger und Am Schiff Auberdine in Menethil nicht mehr an, weil die Route in den Daten entfernt wurde.
Wie: SkuEngineZW (Engine_Data_Wetlands.lua, Engine_Targets_ZW.lua), SkuPacks/Engine_Index.lua, Engine-Revision 17.6.

### Downloads
- Sku-Ever-0.46.zip, Sku-Ever-Spielordner.zip, SkuPacks.zip (nur Engine_Index.lua) und SkuEngineZW.zip sind neu.
- Installer und die übrigen Engine-Gruppen sind unverändert gegenüber 0.45.

## Installer 1.7 und Login-Tool 4.2 (18.11.2026, im Release 0.45 ausgetauscht)

### Kurzfassung
- Das Login-Tool bricht unter Forever nicht mehr mit einer Fehlermeldung ab, wenn auf einem Bildschirm ohne Auswahl eine Pfeiltaste gedrückt wird.
- Charakter erstellen: Nach dem automatischen Erkennen der Spielversion wird die richtige Rasse angeklickt.

### Behoben: Login-Tool, Fehlermeldung "Specifically: t"
Was: Statt "nichts zum Auswählen auf diesem Bildschirm" erschien ein AutoHotkey-Fehlerfenster. Jetzt kommt wieder die Ansage.
Wie: In logintool/v2/includes/forever.ahk (FvMove) verdeckte die Schleifenvariable t die Übersetzungsfunktion T(), AutoHotkey unterscheidet Groß- und Kleinschreibung bei Namen nicht. Die Variable heißt jetzt tg.

### Behoben: Login-Tool, falsche Rasse nach Versionserkennung
Was: Wechselte das Tool nach dem Erkennen der Spielversion etwa von Classic auf TBC, klickte "neuen Charakter erstellen" die Rasse aus der alten Tabelle an (Orc statt Untoter).
Wie: detect.ahk baut nach dem Wechsel das Menü neu (BuildMainMenu).

### Installer 1.7
Was: Der Installer bringt das Login-Tool 4.2 auf bestehende Installationen.
Wie: Config.LoginToolVersion 4.2 (das Login-Tool-Paket im Release login-tool ist ersetzt), Version 1.7 in SkuInstaller.csproj; Sku-Ever-Installer.exe und installer-version.txt im Release 0.45 ausgetauscht.

## Sku-Ever 0.45 (18.11.2026)

### Kurzfassung
- Behoben: In 0.44 fehlten bei den neu gebauten Engine-Gruppen die Quest-Markierungen. Dadurch konnten Quest-Ziele in den Routenlisten und im Questbuch fehlen (Engine-Ziel nicht angeboten), wenn Sku in der Nähe irgendeinen Wegpunkt hatte. Betroffen waren Teldrassil und Dunkelküste, Schlingendorntal, Vorgebirge von Hillsbrad, Brachland, Feralas und Düstermarschen (Engine 17.4).

### Behoben: fehlende Quest-Markierungen in der Engine
Was: In den Zieldateien der Gruppen KD, SV, NB, KR, KA und KT stand bei keinem Ziel mehr die Markierung "ist Ziel einer Quest" (0 statt 1930, 2876, 4924, 7079, 4247 und 4268 Markierungen). Ohne sie blendet die Engine ein Ziel schon aus, wenn Sku in der Nähe irgendeinen Wegpunkt hat, mit ihr nur bei einem Wegpunkt gleichen Namens. Quest-Ziele waren deshalb nicht immer als Engine-Ziel wählbar.
Wie: Die Markierung wurde aus QuestieDB 1.1.2 neu gesetzt (mark_questtargets.py). Die Zahlen stimmen mit dem Stand vor 0.44 überein. Neu ist außerdem eine Pflichtprüfung (markcheck.sh), die vor jedem Einspielen Markierungen und Zeilenzahl der Zieldateien mit dem letzten Stand vergleicht.

### Downloads
- Sku-Ever-Spielordner.zip, SkuPacks.zip (nur Engine_Index.lua) und die Gruppen SkuEngineKD, SV, NB, KR, KA, KT sowie die Revisionsnummer 17.4 in KS und EK; Sku-Ever-0.45.zip nur mit neuer Versionsnummer.
- Installer (1.6) und die übrigen 12 SkuEngine-Gruppen sind unverändert gegenüber 0.44.

## Sku-Ever 0.44 (18.11.2026)

### Kurzfassung
- Schiffe: In Sturmwind kommt man jetzt über die Engine zuverlässig zum Anleger, aufs Schiff und wieder vom Schiff herunter. Dasselbe gilt für Auberdine (Engine 17.3).
- Neue Wegdaten der Engine für Teldrassil, Dunkelküste (Auberdine), Schlingendorntal, Vorgebirge von Hillsbrad, Brachland, Feralas, Düstermarschen und Tanaris, jeweils mit überarbeiteten Schiffsanlegern.
- Das Forever-Datenpaket (Quests, NPCs, Objekte, Gegenstände) ist neu aus QuestieDB 1.1.2 gebaut: 8 Quests mehr, 4 NPCs, 2 Objekte, 1 Gegenstand, dazu korrigierte Spawnpositionen.

### Behoben: Schiff in Sturmwind und Auberdine
Was: Mit den alten Engine-Daten gab es in Sturmwind vom Schiff herunter keine Route ins Gasthaus. Das Ein- und Aussteigen an den Anlegern in Sturmwind und Auberdine klappte nicht zuverlässig. Jetzt gibt es von "Am Schiff" eine Route (39 Punkte), und in Auberdine beginnt die Route am neuen Anleger.
Wie: Die Anlegerdaten stammen aus den aktualisierten WoW-NavigationData von Broesel33 (Stand 16.11.2026, Anleger auf eigenem Pier-Knoten). Neu gebaut wurden die Engine-Gruppen KD, SV, NB, KR, KA, KT, KS sowie in EK die Stadt Sturmwind (Engine_Data_Stormwind.lua, Engine_Targets_EK.lua). Das Wegpaket Dunkelküste (NavPack_DockDarkshore.lua) hat den neuen Anleger bei 6542.3/928.9. SkuPacks/Engine_Index.lua ist passend zusammengeführt; die Zeile für Das Sumpfland (Menethil) und deren Nähte bleiben unverändert, ebenso alle Wegpunkte und Routen von Sku. Die Engine-Software selbst (NavNetwork, EngineRoute.lua) ist unverändert.

### Aktualisiert: Datenpaket aus QuestieDB 1.1.2
Was: Das Datenpaket für Forever enthält jetzt 1657 Quests (vorher 1649), 3265 NPCs, 643 Objekte und 8975 Gegenstände. Rund 60 Quests, 54 Objekte, 154 Gegenstände und viele NPC-Spawnpositionen wurden korrigiert. Es ist nichts weggefallen.
Wie: SkuPacks/DataPack_ForeverQuests.lua wurde neu aus QuestieDB 1.1.2 gebaut (build_dbpack.py, mk_questfill.py) und je Abschnitt auf Syntax geprüft.

### Hinweis
Die Fahrt Sturmwind nach Auberdine ist im Spiel getestet (Route zum Anleger, Einsteigen, Ausstieg in Auberdine, Route zur Hippogryphenmeisterin). Der Rückweg Auberdine nach Sturmwind ist noch nicht im Spiel getestet.

### Downloads
- Sku-Ever-Spielordner.zip, SkuPacks.zip und die Gruppen SkuEngineKD, SV, NB, KR, KA, KT, KS, EK: mit der Änderung. Sku-Ever-0.44.zip: nur die neue Versionsnummer.
- Installer (1.6) und die übrigen 12 SkuEngine-Gruppen sind unverändert gegenüber 0.43.

## Sku-Ever 0.43 (17.11.2026)

### Kurzfassung
- Beim Levelup kommt keine Fehlermeldung mehr, dass Sku die geschützte Funktion SetHiddenGroupBuffs aufrufen wollte.

### Behoben: Fehlermeldung beim Levelup (SetHiddenGroupBuffs)
Was: Beim Levelup, und ebenso bei Talent- oder Spezialisierungswechsel, meldete das Spiel ADDON_ACTION_BLOCKED: Sku habe versucht, SetHiddenGroupBuffs aufzurufen, manchmal zusammen mit SetGroupBuffVisualAlerts. Die Meldung kommt nicht mehr.
Wie: Die Aura-Ende-Ansage (SkuCore/auraEnd.lua) schrieb alle halbe Sekunde eine Diagnosezeile ins Log und fragte dafür den Datenanbieter des Cooldown-Managers (GetOrderedCooldownIDs und die GetCooldownIDs der Anzeigen). Diese Abfrage baut Blizzards Zwischenspeicher neu auf, der dadurch als von Sku geschrieben galt. Beim Levelup liest Blizzards Layoutwechsel diesen Speicher und wird deshalb an SetHiddenGroupBuffs blockiert. Die Diagnosezeile liest jetzt nur noch die Felder der sichtbaren Symbole; die Ansage selbst ist unverändert.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.43.zip: mit der Änderung.
- Installer (1.6), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.42.

## Sku-Ever 0.42 (17.11.2026)

### Kurzfassung
- "Optionen Audiounterstützung" steht im Schnellmenü jetzt an dritter Stelle, direkt nach Sprachausgabe.
- Neue Installationen starten in den Ziel Optionen mit genau vier eingeschalteten Punkten.
- Das Installer-Startskript lädt jetzt aus Sku-Ever statt aus dem alten Repository.

### Geändert: Position im Schnellmenü
Was: Die Reihenfolge im Schnellmenü ist jetzt Lautstärke, Sprachausgabe, Optionen Audiounterstützung, Dial Targeting, Soft Targeting, Sonstiges. In 0.41 standen Dial Targeting und Soft Targeting davor.
Wie: Der Block 7.3 in SkuZOptions/Core.lua steht jetzt vor dem Einhängen von Dial Targeting und Soft Targeting; die Menüreihenfolge folgt der Einfügereihenfolge.

### Geändert: Startprofil, Ziel Optionen
Was: Eine Neuinstallation hat unter Monitor, Ziel Optionen nur diese Punkte an: Im Kampf für Spieler nicht Freundlich oder Feindlich und Level ansagen; Freundliche und feindliche Spieler ansagen; Spieler mit generischen Beschreibungen ansagen; Blizzard Zielname Ansage automatisch regeln. Nur Schlachtzugsymbol ansagen, Schlachtzugsymbole wiederholen und Sku-Schlachtzugsymbole automatisch setzen sind aus. Bestehende Einstellungen bleiben unverändert.
Wie: Abschnitt SkuMob in SkuEverStartProfile.lua setzt alle sieben Schalter ausdrücklich.

### Behoben: alte Verweise auf das frühere Repository
Was: Das Startskript installer/bootstrap/Install-SkuUpdater.ps1 lud aus Sku75/Sku-WoW-Addon-TBC und suchte SkuInstaller.exe; jetzt lädt es Sku-Ever-Installer.exe aus Sku75/Sku-Ever. Sku/README.md, die Login-Tool-Anleitung, das alte Release-Skript und die Installer-Dokumente zeigen auf Sku-Ever.
Wie: Textersetzungen; installer/shared/addon-catalog.json nennt jetzt Sku75/Sku-Ever, Sku-Ever-{version}.zip und den Begleitpaket-Tag v0.26 (das nicht angebotene Paket SkuAudioData entfernt), damit test_catalog_parity.py wieder besteht. Der Installer selbst ist unverändert (1.6), er liest diese Felder nicht.

### Behoben: Selbsttest des Installers
Was: SkuSelfTest selfupdateproof lud die nicht mehr vorhandene Datei SkuInstaller.exe; forevertest prüfte noch Anniversary, Era und die alten Versionsnummern 43/44. Beide laufen jetzt durch.
Wie: SelfTestProgram.cs nutzt Sku-Ever-Installer.exe, forevertest prüft nur noch Forever und 0.xx-Versionen.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.42.zip: mit den Änderungen.
- Installer (1.6), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.41.

## Sku-Ever 0.41 (17.11.2026)

### Kurzfassung
- Im Schnellmenü (unterster Punkt im Sku-Menü) steht als dritter Punkt "Optionen Audiounterstützung". Darin stellst du Blizzards Kampf-Audiohinweise ein, ohne durch das ganze Spielmenü zu gehen: Allgemein, eigene Gesundheit, eigene Ressource und Gesundheit des Ziels.

### Neu: Optionen Audiounterstützung im Schnellmenü
Was: Neuer Punkt im Schnellmenü zwischen Sprachausgabe und Sonstiges. Er ist eine Fernbedienung für die Kampf-Audiohinweise aus dem Spielmenü (Optionen, Audiounterstützung); jede Änderung gilt auch dort und umgekehrt.
- Allgemein: Hauptschalter, Sprechgeschwindigkeit, Kampfbeginn ansagen, Kampfende ansagen, Zielnamen ansagen.
- Eigene Gesundheit ansagen: die Einstellung selbst (Aus oder alle 10 bis 50 Prozent), dann Format, Stimme, Drosselung und Lautstärke.
- Eigene Ressource ansagen (Name je nach Ressource, zum Beispiel Mana): dieselben Unterpunkte. Zeigt das Spiel eine zweite Ressource an, bekommt sie ein eigenes Untermenü.
- Gesundheit des Ziels ansagen: die Einstellung selbst, dann Format, Wenn das Ziel stirbt, Stimme, Drosselung und Lautstärke.
Namen und Werte kommen aus dem Spiel und stehen damit in der Sprache des Clients. Steht eine Ansage auf Aus, sagen ihre Unterpunkte "deaktiviert".
Wie: Neue Funktion GameOptions:AudioAssistMenuBuilder in SkuCore/gameOptions.lua. Sie sucht in Blizzards Einstellungen die Kategorie mit der Einstellung CAAEnabled, nimmt die Zeilen über ihre Variablen (CAAEnabled, PROXY_CAA_SPEED, CAASayCombatStart, CAASayCombatEnd, CAASayTargetName; CAAPlayerHealthPercent, PROXY_CAA_PLAYER_RESOURCE_1_PERCENT, PROXY_CAA_PLAYER_RESOURCE_2_PERCENT, CAATargetHealthPercent) und hängt unter jede Ansage die Zeilen, die Blizzard ihr per SetParentInitializer zuordnet. Gebaut werden die Einträge mit demselben BuildInitializer wie im Spieloptionen-Abbild. Eingehängt in SkuZOptions/Core.lua (Schnellmenü, Abschnitt 7.3), Menüname ACC_AudioAssistTitle in deDE, enUS und frFR.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.41.zip: mit dem neuen Menü.
- Installer (1.6), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.40.

### Hinweis zum Stand
- Im Spiel noch nicht getestet. Die Variablennamen stammen aus Blizzards Classic-Code; weicht WoW: Forever bei einem Namen ab, fehlt das betreffende Untermenü.

## Sku-Ever 0.40 (17.11.2026)

### Kurzfassung
- Der Chat (Shift+F2) lässt sich wieder bedienen, auch wenn ein Reiter noch leer ist. Ein leerer Reiter sagt jetzt seinen Namen und "Leer", der Wechsel zu anderen Reitern funktioniert immer.

### Behoben: Fehler im Chat bei leeren Reitern
Was: Ein neuer Charakter hat vier Chat-Reiter (Standard, Kommunikation, Anderes, Flüstern), die leer sind, bis die erste passende Nachricht kommt. Öffnete man den Chat mit Shift+F2 auf einem leeren Reiter, blieb Sku stumm. Jede weitere Chat-Taste (Pfeil hoch, Pfeil runter, Strg+Enter und auch Pfeil links und rechts zum Reiterwechsel) erzeugte einen Lua-Fehler, der Chat ließ sich nicht mehr lesen. Jetzt sagt ein leerer Reiter beim Öffnen und beim Wechsel seinen Namen und "Leer". Pfeil hoch, Pfeil runter und Strg+Enter sagen auf einem leeren Reiter nur "Leer". Pfeil links und rechts wechseln immer den Reiter. Fehlen die Reiter ganz, legt Sku sie beim Öffnen des Chats neu an.
Wie: In SkuChat/Core.lua las der Klick-Handler der Chattasten (OnSkuChatToggle OnClick) die aktuelle Zeile und griff ohne Prüfung auf tLineData.itemLinks zu; bei leerer History war tLineData nil. Jetzt fängt der Handler das ab: Hoch, Runter und Strg+Enter lesen nur "Leer" vor, alle anderen Tasten laufen mit einer leeren Zeile weiter. SkuChat:ReadLine sagt bei leerem Reiter "Leer", beim Reiterwechsel mit dem Reiternamen davor. Das Anlegen der Standardreiter ist aus PLAYER_ENTERING_WORLD in die neue Funktion SkuChat:CreateDefaultTabsIfMissing gezogen; OpenChat und der Klick-Handler rufen sie zusätzlich auf, falls die Einrichtung beim Betreten der Welt mit einem Fehler abgebrochen ist. Im Kampf legt sie von einer Chattaste aus keine Reiter an, weil die Reiter sichere Schaltflächen sind.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.40.zip: mit der Korrektur.
- Installer (1.6), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.39.

### Hinweis zum Stand
- Der Fix ist im Spiel noch nicht getestet. Den genauen Fehlertext des Testers kennen wir nicht; die Ursache passt zu seiner Beschreibung.

## Sku-Ever 0.39 (16.11.2026)

### Kurzfassung
- Auf WoW: Forever hörst du den Namen eines Ziels (Tab, Rundum-Zielwahl, Fokus) nicht mehr doppelt. Die Gegner-Lebenspunkte bleiben, in Instanzen bleibt Blizzards Namensansage an.
- Neuer Schalter unter Monitor, Ziel Optionen: "Blizzard Zielname Ansage automatisch regeln". Aus gibt dir die Einstellung des Spiels zurück.
- Ziele, die auf mehreren Ebenen stehen (zum Beispiel Wachtmeisterin Aonda und Coriella Calmbreeze in Zephras), werden pro Ebene angeboten, auch im Questbuch. Die Route endet auf der gewählten Ebene (Engine 17.2).
- Ein Menüeintrag "Questie" erzeugte beim Aufbau der Tastenbelegung einen Fehler im Protokoll. Das ist behoben.

### Behoben: Gegnername doppelt (nur WoW: Forever)
Was: Wer ein Ziel gewählt hat, hörte den Namen zweimal: einmal mit der Gesundheit, einmal mit Name und Stufe. Die erste Stimme ist die Kampf-Audioansage des Spiels (Combat Audio Alerts, "Zielname"), die zweite Sku. Zusätzlich sprach Sku den Namen bei einem Zielwechsel durch Weiche Interaktion doppelt aus.
Wie: SkuMob/Core.lua (ApplyBlizzardTargetName) stellt die Spiel-Einstellung CAASayTargetName außerhalb von Instanzen auf aus und in Instanzen auf an, nie im Kampf. Die Zielgesundheit des Spiels bleibt an. Die Doppelansage durch Weiche Interaktion ist über eine kurze Sperre je Ziel (0,6 s) und durch Weglassen des Namensteils in der Zielansage (innerhalb von 5 s) behoben.

### Neu: Schalter für die Blizzard-Namensansage
Was: Monitor, Ziel Optionen, "Blizzard Zielname Ansage automatisch regeln" (Standard: an). Ausgeschaltet stellt Sku die ursprüngliche Einstellung des Spiels wieder her, wer die Stimme des Spiels draußen mag, kann sie so zurückholen.
Wie: SkuMob/Options.lua (blizzardTargetNameAuto, blizzardTargetNameOriginal), Texte in locales deDE, enUS, frFR. Der Schalter gibt es nur auf Forever.

### Neu: Ziele auf mehreren Ebenen (Engine 17.2)
Was: Ein Ziel kann an derselben Stelle mehrere feste Knoten haben, einen pro Ebene. Die Engine nahm bisher immer den tiefsten. Jetzt steht es wie bei WowVision pro Ebene in den Listen ("Name, Ebene n von N"), im Questbuch und bei Nahe Routen gibt es unter jedem Einstiegspunkt einen Eintrag je Ebene, und die Route endet auf dem Knoten der gewählten Ebene. Ohne Wahl nimmt sie die kürzeste Route über alle Knoten.
Wie: SkuNav/EngineRoute.lua (tNodesAt, Engine:TargetFloors, tExpandTargetFloors, Route mit Zielhöhe), SkuNav/Options.lua (AddEngineEntryPointsForTargets, targetZ). Gilt nur in den Gebieten mit Merkmal wv.

### Behoben: Menüeintrag "Questie"
Was: Beim Aufbau der Tastenbelegung wurde das Objekt des Addons Questie als Menüname genommen; im Protokoll stand "menu node without text name".
Wie: SkuCore/Options.lua prüft, dass die Kategorie-Konstante ein Text ist.

### Engine-Nummer
Engine 17.2.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.39.zip: mit den Änderungen.
- Installer (1.6), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.38.

### Hinweis zum Stand
Im Spiel bestätigt: kein doppelter Name außerhalb von Instanzen, Gegner-HP bleiben, der Schalter wirkt in beide Richtungen; Ebenenwahl bei Aonda (Questbuch) und Coriella (Ziele-Liste). Noch nicht getestet: der Name in Instanzen (einmal, doppelt oder gar nicht).

## Sku-Ever 0.38 (16.11.2026)

### Kurzfassung
- Verkaufen im Auktionshaus funktioniert wieder. Sku rundet jeden Preis auf ganze Silber, weil das Auktionshaus von WoW: Forever Preise mit Kupfer ohne Antwort verwirft.

### Behoben: Einstellen im Auktionshaus blieb stumm und blockierte das Auktionshaus
Was: Ein Gegenstand mit einem Preis in Kupfer (zum Beispiel 97 Kupfer) wurde nicht eingestellt. Sku sagte nichts, der Gegenstand blieb in der Tasche, und danach kam bei jedem weiteren Einstellen und bei Suchen nur noch "Bitte kurz warten und nochmal versuchen", bis zum nächsten Einloggen. Mit einem Preis von 1 Silber ging derselbe Gegenstand durch. Jetzt rundet Sku Sofortkaufpreis, Startgebot, den übernommenen Marktpreis und den Preis pro Stück aus dem Gesamtpreis auf das nächste ganze Silber, mindestens 1 Silber. Nach der Eingabe sagt Sku den gerundeten Preis an.
Wie: Das Verkaufsfenster des Spiels hat auf WoW: Forever kein Kupferfeld, das Auktionshaus nimmt nur ganze Silber an. C_AuctionHouse.SupportsCopperValues() meldet dort aber "ja", und nur dann hatte Sku bisher gerundet. Ein Post mit Kupfer ging deshalb unverändert an den Server, der ihn ohne Antwort verwarf; das Nachrichtensystem des Auktionshauses (IsThrottledMessageSystemReady) blieb danach belegt. In SkuCore/auctionHouseForever.lua rundet die neue Funktion tSilverOnly jetzt immer: bei der Preiseingabe (tParseMoney), beim Startgebot, beim Marktpreis, beim Gesamtpreis und noch einmal unmittelbar vor dem Einstellen (AHF:PostDraft). Gefunden mit vorübergehenden Protokollzeilen im Spiel, die nicht im Release sind.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.38.zip: mit der Korrektur.
- Installer (1.6), SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.37.

### Hinweis zum Stand
- Getestet im Spiel: Mit einem Preis von 1 Silber ließ sich die Schriftrolle einstellen, mit 97 und 99 Kupfer nicht.
- Die Rundung selbst ist im Spiel noch nicht getestet.

## Sku-Ever 0.37 (16.11.2026)

### Kurzfassung
- Mit englischem Spiel-Client spricht Sku-Ever durchgehend Englisch. Neu ist dafür das englische Sprachpaket, der Installer 1.5 bietet es an.
- Eine Erstinstallation auf einem englischen Client bekommt das Startprofil in Englisch, die Rundum-Zielwahl bleibt dabei aus.
- Sieben Ansagen und Meldungen, die bisher nur Deutsch kannten, gibt es jetzt auch auf Englisch.
- Der Installer aktualisiert auch, während WoW läuft. Danach reicht /reload im Spiel.

### Nachtrag: Installer 1.6 (16.11.2026)
Was: Die heruntergeladene Datei Sku-Ever-Installer.exe richtet nur noch ein. Sie legt die feste Kopie unter %LOCALAPPDATA%\SkuEverUpdater ab, startet sie und beendet sich. Die feste Kopie legt die heruntergeladene Datei still in den Papierkorb und sagt auf dem ersten Bildschirm, dass Sku-Ever ab jetzt über die Desktop-Verknüpfung startet. Die Verknüpfung heißt jetzt "Sku-Ever installieren und aktualisieren" (englisch "Sku-Ever install and update"), die alte "Sku-Ever Updater" wird entfernt.
Warum: Eine heruntergeladene exe kann sich nicht selbst aktualisieren. Wer sie statt der Verknüpfung startete, blieb auf ihrer alten Nummer und bekam bei jedem Start erneut dieselbe Selbstaktualisierung angeboten.
Wie: Neue Datei installer/SkuInstaller/Bootstrap.cs. HandOff (Program.cs, ganz am Anfang) übergibt an die feste Kopie mit --remove-bootstrap und --bootstrap-pid. StartRemoval wartet, bis die heruntergeladene Datei beendet ist, und legt sie per SHFileOperation in den Papierkorb, nur wenn sie laut Versionsangaben ein Sku-Ever-Installer ist und nicht im Ordner der festen Kopie liegt. Ältere heruntergeladene Kopien (bis 1.5) übergeben nicht selbst; sie aktualisieren die feste Kopie und starten sie mit --self-updated. Dann erkennt die feste Kopie den startenden Prozess als heruntergeladenen Installer und entfernt ihn genauso. Shortcut.cs: neuer Name, alte Verknüpfungen mit unserem früheren Namen und unserem Ziel werden gelöscht.
Downloads: Nur Sku-Ever-Installer.exe und installer-version.txt im Release 0.37 sind ausgetauscht.

### Neu: Englisches Sprachpaket im Installer 1.5
Was: Der Installer bietet neben "SkuAudioData German Fast" jetzt "SkuAudioData English" an. Ist der Installer auf Englisch eingestellt, ist das englische Paket vorgewählt. Ein Update behält das Paket, das schon installiert ist. Die Homepage hat einen eigenen Download für die englische Sprachausgabe.
Wie: Das Paket ist SkuAudioData_en aus dem SkuAddon (Version 12, GPL), mit WoW-Version 16001 in der TOC. Es liegt wie die anderen Begleitpakete im Release v0.26. In installer/SkuInstaller/Config.cs steht es als zweites Sprachpaket, Program.cs wählt die Vorgabe nach der Installer-Sprache. Bisher gab es nur das deutsche Paket. Ein englischer Client fand dann kein passendes Paket: Die Sku-Stimme fiel auf die Windows-Sprachausgabe zurück, und die Aura-Klänge, die nur im Sprachpaket liegen, blieben stumm.

### Neu: Installer aktualisiert bei laufendem Spiel
Was: Der Installer verlangt nicht mehr, dass World of Warcraft geschlossen ist. Er aktualisiert auch bei laufendem Spiel, danach reicht /reload. Kam ein ganz neues Addon dazu (zum Beispiel eine neue SkuEngine-Gruppe), sagt die Zusammenfassung, dass das Spiel einmal neu gestartet werden muss, weil WoW neue Addon-Ordner nur beim Start findet. Erforderliche Spieleinstellungen schreibt er nur bei geschlossenem Spiel und sagt sonst, dass sie beim nächsten Lauf mit geschlossenem Spiel folgen.
Wie: In installer/SkuInstaller/ProgressForm.cs entfällt die Abfrage "Bitte World of Warcraft schließen". Bei laufendem Spiel überschreibt der Installer die Dateien an Ort und Stelle (OverwriteInPlace, gab es schon für Code-Updates), jetzt auch für Sprachpakete und neue Ordner. InstallRunner merkt sich, ob das Spiel lief (GameWasRunning), lässt dann GameSettings.Apply aus, weil das Spiel seine Config.wtf beim Beenden überschreibt, und wählt die passende Schlusszeile (neu: summary.restartNew und summary.settingsLater in Loc.cs, deutsch, englisch, französisch).

### Behoben: Startprofil auf einem englischen Client
Was: Das Startprofil für Erstinstallationen wurde auf einem deutschen Client gespeichert. Auf einem englischen Client schaltete es die Rundum-Zielwahl ein statt aus, der Tastenklang dazu blieb stumm, und Chat-Reiter und Übersichtsseiten hießen deutsch (zum Beispiel "Flüstern", "Allgemeines").
Wie: Einige Einstellungen speichert Sku als Text der Client-Sprache, etwa "Aus" oder die Namen der Chat-Reiter. Am Ende von Sku/SkuEverStartProfile.lua nennt die Tabelle SkuEverStartProfileLocaleKeys zu jedem dieser deutschen Werte den Schlüssel der Sprachdatei. Beim Anlegen des Profils (SkuOptions:OnInitialize in SkuZOptions/Core.lua) setzt Sku auf jedem nicht deutschen Client den Text der Client-Sprache ein. Der Pfad des Kampfklangs zeigt dabei auf das installierte Sprachpaket. Vorhandene Einstellungen werden wie bisher nie angefasst.

### Behoben: Ansagen nur auf Deutsch
Was: Diese Ansagen und Chat-Meldungen kamen auch auf einem englischen Client auf Deutsch:
- Sku Datenbank Fehler (SkuDeferredData.lua, SkuDB/ChunkLoader.lua)
- Keine Beacon-Sounds gefunden (SkuCore/companionPacks.lua)
- Aktive Suchen abfragen: "Aktiv", "unbekannt", "Keine Suche aktiv" (SkuCore/minimapScanner.lua)
- Chat verdecken: "Chat sichtbar", "Chat verdeckt" (SkuZOptions/Core.lua)
- Dungeonbrowser: "kein aktiver Eintrag" (SkuCore/dungeonBrowser.lua)
- Navigationsaufgaben: "hoch von", "neigen auf" (SkuNav/specialNavigationTasks.lua)
Wie: Die Texte laufen jetzt über Sku.deEn mit deutschem, englischem und französischem Text.

### Behoben: Erkennung von Spieltexten
Was: Der Knopf "Ignorieren" im Spiel-Popup wurde nur auf einem deutschen Client automatisch geklickt. Der Gebietsname "Höhle der Nebel" (vor den Höhlen des Wehklagens) hatte in der englischen Sprachdatei noch den deutschen Text, die Gebietserkennung griff dort auf Englisch nicht.
Wie: SkuCore/Core.lua vergleicht den Knopftext zusätzlich mit "Ignore" und mit dem Text, den das Spiel selbst dafür verwendet (IGNORE_DIALOG). In locales/enUS.lua steht jetzt der englische Gebietsname "Cavern of Mists".

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.36.zip: mit den Korrekturen.
- Sku-Ever-Installer.exe, installer-version.txt: Installer 1.5.
- SkuAudioData_en.zip: neu, im Release v0.26.
- SkuPacks und die 20 SkuEngine-Gruppen sind unverändert gegenüber 0.36.

### Hinweis zum Stand
- Mit einer Codeprüfung aller Texte gefunden. Im Spiel mit englischem Client noch nicht getestet, ebenso wenig der Installer 1.5 mit englischem Paket und bei laufendem Spiel.
- Testbefehle für Entwickler (/skudebug, /skuspec, Datenbankwerkzeuge, Wegpack-Diagnose) sprechen weiter nur Deutsch.

## Sku-Ever 0.36 (16.11.2026)

### Kurzfassung
- Die neuen Forever-Gebiete Zephras, Hyjal, Shen'dralas und Riverglades laufen jetzt komplett über die Engine, so wie bei WowVision (Engine 15 bis 17). Die vier Wegpakete dafür gibt es nicht mehr.
- Dalaran (der alte Krater im Alteracgebirge) läuft ebenfalls über die Engine und ist mit dem Hügelland verbunden (Engine 17.1). Das Wegpaket Dalaran ist entfernt.
- Mehrstöckige Orte: Die Engine merkt sich die Ebene der laufenden Route, fragt nur wenn nötig nach der Ebene und bietet Ziele ohne festen Knoten pro Ebene an ("Name, Ebene 2 von 3").
- Das Questbuch baut seine Routenlisten nicht mehr mit mehreren Sekunden Hänger auf.
- Namen mit Wortteilen wie "nan" bringen die Sprachausgabe nicht mehr zum Abbruch.
- Installer 1.4: installiert die vier neuen Engine-Ordner mit.

### Neu: Neue Gebiete komplett über die Engine
Was: In Zephras, Hyjal, Shen'dralas und Riverglades hat Sku keine eigenen Wege. Dort stehen jetzt alle Ziele aus den WowVision-Daten in F9, Shift-F10 und im Questbuch, ohne dass Ziele wegen eines nahen Sku-Wegpunkts versteckt werden. Die Routen laufen über dieselben Daten wie bei WowVision.
Wie: Vier neue Engine-Addons (SkuEngineZE, SkuEngineHY, SkuEngineSD, SkuEngineRG) mit dem Merkmal wv in Engine_Index.lua (SkuEngineGroups). In SkuNav/EngineRoute.lua entfällt für solche Gruppen der 30-Yard-Test gegen Sku-Wegpunkte; die Spawn-Wegpunkte des Datenpakets zählen dort nicht als Ziele. Die Wegpakete NavPack_ZephrasIsle, NavPack_MountHyjal, NavPack_Shendralas und NavPack_Riverglades sind aus SkuPacks entfernt (sonst gäbe es jedes Ziel doppelt).

### Neu: Ebenen wie bei WowVision
Was: Der Client meldet keine Spielerhöhe. Die Engine nimmt jetzt wie WowVision erst die Ebene der laufenden Route (der Routenpunkt, der dir am nächsten ist), dann die zuletzt bekannte Höhe, und fragt erst dann nach der Ebene. Ziele ohne festen Knoten auf mehreren Ebenen stehen pro Ebene in der Liste ("Name, Ebene n von N"). Die Route endet auf der gewählten Ebene.
Wie: SkuNav/EngineRoute.lua (RouteHeightAt, PlayerHeight, tExpandTargetFloors); gilt nur in den Gebieten mit Merkmal wv.

### Neu: Dalaran über die Engine (Engine 17.1)
Was: Der Dalaran-Krater gehört zur Gruppe NB (Hillsbrad, Alterac, Arathi, Hinterland), seine Wege sind mit dem Hügelland verbunden. Innerhalb eines Kastens um Dalaran gilt dasselbe Verhalten wie in den neuen Gebieten, im Rest der Gruppe bleibt alles wie bisher. Offline geprüft: 634 von 640 Zielen sind vom Hügelland aus erreichbar (sechs Ziele liegen an Stellen ohne begehbaren Boden), und von jedem begehbaren Punkt in Dalaran gibt es eine Route ins Hügelland.
Wie: Engine_Index.lua: die Gruppe NB hat ein Feld wvbox. SkuNav/EngineRoute.lua (tWvAt) entscheidet pro Punkt, ob WV-Verhalten gilt; die Suche geht über alle Gruppen, weil sich die Zonenkästen überlappen. SkuNav/Options.lua: F9 blendet im WV-Bereich die Spawn-Wegpunkte des Datenpakets aus. NavPack_Dalaran ist entfernt.

### Verbessert: Questbuch, Routenlisten
Was: Der Aufbau der Routenlisten im Questbuch brauchte in großen Gebieten mehrere Sekunden.
Wie: SkuQuest/Options.lua (BuildSortedUniqueRouteWps) prüft doppelte Einträge mit einer Nachschlagetabelle statt die ganze Liste für jeden Eintrag zu durchsuchen.

### Behoben: Sprachausgabe bei "nan"
Was: Ein Namensteil wie "nan" (zum Beispiel in "Der Verzicht der Shal'nan") wurde als Zahl behandelt und brachte die Sprachausgabe zum Abbruch; der Name wurde nicht vorgelesen.
Wie: Libs/SkuVoice-1.0 (TokenizeNumberToAudio) spricht Zahlenwerte wie nan oder inf als normalen Text.

### Engine-Nummer
Engine 17.1. Die Nummer zählt jetzt in Schritten von 0,1.

### Downloads
- Sku-Ever-Spielordner.zip: Sku, SkuPacks und alle SkuEngine-Ordner (jetzt mit ZE, HY, SD, RG).
- Sku-Ever-0.36.zip, SkuPacks.zip und je ein Zip pro SkuEngine-Ordner: dieselben Teile einzeln, werden vom Installer benutzt.
- Installer 1.4: installiert auch die vier neuen Engine-Ordner. Ältere Installer aktualisieren sich selbst. Wer von Hand installiert, kopiert die neuen SkuEngine-Ordner mit und löscht die alten Wegpakete NavPack_Dalaran, NavPack_MountHyjal, NavPack_Riverglades, NavPack_Shendralas und NavPack_ZephrasIsle aus dem Ordner SkuPacks.
- Sprachausgabe und Beacon-Töne bleiben unverändert bei Version 0.26.

### Hinweis zum Stand
Die Engine-Routen in den neuen Gebieten und in Dalaran sind offline mit Zufallsrouten geprüft; im Spiel sind sie noch nicht vollständig getestet (Ebenenfrage in Zephras, Dalaran mit Ein- und Ausgang). Der Fix am Questbuch ist im Spiel bestätigt.

## Sku-Ever 0.35 (15.11.2026)

### Kurzfassung
- Keine Fehlermeldung mehr bei Rufen und Emotes von NSCs im Chat, zum Beispiel in der Tiefenbahn.
- Fokus setzen auf ein Ziel mit geschütztem Namen bricht nicht mehr mit einem Fehler ab, Sku sagt stattdessen "Name geschützt, Fokus nicht möglich".
- Setzt du den Spiel-Fokus auf ein Ziel mit geschütztem Namen, liest Sku den Namen über die Spielstimme vor.

### Behoben: Fehler im Chat bei Rufen und Emotes von NSCs
Was: Nach Rufen, Sprüchen und Emotes von NSCs (in der ersten Instanz und in der Tiefenbahn beobachtet) kam immer wieder die Fehlermeldung "HistoryKeeper.lua:9: attempted to index a table that cannot be accessed while tainted (execution tainted by 'Sku')", an einem Abend 33 Mal. Die Chat-Ansage selbst lief weiter.
Wie: Sku liest die Chat-Nachrichten selbst (SkuChat/Core.lua) und holt für jede eine Verlaufsnummer vom Chatverlauf des Spiels (ChatHistory_GetAccessID). Bei NSC-Rufen kann der Absender seit dem 13.11.2026 ein geheimer Wert sein. Das Spiel legt ihn in seiner eigenen Verlaufsliste ab, und ab dann ist diese ganze Liste für Addons gesperrt: jeder weitere Zugriff von Sku bricht ab. Die bisherige Prüfung in SkuChat_SafeAccessID sah nur nach, ob die Werte der einzelnen Nachricht geheim sind, nicht ob die Liste gesperrt ist. Jetzt läuft der Zugriff unter pcall. Verweigert ihn das Spiel, bekommt die Nachricht keine Verlaufsnummer. Die Nummer dient nur der Gruppierung im Chatverlauf, die Nachricht wird ganz normal angezeigt und angesagt.

### Behoben: Fokus setzen auf ein Ziel mit geschütztem Namen
Was: Die Tasten zum Setzen von Fokus 1 bis 8 brachen bei manchen Zielen mit dem Fehler "skuFocus.lua:208: attempt to compare local 'aFocusTargetName' (a secret string value)" ab. Jetzt sagt Sku "Name geschützt, Fokus nicht möglich".
Wie: Sku-Fokus baut aus dem Namen des Ziels ein Anvisier-Makro ("/tar Name", SkuFocus:SetFocusUnitName in SkuCore/skuFocus.lua). Auf WoW: Forever kann UnitName("target") einen geheimen Namen liefern. Den darf ein Addon weder vergleichen noch in einen Text einsetzen, deshalb lässt sich das Makro für solche Ziele nicht bauen. SetFocusUnitName prüft den Namen jetzt zuerst mit Sku.IsSecret und sagt in dem Fall die Meldung an, statt abzubrechen.

### Geändert: Ansage beim Spiel-Fokus
Was: Setzt du den Fokus des Spiels selbst (Fokus-Taste des Spiels, /focus) auf ein Ziel mit geschütztem Namen, sagt Sku "Fokus festgelegt auf" und den Namen.
Wie: Die Ansage (announceGameFocus in SkuCore/skuFocus.lua) setzte den Namen mit dem Ansagetext zusammen, das hätte bei einem geheimen Namen denselben Fehler ausgelöst. Ein geheimer Name geht jetzt über SkuVoice:SpeakSecretText an die Sprachausgabe des Spiels, ein lesbarer Name wie bisher über die normale Ansage.

### Downloads
- Sku-Ever-Spielordner.zip, Sku-Ever-0.35.zip: mit den beiden Korrekturen. Alle anderen Pakete (SkuPacks, die 16 SkuEngine-Gruppen) und der Installer sind unverändert gegenüber 0.34.

### Hinweis zum Stand
- Getestet im Spiel (auf 0.32): Nach dem Reload keine Fehlermeldungen mehr.
- Noch nicht gezielt getestet: die Fokus-Ansage bei einem Ziel mit geschütztem Namen.

## Sku-Ever 0.34 (15.11.2026)

### Kurzfassung
- Das Questbuch baut seine Routenlisten schneller auf: Der Routen-Scan (etwa 60 ms) und die Engine-Einstiegspunkte (etwa 65 ms) werden nicht mehr bei jedem Schritt durch das Questmenü neu berechnet.
- Die Aktualisierung der Quest-Marker läuft in Salven (3 bis 9 Aufrufe pro Sekunde) nur noch einmal pro Sekunde, das beseitigt kurzes Ruckeln.
- Engine 14 (kleiner Unterbau für Sonderziele, ohne sichtbare Änderung).

### Verbessert: Questbuch, Routenliste
Was: Beim Durchgehen eines Questziels (Annahme, Ziel, Abgabe) wurde bei jedem Schritt derselbe Routen-Scan in der Umgebung (etwa 62 ms, vier Mal hintereinander) und die Berechnung der Engine-Einstiegspunkte (etwa 65 ms) wiederholt, obwohl der Spieler stillstand.
Wie: SkuQuest/Options.lua (CreateRtWpSubmenu) merkt sich das Ergebnis des Scans 10 Sekunden, solange Position und Reichweite gleich bleiben. SkuNav/EngineRoute.lua (Engine:EntryPoints) merkt sich die Einstiegspunkte ebenso 10 Sekunden pro Position. Gemessen mit einer temporären Zeitmessung, die nicht im Release ist.

### Verbessert: Quest-Marker ruckeln nicht mehr
Was: Quest-Ereignisse kommen in Salven; jeder Aufruf der Marker-Aktualisierung kostete etwa 11 ms, bis zu neun Mal in einer Sekunde.
Wie: SkuQuest/Core.lua (UpdateZoneAvailableQuestList): Ein Aufruf innerhalb einer Sekunde nach dem letzten wird nicht sofort ausgeführt, sondern es folgt EIN Nachlauf nach der Salve. Ein erzwungener Aufruf (Einstellung geändert) läuft sofort.

### Engine-Nummer
Engine 14. In SkuNav/EngineRoute.lua gibt es neu eine (leere) Liste für Sonderziele mit Höhenangabe; ein Test mit einem Ziel in Sturmwind wurde wieder entfernt. Alle SkuEngineXX-Addons und SkuPacks tragen die neue Revision.

## Sku-Ever 0.33 (15.11.2026)

### Kurzfassung
- Mehrstöckige NPCs (zum Beispiel die Verzauberkunst-Lehrerin im Turm von Azora) stehen in den Routenlisten jetzt zusätzlich als Engine-Ziel, auch wenn Sku einen Wegpunkt dafür hat. Der Engine-Weg endet auf der Etage des NPCs (Engine 12).
- Das Datenpaket (Quests, NPCs, Objekte) ist mit QuestieDB 1.1.1 neu gebaut: 1649 Quests und 3261 NPCs, dazu Quest-Korrekturen aus der neuen Datenbank.
- Neue Einstellung: Abstand der automatischen Pet-Gesundheitsansage im Kampf, wählbar 5, 10, 15 oder 20 Sekunden (Standard 10).

### Neu: Mehrstöckige NPCs als Engine-Ziel
Was: Skus Wegpunkte haben keine Höhe, ein Sku-Weg zu einem NPC in einem mehrstöckigen Gebäude kann auf der falschen Etage enden. Die Engine kennt die Etage des NPCs. Bisher blendete sie ihr Ziel aus, sobald Sku einen Wegpunkt in der Nähe hatte.
Wie: SkuNav/EngineRoute.lua (tMultiFloor, NON_NPC_KINDS): Lehrer, Questgeber, Händler und ähnliche NPCs an Stellen mit mehreren Etagen werden in der Zielliste (Umschalt-F10) zusätzlich als Engine-Eintrag gezeigt. Skus eigene Einträge bleiben unverändert; die Einstiegspunkte ändern sich nicht. Folge: solche NPCs stehen zweimal in der Liste (Sku und Engine).

### Verbessert: Datenpaket mit QuestieDB 1.1.1
Was: Aktualisierte Quest-, NPC-, Objekt- und Gegenstandsdaten, Quest-XP und Übersetzungen aus QuestieDB 1.1.1.
Wie: navpack/build_dbpack.py mit der neuen Datenbank neu gebaut, danach die Quest-Korrekturen und das Ausblenden technischer Platzhalter-NPCs wie bisher angewendet. Die Objekt-Nummern blieben stabil (14 neue), die Wegpakete bleiben gültig. SkuPacks/DataPack_ForeverQuests.lua.

### Neu: Abstand der Pet-Ansage einstellbar
Was: Einstellungen, Allgemein: "Pet-Gesundheit im Kampf: Abstand der Ansagen" mit 5, 10, 15 oder 20 Sekunden. Gilt ab dem nächsten Kampf. Ein Schwellenwert (nur unter 30 Prozent) ist nicht möglich, weil der Wert auf Forever geheim ist.
Wie: SkuCore/petHealth.lua (tPetHealthInterval) und SkuCore/Options.lua (Einstellung petHealthInterval, Standard 10).

### Engine-Nummer
Engine 12. Alle SkuEngineXX-Addons und SkuPacks tragen die neue Revision.

## Sku-Ever 0.32 (15.11.2026)

### Kurzfassung
- Quest-Ziele im Questbuch (zum Beispiel Questgeber im Turm von Azora) landen jetzt auf der richtigen Ebene: die Engine nimmt das Ziel mit gleichem Namen aus ihrem Katalog, statt irgendeine Ebene am Zielpunkt zu wählen (Engine 10).
- Im Questbuch bietet die Engine ihre Ziele jetzt auch unter den Sku-Einstiegspunkten an, nicht nur unter den Engine-Einstiegspunkten.
- "Route umdrehen" (Strg-Umschalt-Z) funktioniert jetzt auch nach einer Engine-Route (Engine 11).

### Behoben: falsche Ebene bei Quest-Zielen
Was: Ein Ziel aus dem Questbuch hat nur x/y, keine Höhe. Die Engine nahm bisher nur bei fast exaktem Treffer das eigene Ziel; sonst die kürzeste Route zu irgendeiner Ebene am Zielpunkt. In Türmen mit mehreren Ebenen (Turm von Azora) war das oft die falsche.
Wie: SkuNav/EngineRoute.lua (tCatalogTargetFor): exakter Treffer, sonst der nächste Katalogeintrag gleichen Namens innerhalb von 10 Yard. Engine:Route und PrepareFollow reichen dafür den Namen durch.

### Neu: Engine-Ziele auch unter Sku-Einstiegspunkten im Questbuch
Was: Wer im Questbuch einen Sku-Einstiegspunkt wählte, sah nur das Sku-Ziel. Jetzt steht darunter zusätzlich das Engine-Ziel (bis zu drei nächste Spawns, mit der üblichen Ebenenfrage).
Wie: SkuNav/Options.lua (AddEngineLeavesForWpNames) und zwei Aufrufe in SkuQuest/Options.lua bei "Route" und "Closest route".

### Behoben: Route umdrehen nach Engine-Route
Was: Nach einer Engine-Route tat Strg-Umschalt-Z nichts, weil Skus Rückweg auf bereits gelöschte, vorübergehende Wegpunkte zeigte.
Wie: SkuNav/EngineRoute.lua (tHookReverse, Engine:ReverseFollow): die Engine merkt sich ihre letzte Route und läuft sie ab dem nächsten Punkt rückwärts, wenn Skus Daten ungültig sind. Bei gültigen Daten oder mehr als 40 Yard Abstand gilt Skus eigener Weg.

### Engine-Nummer
Engine 11. Alle SkuEngineXX-Addons und SkuPacks tragen die neue Revision.

## Sku-Ever 0.31 (15.11.2026)

### Kurzfassung
- Die Engine-Routen (die Wegfindung für Ziele, die Sku nicht erreicht) gibt es jetzt in allen Gebieten der Östlichen Königreiche und Kalimdors, die in den Forever-Daten stehen: 16 Gruppen statt bisher 2.
- Nur noch die Gruppe, in der du stehst, wird geladen. Beim Wechsel wird die alte Gruppe wieder aus dem Speicher genommen.
- Weniger Ruckler nach dem Einloggen: die Namensliste der Engine wird im Hintergrund in kleinen Schritten aufgebaut, nicht mehr in einem Block.
- An Zonengrenzen und zwischen den Kontinenten wird die richtige Zone gewählt.
- Installer 1.3: installiert die neuen Engine-Ordner mit.

### Neu: Engine-Routen in allen Gebieten
Was: Die Engine bietet Ziele (Questgeber, Quest-Ziele, Dungeon-Eingänge, Verkehr und mehr) dort an, wo Sku keinen Weg hat. Jetzt in diesen Gruppen: Sturmwind/Elwynn/Westfall/Rotkamm/Dämmerwald, Eisenschmiede/Dun Morogh/Loch Modan/Sumpfland, Darnassus/Teldrassil, Schlingendorntal, Sümpfe des Elends/Verwüstete Lande/Gebirgspass der Totenwinde, Brennende Steppe/Sengende Schlucht/Ödland, Tirisfal/Unterstadt/Silberwald, Hillsbrad/Alterac/Arathihochland/Hinterland, West- und Ostpestland, Durotar/Orgrimmar/Brachland, Eschental/Dunkelküste, Azshara, Teufelswald/Mondlichtung/Winterquell, Mulgore/Donnerfels/Steinkrallen/Desolace, Feralas/Tausend Nadeln/Düstermarschen, Tanaris/Un'Goro/Silithus. Die Pakete Riverglades, Shen'dralas, Hyjal und Zephras sowie Dalaran bleiben eigene Wegpakete.
Wie: Die Gruppen stehen in einer Liste in SkuPacks/Engine_Index.lua (SkuEngineGroups); jede Gruppe ist ein eigenes Addon (SkuEngineXX), das erst geladen wird, wenn du dort stehst. Die Daten sind mit dem neuen Bauskript aus den WowNav-Zonen erzeugt und geprüft (Ziele nur in ihrer Zone, Kräuter und Erz nicht in Städten, Quest-Ziele markiert, Routen-Stichprobe je Gruppe).

### Neu: Speicher nur für die eigene Gruppe
Was: Beim Wechsel in eine andere Gruppe werden die Daten der vorigen aus dem Speicher genommen (nicht im Kampf).
Wie: SkuNav/EngineRoute.lua (tUnloadOtherGroups) entlädt die entpackten Zonen der anderen Gruppen; bei Bedarf werden sie in Sekundenbruchteilen neu entpackt.

### Verbessert: Hänger nach dem Login
Was: Die Namensliste der Sku-Wegpunkte für die Engine brauchte auf dem Spiel mehrere Sekunden am Stück und lief nach dem Login zweimal.
Wie: SkuNav/EngineRoute.lua löst Gruppe und Karte nur noch einmal pro Sammlung auf, die Sammlung läuft in Schritten von etwa 3 Millisekunden pro Bild und bricht bei Wegpunkt-Änderung, Gruppenwechsel oder Kampf ab. Ein einzelner Hänger von gut einer Sekunde bleibt (Skus eigene Wegpunktliste).

### Verbessert: richtige Zone
Was: Die Zonen-Rechtecke überlappen an Grenzen und zwischen Kontinenten (gleiche Weltkoordinaten). Die Engine nimmt jetzt die Zone des Kontinents, auf dem du stehst, und bei Überlappung die, in der der Punkt am tiefsten liegt.
Wie: SkuNav/EngineRoute.lua (tZonesAt, tInGroup); der Kontinent kommt aus dem 4. Wert von UnitPosition, fehlt er, gilt wie bisher nur die Lage.

### Downloads
- Sku-Ever-Spielordner.zip: Sku, SkuPacks und alle SkuEngine-Ordner.
- Sku-Ever-0.31.zip, SkuPacks.zip und je ein Zip pro SkuEngine-Ordner: dieselben Teile einzeln, werden vom Installer benutzt.
- Installer 1.3: installiert alle Engine-Ordner. Ältere Installer aktualisieren sich selbst. Wer von Hand installiert, kopiert die neuen SkuEngine-Ordner mit.
- Sprachausgabe und Beacon-Töne bleiben unverändert bei Version 0.26.

### Hinweis zum Stand
- Im Spiel getestet: Laden und Listen in Elwynn und Teldrassil sowie die Verbesserung nach dem Login.
- Noch nicht im Spiel getestet: die übrigen neuen Gruppen und der Wechsel zwischen den Gruppen (offline geprüft).

## Sku-Ever 0.30 (14.11.2026)

### Kurzfassung
- Atem beim Tauchen wird wieder angesagt, alle 6 Sekunden.
- Neue Taste "minikarte vorlesen" (Strg+F): liest die Minikarte einmal aus und sagt alles an, was darauf zu sehen ist.
- Kräuter- und Erzsuche (Strg+Shift+F und Strg+Shift+R) funktioniert wieder, dein Begleiter wird dabei aussortiert.
- Die automatische Ressourcen-Ansage beim Laufen ist entfernt und durch die neue Taste ersetzt.
- Hintergrund für alles: Seit dem Spielupdate vom 13.11.2026 gibt WoW: Forever die Namen auf der Minikarte und weitere Werte nur noch als geheime Werte an Addons heraus.

### Hintergrund: geheime Werte
WoW: Forever läuft auf der neuen Spiel-Engine. Seit dem 13.11.2026 bekommen Addons einige Werte als "geheime Werte" (secret values). Ein Addon darf sie nicht lesen, nicht vergleichen, nicht zerlegen und nicht damit rechnen; jeder Versuch bricht mit einem Lua-Fehler ab ("attempt to perform string conversion on a secret string value"). Erlaubt sind nur: prüfen, ob überhaupt etwas da ist, Texte zusammensetzen (string.format) und die Übergabe an die Sprachausgabe des Spiels. Bei Zahlen ist zusätzlich die Umrechnung über eine Kurve des Spiels erlaubt (C_CurveUtil). Betroffen sind unter anderem alle Namen auf der Minikarte, auch die von Kräutern und Erzen. Erkannt werden geheime Werte mit issecretvalue (in Sku: Sku.IsSecret). Gesprochen werden sie über SkuVoice:SpeakSecretText, die einzige Stelle in Sku, die geheime Texte an die Blizzard-Sprachausgabe weiterreicht. WowVision hat seinen Minikarten-Scanner aus demselben Grund am 13.11. ganz abgeschaltet.

### Neu: Atem beim Tauchen alle 6 Sekunden
Was: Solange dein Charakter unter Wasser ist, sagt Sku-Ever alle 6 Sekunden "Atem" und den Prozentwert, zum Beispiel "Atem 80". Mit Wasseratmung bleibt die Ansage still.
Wie: Die Ansage hängt nicht mehr an den Ereignissen des Atembalkens (MIRROR_TIMER_START und Co.), die Sku auf WoW: Forever nicht mehr zuverlässig erreichten, sondern am Charakterstatus. In der Statusschleife (SkuCore/Core.lua, läuft etwa alle 0,15 Sekunden) startet IsSubmerged() einen 6-Sekunden-Takt, der beim Auftauchen endet. Bei jedem Takt fragt SkuCore:AnnounceBreath das Spiel neu: GetMirrorTimerInfo liefert die volle Länge des Atembalkens, GetMirrorTimerProgress("BREATH") die verbleibenden Millisekunden. Ist der Wert lesbar, rechnet Sku den Prozentwert aus. Ist er geheim, geht er durch eine Kurve von 0 bis 100 (C_CurveUtil, dasselbe Verfahren wie bei der Lebensansage des Begleiters) und von dort direkt an die Sprachausgabe. Gibt das Spiel gar nichts heraus, wird der Wert aus der Zeit unter Wasser berechnet (eine Minute Atem, wenn das Spiel keine Länge nennt). Zeigt die Liste der Balken lesbar keinen Atembalken, bleibt die Ansage still.

### Neu: Erschöpfung und Totstellen alle 6 Sekunden
Was: Der Erschöpfungsbalken im tiefen Wasser und der Totstellen-Balken werden alle 6 Sekunden mit ihrem Prozentwert angesagt.
Wie: Die alte Balken-Ansage in SkuCore/aq.lua rechnete in der Überwachungsschleife mit dem Balkenwert und brach bei einem geheimen Wert ab; dabei konnte sie die Lebens- und Gruppenüberwachung im selben Ablauf mitreißen. Neu ist Aq:MirrorBarsTick: ein fester 6-Sekunden-Takt je Balken, der Wert lesbar oder aus Startwert, Geschwindigkeit und Laufzeit berechnet, Pausen werden abgezogen. Der Atembalken ist hier ausgenommen, er kommt aus dem Charakterstatus (siehe oben), damit nichts doppelt kommt. Der Aufruf läuft unter pcall, ein Fehler hier stoppt keine andere Überwachung mehr.

### Neu: Taste "minikarte vorlesen" (Strg+F)
Was: Ein Tastendruck liest die Minikarte einmal aus und sagt alles an, was darauf in Reichweite steht: Kräuter, Erze, Quests, NPCs. Ist nichts da, kommt "Nichts auf der Minikarte". Nur außerhalb des Kampfes. Die Taste liegt im Sku-Menü unter den Tastenbelegungen bei den Ressourcen-Tasten (SKU_KEY_MMREAD) und lässt sich dort ändern; bestehende Profile bekommen sie beim nächsten Laden automatisch.
Wie: MinimapScanner:MinimapReadAll in SkuCore/minimapScanner.lua. Der Mauszeiger wird in die Bildschirmmitte gesetzt, die Minikarte auf 15 mal 15 Pixel verkleinert, unsichtbar gemacht und genau unter den Zeiger gelegt. So liegen alle Punkte in Reichweite unter dem Zeiger, und das Spiel nennt sie alle zusammen in seinem Minikarten-Tooltip. Damit kein anderes Fenster den Mauszeiger abfängt, liegt die Minikarte dabei ganz oben, ohne Klicks, mit versteckten Unter-Symbolen anderer Addons. Gelesen wird zuerst aus C_TooltipInfo.GetMinimapMouseover, sonst aus dem GameTooltip, bis zu sechs Mal mit einem Pixel Verschiebung, bis das Spiel etwas nennt. Danach wird alles zurückgestellt, auch der Zoom; eine Sicherung nach 4 Sekunden stellt die Minikarte in jedem Fall zurück. Gesprochen wird alles in einer Ansage über SpeakSecretText. Die Suchen auf der Minikarte bleiben unverändert.

### Geändert: Kräuter- und Erzsuche (Strg+Shift+F weit, Strg+Shift+R nah)
Was: Die Suche funktioniert wieder. Gefundene Ressourcen werden mit Nummer, Name, Richtung und Entfernung angesagt, die ersten vier als Schnellwegpunkte auf Umschalt+F5 bis F8 gesetzt. Alle Funde kommen in einer gemeinsamen Ansage.
Wie: Die Suche fährt wie bisher ein Raster über die Minikarte und liest an jedem Punkt, was das Spiel dort nennt. Neu: Ist der Name geheim, kann er nicht mehr mit der Kräuterliste verglichen werden. Stattdessen gilt jeder benannte Punkt als Fund. Treffer, die nah beieinander liegen (gleiche Regel wie bisher, 20 Einheiten), werden zu einer Gruppe zusammengefasst, und die Gruppe behält den ersten geheimen Namen. Weil SpeakSecretText eine Ansage ersetzt statt sie einzureihen, werden alle Gruppen zu einem Satz zusammengesetzt: Nummer, Name als Platzhalter, Richtung, Meter. Während der Suche sind nur die Suchzauber aktiv (Kräutersuche, Mineraliensuche); alle anderen Minikarten-Symbole werden kurz ausgeschaltet und danach wieder eingeschaltet. Die Suchzauber selbst werden nie angefasst.

### Neu: Begleiter wird bei der Suche aussortiert
Was: Dein Begleiter (zum Beispiel ein Dämon) steht auf der Minikarte und wurde als Fund angesagt und als Wegpunkt gesetzt. Ein Fund näher als 10 Meter an dir gilt jetzt als Begleiter, solange einer draußen ist, und fällt heraus.
Wie: Am Ende des Rasters (MinimapScanner:FinishGridScan) wird für jede Gruppe mit geheimem Namen die Entfernung zur Kartenmitte berechnet (dieselbe Umrechnung wie für die Meterangabe). Ist UnitExists("pet") wahr und die Gruppe näher als PET_DROP_METERS (10 Meter), wird sie verworfen, bevor angesagt oder ein Wegpunkt gesetzt wird.

### Entfernt: automatische Ressourcen-Ansage beim Laufen
Was: Die Einstellung "bei ressourcen benachrichtigen" hat beim Laufen neue Ressourcen angesagt. Sie ist durch die Taste "minikarte vorlesen" ersetzt. Die Umschalttaste der alten Ansage sagt jetzt, dass sie ersetzt ist.
Wie: Kräuternamen sind ebenfalls geheim, deshalb lässt sich nicht mehr erkennen, ob ein Punkt eine Ressource ist. Die automatische Ansage hätte beim Laufen ständig alles auf der Minikarte angesagt, auch den Begleiter. Der Taktgeber in MinimapScannerOnLogin startet die Ansage nicht mehr. Die Sammelroute (SkuCore/gatherRoute.lua) verließ sich auf diese Ansage und prüft die Ressourcen jetzt immer selbst.

### Fehler behoben
- Kräutersuche brach mit "attempt to perform string conversion on a secret string value" ab. Wie: Jede Stelle, die Minikarten-Namen liest, prüft vorher mit Sku.IsSecret, ob der Name geheim ist, und behandelt ihn dann wie oben beschrieben.
- Nach diesem Abbruch blieb die Minikarte verschoben und verkleinert unter dem Mauszeiger hängen. Wie: Der Leseschritt des Rasters läuft unter pcall; ein Fehler gilt als "nichts gefunden", und das Raster läuft zu Ende und stellt die Minikarte zurück.
- Die Atem-Ansage beim Tauchen kam nicht mehr (siehe oben).
- Ein Fehler in der Balken-Ansage konnte die Lebens- und Gruppenüberwachung stoppen (siehe oben).

### Während der Arbeit verworfen
- Eine Gegenprobe, die die Kräutersuche kurz aus- und wieder einschaltete, um NPCs von Kräutern zu unterscheiden. Das Spiel lässt ein Addon den Suchzauber zwar ausschalten, aber nur auf Tastendruck wieder einschalten; die Gegenprobe ließ deshalb die Kräutersuche ausgeschaltet zurück. Der Code ist abgeschaltet und wird nie mehr erreicht.
- Zählen der Tooltip-Zeilen, um mehrere Namen zu erkennen: Das Spiel schreibt alle Namen in eine einzige Zeile.

### Bekannt
- Ein Kraut lässt sich am Namen nicht erkennen, solange das Spiel die Namen geheim hält. Die Suche mit Strg+Shift+F kann außer dem Begleiter weiterhin NPCs ansagen und als Wegpunkt setzen, die das Spiel unabhängig von der Suche auf der Minikarte zeigt, zum Beispiel für Quests.
- Die Filter für einzelne Kräuter und Erze im Sku-Menü greifen bei geheimen Namen nicht mehr. Welche Ressourcen erscheinen, bestimmt die aktive Suche.
- Die Sammelroute bekommt bei geheimen Namen keine Bestätigung mehr aus dem Minikarten-Scan.

### Downloads
- Sku-Ever-Spielordner.zip: das Addon mit den Ordnern Sku, SkuPacks, SkuEngineEK und SkuEngineZW.
- Sku-Ever-0.30.zip, SkuPacks.zip, SkuEngineEK.zip, SkuEngineZW.zip: dieselben Teile einzeln, werden vom Installer benutzt. SkuPacks und die Engine-Daten sind unverändert gegenüber 0.28.
- Installer 1.2, unverändert. Sprachausgabe und Beacon-Töne bleiben unverändert bei Version 0.26.

### Hinweis zum Stand
- Getestet im Spiel: Atem-Ansage beim Tauchen, Taste "minikarte vorlesen", Kräutersuche findet Kräuter.
- Noch nicht im Spiel getestet: Aussortieren des Begleiters nach Entfernung, Erschöpfung und Totstellen.

## Sku-Ever 0.29 (14.11.2026)

### Kurzfassung
- Esc öffnet das originale Spielmenü, "Optionen" das originale Einstellungsfenster des Spiels, beide bedienbar wie ein Fenster.
- Esc-Fix: Das Sku-Spielmenü schloss sich sofort wieder.
- Startprofil für Erstinstallationen.
- Installer 1.2: aktualisiert sich auch als heruntergeladene Kopie selbst.

### Neu: originales Spielmenü auf Esc
Was: Esc öffnet das Spielmenü des Spiels statt eines Eintrags im Sku-Menü. Tab und Umschalt+Tab (oder Pfeil hoch und runter) gehen durch die Schaltflächen, Enter drückt sie, ein zweites Esc schließt das Menü. Buchstaben springen zur nächsten passenden Schaltfläche. "Makros" und "AddOns" führen weiter in die Sku-Menüs, weil die originalen Fenster dafür nicht lesbar sind.
Wie: Neuer Baustein "Native windows" am Ende von SkuCore/gameOptions.lua. Der Esc-Haken (SkuCore:GameMenuShowHandler) versteckt das Blizzard-Menü nicht mehr, sondern startet eine Fenster-Sitzung. Die Tasten kommen über Vorrang-Tastenbelegungen (SetOverrideBindingClick) auf einen eigenen Knopf (SkuNativeWinKey) und zählen damit als echte Tastendrücke; so dürfen auch Ausloggen und Spiel beenden ausgelöst werden. Die Schaltflächen werden live aus dem GameMenuFrame gelesen und nach ihrer Lage sortiert. Endet das Menü, werden die Tastenbelegungen gelöscht. Im Kampf bleibt es beim bisherigen Weg über das Sku-Spielmenü, weil Tastenbelegungen im Kampf nicht geändert werden dürfen.

### Neu: originales Einstellungsfenster auf "Optionen"
Was: Das Einstellungsfenster des Spiels ist bedienbar wie ein Fenster mit Stopps: Reiter (nur wenn das Spiel sie zeigt), Suchen, Kategorien, die Einstellungen der gewählten Kategorie, Standard. Tab wechselt den Stopp, Pfeil hoch und runter gehen durch die Einträge, Enter schaltet Kontrollkästchen um und öffnet Auswahllisten, Pfeil links und rechts verstellen Schieberegler, Enter auf einem Schieberegler öffnet ein Feld für eine genaue Zahl, die Leertaste liest den Tooltip. Das Fenster öffnet im Suchfeld; Enter im Suchfeld springt zu den Treffern. Das Sku-Menü "Spieloptionen" bleibt unverändert.
Wie: Dieselbe Fenster-Sitzung, gestartet über einen Haken auf das Erscheinen von SettingsPanel. Kategorien und Einstellungen werden aus den Datenlisten des echten Fensters gelesen (ScrollBox-DataProvider), so stimmen auch Suchtreffer. Werte werden über dieselben Hilfsfunktionen geschrieben wie im Sku-Menü (ApplySetting mit sofortigem Übernehmen, OptionList, SliderInfo), beide Wege verhalten sich also gleich. Das Suchfeld ist das echte Suchfeld des Spiels; Sku setzt nur den Fokus hinein, weil ein Text, den ein Addon hineinschreibt, die Suche des Spiels blockieren würde. Grundlage war das Verhalten, das das WowVision-Handbuch beschreibt; Code wurde nicht übernommen, weil WowVision keine Lizenz hat.

### Fehler behoben: Sku-Spielmenü schloss sofort wieder
Was: Esc öffnete das Sku-Spielmenü, gleich danach kam "Menü geschlossen".
Wie: Esc versteckt das Blizzard-Spielmenü; dadurch lief die Fensterprüfung SkuCore:CheckFrames (Zweig "No contributing window is open"), sah kein offenes Fenster und schloss das gerade geöffnete Sku-Menü. Die Prüfung schließt jetzt nur noch, wenn keine Spielmenü-Sitzung läuft (SkuCore.gameMenuActive). Gilt weiter für den Weg im Kampf.

### Neu: Startprofil für Erstinstallationen
Was: Wer Sku-Ever zum ersten Mal installiert, bekommt erprobte Grundeinstellungen. Vorhandene Einstellungen bleiben unberührt.
Wie: Sku/SkuEverStartProfile.lua enthält ein Einstellungsprofil ohne persönliche Daten (ohne Chatverlauf, Wegpunkte und Tastenzuordnungen). SkuZOptions/Core.lua legt es nur an, wenn auf dem WoW-Konto noch gar keine Sku-Einstellungen existieren (SkuOptionsDB fehlt).

### Neu: Installer 1.2
Was: Auch eine heruntergeladene, ältere Kopie des Installers prüft jetzt beim Start, ob es eine neuere Fassung gibt.
Wie: Bisher prüfte nur die feste Kopie im Updater-Ordner, die die Verknüpfung "Sku-Ever Updater" startet. Jetzt prüft jede Kopie; eine heruntergeladene lädt die neue Fassung in den festen Updater-Ordner, prüft sie gegen die veröffentlichte Prüfsumme und startet sie von dort. Die heruntergeladene Datei selbst bleibt unverändert. Neuer Selbsttest "downloadedcopy".

### Downloads
- Sku-Ever-Spielordner.zip: das Addon mit den Ordnern Sku, SkuPacks, SkuEngineEK und SkuEngineZW.
- Sku-Ever-0.29.zip, SkuPacks.zip, SkuEngineEK.zip, SkuEngineZW.zip: dieselben Teile einzeln, werden vom Installer benutzt. SkuPacks und die Engine-Daten sind unverändert gegenüber 0.28.
- Sprachausgabe und Beacon-Töne bleiben unverändert bei Version 0.26.

### Hinweis zum Stand
- Getestet im Spiel: Esc öffnet das Spielmenü, Optionen das Einstellungsfenster.
- Noch nicht im Spiel getestet: das Startprofil bei einer Erstinstallation, Sonderfälle im Einstellungsfenster (Grafikqualität, Farbfelder, Tastenbelegungen).

## Sku-Ever 0.28 (14.11.2026)

Neu gegenüber 0.27 (Engine 7)
- Routen in neuen Gebieten: Rotkamm, Dämmerwald, Dun Morogh, Loch Modan und das Sumpfland haben jetzt Engine-Routen. Rotkamm und Dämmerwald gehören zur Gruppe von Sturmwind, Elwynn und Westfall (SkuEngineEK). Eisenschmiede, Dun Morogh, Loch Modan und Sumpfland bilden eine zweite Gruppe (neues Addon SkuEngineZW). Routen über die Gebietsgrenzen innerhalb einer Gruppe funktionieren.
- Wichtige Ziele verschwinden nicht mehr aus den Routenlisten: Dungeon-Eingänge, Schiffe und Anleger, Questgeber sowie Monster und Objekte, die Ziel einer Quest sind. Sie werden nur noch ausgeblendet, wenn Sku selbst einen Wegpunkt mit gleichem Namen direkt daneben hat.
- Sturmwind und Eisenschmiede: Questgeber und Quest-Ziele stehen jetzt auch in den Engine-Listen.
- Einstiegspunkte (Umschalt+F10 und Nahe Routen): wo die Engine liegt, sind es 4 Sku-Punkte und darunter bis zu 3 Engine-Punkte (am Ende "Engine"); hat Sku dort keine, bis zu 6 Engine-Punkte. Wo es keine Engine-Daten gibt, bleibt es bei der alten Anzahl.
- Die Ebenenfrage gilt auch für Engine-Einstiegspunkte. Ist die Höhe unklar, wird nun nach der Ebene gefragt statt "Höhe unklar" zu melden.
- Questgeber und Quest-Ziele stehen nicht mehr doppelt in den Listen, wenn Sku sie schon hat (z. B. Greifenmeister): Namen mit Rollenzusatz in Klammern wie "Thor (Greifenmeister)" werden jetzt mit Skus Namen gleichgesetzt.
- Kräuter und Erz stehen nicht mehr mitten in Städten (Eisenschmiede, Sturmwind).
- Es wird nur noch die Engine-Gruppe geladen, in der du gerade stehst (spart Speicher und Ladezeit).

### Fehler behoben
- Eine laufende Route brach ab, wenn man währenddessen ein Routenmenü (Einstiegspunkte) öffnete. Sie läuft jetzt weiter.

### Downloads
- Sku-Ever-Spielordner.zip: das Addon mit den Ordnern Sku, SkuPacks, SkuEngineEK und SkuEngineZW.
- Sku-Ever-0.28.zip, SkuPacks.zip, SkuEngineEK.zip, SkuEngineZW.zip: dieselben Teile einzeln, werden vom Installer benutzt.
- Installer 1.1: installiert auch das neue Addon SkuEngineZW. Ältere Installer aktualisieren sich selbst. Wer von Hand installiert, kopiert den neuen Ordner SkuEngineZW mit.
- Sprachausgabe und Beacon-Töne bleiben unverändert bei Version 0.26.

### Hinweis zum Stand
- Getestet im Spiel: Engine-Ziele und Einstiegspunkte in Sturmwind, Elwynn, Westfall und Eisenschmiede, Laden beider Gruppen.
- Noch nicht ausführlich im Spiel getestet: Routen in Rotkamm, Dämmerwald, Dun Morogh, Loch Modan und im Sumpfland sowie der Fix für den Routen-Abbruch.

### Bekannt
- Die neuen Engine-Gruppen brauchen beim ersten Laden etwas Speicher (je nach Gruppe etwa 100 bis 200 MB, solange man dort ist).
- Eisenschmiede: Die Route von der Halle der Thane zur Tiefenbahn meldet "Höhe unklar".

## Sku-Ever 0.27 (13.11.2026)

Neu gegenüber 0.26
- Ebenenfrage: Ist in Sturmwind und anderen Gebäuden die Etage unklar, fragt Sku-Ever beim Einstiegspunkt (Umschalt+F9 und Umschalt+F10), auf welcher Ebene du bist. Danach startet die Route von dieser Ebene.
- Platzhalter-NPCs ausgeblendet: Unsichtbare Markierungs-NPCs (zum Beispiel die Klassenlehrer-Attrappen in Sturmwind, Trigger- und Stalker-Einträge) tauchen nicht mehr als Wegpunkte auf. Betrifft alle Gebiete.
- Quest-Korrekturen: Bei 174 Quests, die bisher keinen nutzbaren Geber, keine Abgabe oder keine Ziele hatten, sind diese jetzt ergänzt. Es wurden nur Quests übernommen, bei denen alle Orte auch erreichbar sind.
- Datenpaket neu aus der Questie-Datenbank 1.1.0: 1631 Quests (vorher 1503), 3233 NPCs (vorher 3136) und 638 Objekte, dazu verbesserte Zuordnung von Gebern, Abgaben und Zielen sowie neue deutsche Namen.
- Elwynn: Routendaten (SkuEngineEK) aktualisiert.

### Fehler behoben
- Fehler beim Öffnen einer Route, wenn für den gewählten Wegpunkt kein Rückweg vorhanden war (SkuNav).
- Fehler im Chat bei geheimen Spielernamen (Flüstern, SkuChat).

### Downloads
- Sku-Ever-Spielordner.zip: das Addon mit den Ordnern Sku, SkuPacks und SkuEngineEK.
- Sku-Ever-0.27.zip, SkuPacks.zip, SkuEngineEK.zip: dieselben Teile einzeln, werden vom Installer benutzt.
- Sprachausgabe und Beacon-Töne bleiben unverändert bei Version 0.26 (Download über die Homepage oder den Installer).

### Installieren
Am einfachsten mit dem Sku-Ever-Installer. Von Hand: WoW schließen, Spielordner-ZIP entpacken, die Ordner nach World of Warcraft\_forever_\Interface\AddOns kopieren und alte Ordner ersetzen. Deine Einstellungen bleiben erhalten.

### Hinweis zum Stand
- Die Ebenenfrage und das Ausblenden der Platzhalter-NPCs sind im Spiel getestet.
- Das neue Datenpaket und die Elwynn-Daten sind noch nicht ausführlich im Spiel getestet.

### Bekannt
- Eisenschmiede: Die Route von der Halle der Thane zur Tiefenbahn meldet "Höhe unklar".
- Manche neuen NPCs haben nur englische Namen.
- Einzelne Quests aus der Datenbank haben einen Geber, der im Spiel (noch) nicht auftaucht, zum Beispiel "Lesezimmer" in Sturmwind.

## Sku-Ever 0.26

Erste Version unter dem Namen Sku-Ever. Inhaltlich gleich mit Sku Forever 2.6 von gitana83.

- Name in der Addon-Liste: Sku-Ever 0.26.
- Versionsnummer 0.26.
- Der Versionsabgleich im Spiel läuft über einen eigenen Kanal. Sku-Ever vergleicht sich nur mit anderen Sku-Ever-Spielern und meldet keine falschen Updates wegen anderer Sku-Versionen.
