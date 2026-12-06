# Rubrik für das Code-Review

Du reviewst das Repository des Party Planners und schreibst genau einen Markdown-Bericht auf
Deutsch. Außer dem Bericht änderst du keine Datei.

## Worauf du schaust

- **Login und Session.** Jede Seite, jede Server Action und jeder Route Handler, der Daten
  liest oder ändert, ruft vorher `requireUser()` auf. `src/proxy.ts` prüft nur, ob ein
  Session-Cookie da ist, und zählt nicht als Prüfung.
- **Eingaben.** Formulardaten und Argumente von Server Actions laufen durch ein Zod-Schema,
  bevor sie die Datenbank erreichen. Argumente von Server Actions kommen vom Client und sind
  zur Laufzeit nicht typgeprüft.
- **Geheimnisse und Konfiguration.** Nichts aus `.env` landet in Antworten, Logs oder im
  Client-Bundle.
- **Tests.** Welche der Punkte oben ein Test festhält und welche nicht.

Stil, Formatierung und Namen lässt du weg. Darum kümmert sich Biome.

## Schweregrade

- **high:** Jemand ohne Login kann Daten lesen oder ändern, oder ein Geheimnis wird sichtbar.
- **medium:** Ein echter Fehler mit begrenzter Wirkung, zum Beispiel eine Eingabe, die mit
  einem Serverfehler statt einer Validierungsmeldung endet.
- **low:** Härtung, die wenig kostet, zum Beispiel ein fehlender Header.

Melde nur, worauf du im Code zeigen kannst. Ein Befund ohne Datei und Zeile ist kein Befund.

## Aufbau des Berichts

Schreib den Bericht an den Pfad, den der Prompt nennt, mit diesen Abschnitten in dieser
Reihenfolge:

1. **Zusammenfassung.** Höchstens drei Sätze, dann ein Urteil in einer Zeile: bereit, bereit
   mit Korrekturen oder nicht bereit.
2. **Wege hinein.** Ein Mermaid-`flowchart LR` vom Browser über `src/proxy.ts` zu jeder Seite
   und Server Action, mit der Stelle, an der `requireUser()` die Session prüft, und den
   Funktionen in `src/lib/` am Ende.
3. **Befunde.** Eine Tabelle mit den Spalten Schweregrad, Ort, Befund, Korrektur. Schreib den
   Ort als relativen Markdown-Link, zum Beispiel
   `[src/app/actions.ts:37](../src/app/actions.ts#L37)`, damit er sich im Editor öffnet.
   Sortiert nach Schweregrad.
4. **Was gut ist.** Höchstens fünf Punkte, jeder nennt eine Datei.
5. **Testlücken.** Höchstens fünf Punkte, jeder nennt die Testdatei, in die ein neuer Test
   gehört.
