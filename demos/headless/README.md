# Headless-Demo: Dateien für das Storybook

Dateien, auf die [`storybook.md`](../../storybook.md) verweist, damit niemand ein JSON-Schema
von einer Folie abtippt. Alle Befehle laufen in `~/starter`. Auf den VMs liegt dieser Ordner
unter `~/demos/headless`.

| Datei | Schritt | Was es ist |
|---|---|---|
| `entrypoints.schema.json` | 2, 5 | `--json-schema` für die Liste der Seiten, Server Actions und Route Handler, mit Session-Prüfung und berührten Tabellen. `party-maintainer hello` nimmt dieselbe Datei. |
| `findings.schema.json` | 2 | `--json-schema` für Review-Befunde mit Schweregrad, Datei, Zeile, Titel und Korrektur. Das Gate mit `jq -e` baut darauf auf. |
| `tool-calls.jq` | 2 bis 4 | `jq -r -f`-Filter für `--output-format stream-json --verbose`: eine Zeile pro Tool-Aufruf, eine Zusammenfassung am Ende |
| `review-rubric.md` | 3 | `--append-system-prompt-file` für den Review-Bericht: worauf das Review schaut, Schweregrade, Aufbau des Berichts |

Das Agent-SDK-Programm für die Schritte 5 und 6 liegt in [`../agent-sdk`](../agent-sdk/README.md).
