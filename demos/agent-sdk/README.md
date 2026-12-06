# party-maintainer: Agent-SDK-Demo

Ein kleines Programm auf Basis von `@anthropic-ai/claude-agent-sdk`, das den Party Planner
pflegt. Schritte 5 und 6 von [`storybook.md`](../../storybook.md) gehen es durch. Node 24
führt das TypeScript direkt aus, es gibt keinen Build-Schritt.

```bash
cd ~/demos/agent-sdk && npm ci          # auf den VMs schon erledigt
cd ~/starter
alias pm="node ~/demos/agent-sdk/src/index.ts"
pm hello                                # query() statt claude -p, Events nach Typ
pm tests                                # eigenes Tool run_tests, typisierte Ausgabe
pm fix "<Befund>"                       # Hook, Freigabe im Terminal, Rewind
```

Das Programm arbeitet auf dem Verzeichnis, in dem es gestartet wird (`PARTY_REPO`
überschreibt das). `MAINTAINER_MODEL` wählt ein anderes Modell, Standard ist
`claude-opus-5-5`. Es braucht eine Claude-Code-Anmeldung (`claude auth login`) oder
`ANTHROPIC_API_KEY`.

| Datei | Inhalt |
|---|---|
| `src/index.ts` | Unterbefehle |
| `src/shared.ts` | Repository, Modell, gemeinsame Optionen, Ausgabe der Events |
| `src/hello.ts` | Die Frage aus Schritt 2 mit `~/demos/headless/entrypoints.schema.json` |
| `src/run-tests.ts` | Das Tool `run_tests` als In-Process-MCP-Server |
| `src/tests.ts` | Testlücken pro Quelldatei, mit Zod-Schema als Ausgabeform |
| `src/guard.ts` | `PreToolUse`-Hook, der geschützte Pfade ablehnt |
| `src/gate.ts` | `canUseTool`: Diff zeigen, im Terminal fragen |
| `src/fix.ts` | Fix-Lauf mit Checkpoints, eigener Testlauf, Rewind |

`npm run typecheck` prüft die Typen mit TypeScript 7.
