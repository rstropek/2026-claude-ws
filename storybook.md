# Storybook: Claude Code ohne Fenster

**Party Planner: `claude -p`, JSON-Schemas und das Agent SDK in 90 Minuten**

## Worum es geht

Bis hierhin saßen alle vor dem Fenster von Claude Code und haben Prompts getippt. In diesem
Block verschwindet das Fenster. Derselbe Agent läuft aus der Shell mit `claude -p` und aus
einem TypeScript-Programm mit dem Agent SDK. Die App ändert sich dabei nicht. Gebaut wird die
Maschinerie drumherum: Einzeiler, die dem Agenten Fragen stellen, ein Gate aus Schema und
`jq`, ein Review-Bericht, ein Testprotokoll mit Screenshots und ein Programm, das den
Agenten steuert und jede Änderung von einem Menschen freigeben lässt.

Jeder Schritt hat ein **Ziel**, die **Befehle**, **Lehrpunkte** zum Erzählen, während der
Agent arbeitet, und eine **Prüfung**. Die Teilnehmenden schauen hauptsächlich zu. Die
billigen Einzeiler aus Schritt 1 und 2 können alle auf ihrer VM mitmachen.

Dieser Block ist die gekürzte Fassung von Session 5 aus der Classroom-Reihe
([storybook-05](https://github.com/rstropek/2026-claude-classroom/blob/main/storybook-05.md)).
Weggelassen sind der Harness-Vergleich mit pi, das Review-Team aus Subagents, das Rennen in
zwei Worktrees, die Traces in Jaeger und CI mit GitHub Actions. Der Abschluss nennt sie als
Ausblick.

### Zeitplan

| Schritt | Thema | Minuten |
|---|---|---|
| 1 | Derselbe Agent ohne Fenster | 15 |
| 2 | Der Agent als typisierte Funktion | 20 |
| 3 | Ein Review-Bericht mit Schreibgrenze | 10 |
| 4 | Ein Testprotokoll mit annotierten Screenshots | 10 |
| 5 | Das Agent SDK: `claude -p` als Bibliothek | 15 |
| 6 | Ein Fix mit Mensch in der Schleife | 15 |
| | Abschluss | 5 |

### Kosten

Jeder Lauf kostet Geld oder Kontingent. Die Dauern und Dollarbeträge stammen aus einer Probe
am 6.12.2026 mit Claude Code 2.1.337, `@anthropic-ai/claude-agent-sdk` 0.3.337 und Claude
Opus 5.5 (`claude-opus-5-5`) zum Listenpreis, auf dem unveränderten Starter. Mit einem
Claude-Abo zählen sie gegen die Nutzungsgrenzen des Plans. Der ganze Block kostet etwa
7 USD, davon gut 2 USD für das Testprotokoll in Schritt 4. Mit den Features, die im Workshop
dazukommen, werden Tabellen länger und Läufe etwas teurer.

Die Antworten unterscheiden sich von Lauf zu Lauf. Die Probe lief zweimal, und wo die Läufe
auseinandergingen, steht das dabei.

### Was die VMs mitbringen

- `~/starter`: der Party Planner, mit `.env`, Abhängigkeiten und migrierter Datenbank
- `~/demos/headless`: die JSON-Schemas, der `jq`-Filter und die Review-Rubrik für die Schritte 1 bis 4.
  [`README.md`](demos/headless/README.md) listet sie.
- `~/demos/agent-sdk`: `party-maintainer`, das Agent-SDK-Programm für die Schritte 5 und 6,
  mit installierten Abhängigkeiten
- `jq`, `uv`, Python und das Chromium von Playwright

Alle Befehle laufen in `~/starter`.

## Was wir lehren

1. **`claude -p` ist der ganze Agent ohne Fenster.** Er lädt dieselbe `AGENTS.md`, dieselben
   Skills und Einstellungen wie die TUI und fragt niemanden, bevor er handelt. Alles, was er
   lädt, kostet bei jedem Aufruf Tokens.
2. **Ein JSON-Schema macht den Agenten zur Funktion.** `--json-schema` liefert Daten, die ein
   Skript prüfen kann, und `jq -e` macht daraus einen Exit-Code.
3. **Berechtigungen sind Flags.** `--tools` legt fest, was es gibt, `--allowedTools`, was
   ohne Rückfrage läuft, und `--permission-mode dontAsk` lehnt den Rest ab. Prompt und
   Allowlist müssen zusammenpassen.
4. **Das Agent SDK ist Claude Code als Bibliothek.** `query()` startet dasselbe Programm. Was
   dein Code beisteuert, sind Callbacks: eigene Tools, Hooks, eine Freigabefunktion und ein
   Rewind.

---

## Schritt 1: derselbe Agent ohne Fenster

**Ziel:** Alle haben `claude -p` mit einer Pipe benutzt und gesehen, was er lädt, bevor er
antwortet.

### Vorbereitung

Auf den VMs ist Claude Code ohne Anmeldung installiert. Einmal pro VM:

```bash
claude auth login
claude auth status             # "loggedIn": true
```

In einem zweiten Terminal läuft die App, und Schritt 4 sollte jetzt schon starten, weil er
sechs bis sieben Minuten braucht:

```bash
cd ~/starter && npm run dev    # Terminal 2: http://localhost:3000, von außen https://<host>:8443
```

Den Befehl aus Schritt 4 jetzt in einem dritten Terminal starten. Er läuft, während die
Schritte 1 bis 3 passieren.

### Eine Frage und eine Pipe

```bash
claude -p "Was macht diese App? Fünf Stichpunkte."
```

Drei Turns, etwa 12 Sekunden und 0,22 USD. Erwarte fünf Punkte mit Dateinamen und am Ende den
Hinweis, dass Terminfindung, Fahrgemeinschaften und Wichteln laut `AGENTS.md` erst kommen.
Das steht so nirgends im Code, sondern nur in `AGENTS.md`, die `-p` genauso lädt wie die TUI.

Jetzt Daten über stdin. `npm audit` meldet vier Schwachstellen mit mittlerem Schweregrad. Welche
davon zählen?

```bash
npm audit --json | claude -p \
  "Das ist die Ausgabe von npm audit für dieses Repository. Welche dieser Meldungen kann ein Angreifer in dieser App tatsächlich erreichen, und welche betreffen nur Build- oder Entwicklungswerkzeuge? Höchstens fünf Zeilen." \
  --tools "Read,Grep,Glob"
```

Etwa 15 Sekunden, vier Turns und 0,14 USD. Der Agent liest das JSON von stdin und öffnet dann
`package.json` und den Code. Erwarte: Alle vier Meldungen sind dieselbe esbuild-Lücke, die über
`drizzle-kit` hereinkommt. `drizzle-kit` ist eine devDependency, die App migriert zur Laufzeit
mit `drizzle-orm`, und der vorgeschlagene „Fix“ wäre ein Downgrade von `drizzle-kit`.

### Was vor dem ersten Token geladen wird

```bash
claude -p "hi" --output-format stream-json --verbose |
  jq 'select(.subtype == "init") | {model, apiKeySource, skills, mcp_servers: [.mcp_servers[].name], tools: (.tools | length)}'
```

Das erste Event jedes Laufs ist `system/init`. Es listet das Modell, die Skills aus
`.claude/skills/` und die eigenen Skills, alle MCP-Server und die Zahl der Tools.
`apiKeySource: "none"` heißt: Der Lauf nutzt die claude.ai-Anmeldung. Auf einem Rechner mit
vielen persönlichen Skills oder claude.ai-Connectoren stehen die hier auch, in einem
Repository, das nichts mit ihnen zu tun hat.

Ob die Projektanweisungen geladen sind, zeigt eine Frage, die nur `AGENTS.md` beantworten kann:

```bash
P="Zitier wörtlich die Zeile aus deinen Projektanweisungen, die mit 'Before finishing a change' beginnt. Lies keine Dateien. Wenn du sie nicht im Kontext hast, antworte nur NICHT_GELADEN."
claude -p "$P" --tools ""
claude -p "$P" --safe-mode --tools ""
```

Der erste Lauf zitiert ``Before finishing a change: `npm run check && npm run test:e2e`.``,
der zweite antwortet `NICHT_GELADEN`. `--safe-mode` schaltet `CLAUDE.md` und `AGENTS.md`,
Skills, Hooks und MCP-Server ab und behält die Anmeldung. Der Prompt steht vor
`--tools ""`. Dahinter würde Claude Code ihn als weiteren Wert von `--tools` lesen und mit
einer Fehlermeldung abbrechen.

Dieselbe Sachfrage mit und ohne Projektkontext:

```bash
Q="Welche Datei setzt die Regel 'höchstens eine Party pro Tag' durch, und wie kommt die Fehlermeldung ins Formular? Zwei Sätze."
claude -p "$Q" --output-format json | jq '{result, num_turns, total_cost_usd}'
claude -p "$Q" --safe-mode --output-format json | jq '{result, num_turns, total_cost_usd}'
```

Erwarte zweimal dieselbe Antwort: der Unique-Constraint in `src/db/schema.ts`, der
`PartyDateTakenError` in `src/lib/parties.ts`, die `fieldErrors` aus `createPartyAction`. Der
normale Lauf braucht etwa vier Turns und 0,21 USD, der im Safe Mode drei Turns und 0,10 USD,
weil weniger Kontext mitgeschickt wird. Lies die Zeilennummern mit: In einer Probe nannte der
Safe-Mode-Lauf `src/app/actions.ts:104` in einer Datei mit 46 Zeilen.

**Lehrpunkte**

- **`-p` vertraut dem Checkout.** Ohne weitere Flags lädt er `CLAUDE.md` oder `AGENTS.md`,
  Skills, Hooks aus `.claude/settings.json` und MCP-Server aus `.mcp.json`, ohne
  Vertrauensdialog. `claude -p` in einem frisch geklonten Repository führt dessen Hooks aus.
- **`AGENTS.md` reicht.** Gibt es keine `CLAUDE.md`, lädt Claude Code die `AGENTS.md`. Der
  Starter hat nur diese eine Datei, für Claude und für jeden anderen Agenten.
- **Geladener Kontext kostet bei jedem Aufruf.** Tool-Schemas und Anweisungen gehen mit jeder
  Anfrage hinaus. Für eine kleine Frage kosten die persönlichen Skills und Connectoren mehr,
  als die Projektanweisungen sparen.
- **`--bare` ist der Schalter für CI und braucht einen API-Key.** Er überspringt Hooks,
  `CLAUDE.md`, `AGENTS.md`, Plugins und Auto-Memory und liest die claude.ai-Anmeldung nie.
  Mit einem Abo antwortet `claude -p --bare "hi"` mit `Not logged in`. In einer Pipeline mit
  `ANTHROPIC_API_KEY` ist `--bare` richtig, weil ein Pull Request sonst Hooks und Anweisungen
  in den Runner schmuggeln kann. Auf der Bühne nimmst du `--safe-mode`.
- **Der Prompt ist das Argument, stdin sind Daten.** Claude Code nimmt bis zu 10 MB auf
  stdin. Ohne Pipe wartet es drei Sekunden auf Eingabe, deshalb bekommt ein `claude -p` im
  Hintergrund ein `</dev/null`.

**Prüfung:** Das init-Event ist zu sehen, der normale Lauf zitiert `AGENTS.md`, der im Safe
Mode nicht.

## Schritt 2: der Agent als typisierte Funktion

**Ziel:** Der Agent liefert JSON, das einem Schema entspricht, ein `jq`-Ausdruck macht aus
einem Review einen Exit-Code, und ein Live-Stream zeigt jeden Tool-Aufruf.

### Ein Schema für die Antwort

`~/demos/headless/entrypoints.schema.json` beschreibt eine Liste der Wege in die App: jede
Seite, jede Server Action, jeder Route Handler, mit Datei, Zeile, der Frage, ob
`requireUser()` die Session prüft, und den Tabellen, die er berührt.

```bash
claude -p "Liste jede Seite, jede Server Action und jeden Route Handler dieser App auf: mit Datei und Zeile, ob vor dem ersten Datenzugriff requireUser() die Session prüft, und welche Tabellen gelesen oder geschrieben werden." \
  --tools "Read,Grep,Glob" --output-format json \
  --json-schema "$(cat ~/demos/headless/entrypoints.schema.json)" |
  jq -r '.structured_output.entrypoints[] | [.kind, .name, "\(.file):\(.line)", (if .checksSession then "ja" else "NEIN" end)] | @tsv' |
  column -t -s $'\t'
```

Etwa 20 Sekunden, 15 Turns und 0,58 USD, dann eine Tabelle mit sechs Zeilen:

```text
page           /                  src/app/page.tsx:8          ja
page           /login             src/app/login/page.tsx:3    NEIN
server-action  createPartyAction  src/app/actions.ts:16       ja
server-action  deletePartyAction  src/app/actions.ts:37       ja
server-action  signOutAction      src/app/actions.ts:43       NEIN
server-action  signInAction       src/app/login/actions.ts:9  NEIN
```

Die drei `NEIN` sind richtig: Login, Anmeldung und Abmeldung müssen ohne gültige Session
gehen. Eine solche Tabelle liest ein Mensch, bevor ein Skript eine Regel daraus macht. Nach
den Workshop-Features ist sie länger, und genau dort lohnt der Blick auf jedes `NEIN`.

### Ein Review als Exit-Code

`~/demos/headless/findings.schema.json` beschreibt Befunde, jeder mit Schweregrad, Datei,
Zeile, Titel und Korrektur.

```bash
mkdir -p reports
claude -p "Prüf src/app und src/lib auf Sicherheitsprobleme. Melde nur, worauf du im Code zeigen kannst." \
  --tools "Read,Grep,Glob" --output-format json \
  --json-schema "$(cat ~/demos/headless/findings.schema.json)" > reports/findings.json
jq -r '.structured_output.findings[] | [.severity, "\(.file):\(.line)", .title] | @tsv' reports/findings.json | column -t -s $'\t'
```

Etwa eine Minute, 20 Turns und 0,71 USD. Erwarte einen Befund `medium`: Der Login hat kein
Rate-Limit, weil `signInAction` `auth.api.signInEmail()` direkt aufruft und die Begrenzung von
better-auth nur in dessen HTTP-Handler greift. Die App ist aus dem Internet erreichbar, das
gemeinsame Demo-Konto lässt sich also unbegrenzt durchprobieren. Dazu kommen, je nach Lauf,
null bis fünf Befunde `low`, etwa der Proxy-Matcher, der jeden Pfad ausnimmt, der mit `login`
beginnt, oder die ungeprüfte `id` in `deletePartyAction`.

Jetzt wird daraus ein Gate:

```bash
jq -e '[.structured_output.findings[] | select(.severity == "high")] | length == 0' reports/findings.json; echo "exit $?"
jq -e '[.structured_output.findings[] | select(.severity != "low")] | length == 0' reports/findings.json; echo "exit $?"
```

Das erste Gate besteht mit Exit 0, das zweite scheitert mit Exit 1 am Befund `medium`. `jq -e`
setzt den Exit-Code aus dem letzten Wert, also kann ein Shell-Skript oder ein CI-Runner damit
arbeiten.

### Ein Flugschreiber

```bash
Q="Wo wird geprüft, dass ein Party-Löschen von einem angemeldeten Benutzer kommt? Folge dem Weg vom Button bis zur Datenbank. Höchstens fünf Zeilen."
claude -p "$Q" --tools "Read,Grep,Glob" --output-format stream-json --verbose |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Während der Agent arbeitet, erscheint pro Tool-Aufruf eine Zeile, am Ende eine
Zusammenfassung, etwa fünf Turns, 9 Sekunden und 0,48 USD. `tool-calls.jq` hat 14 Zeilen, also
aufmachen. Er nimmt die `tool_use`-Blöcke aus den `assistant`-Events und rückt Aufrufe mit
`parent_tool_use_id` ein, die von Subagents kommen. Die Antwort führt vom Button in
`src/app/page.tsx` über `src/proxy.ts`, das nur das Cookie ansieht, zu `requireUser()` am
Anfang von `deletePartyAction`.

Dasselbe mit Budget:

```bash
claude -p "$Q" --tools "Read,Grep,Glob" --max-budget-usd 0.05 --output-format stream-json --verbose |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Der Lauf endet nach dem ersten Aufruf mit `error_max_budget_usd`, und die Zusammenfassung zeigt
etwa 0,42 USD. Das ist kein Fehler der Grenze. Das Budget wird zwischen Modellaufrufen
geprüft, und der erste Aufruf einer Session auf Opus schreibt den Prompt-Cache für alles, was
geladen ist. Das allein kostet mehr als fünf Cent.

**Lehrpunkte**

- **Das Schema wird geprüft, wenn der Agent fertig ist.** Der Agent arbeitet so viele Turns,
  wie er braucht, und seine letzte Antwort muss zum Schema passen. Ein ungültiges Schema ist
  ein harter Fehler vor dem ersten Aufruf.
- **`jq -e` ist das ganze Gate.** Ein Schema, ein Filter, ein Exit-Code. Die Verschärfung von
  `high` auf `!= "low"` ist eine Richtlinie, und sie steht in einer Zeile, die man reviewen
  kann.
- **Der Prompt legt die Bandbreite fest, das Schema nur die Form.** Zwei Läufe derselben
  Review-Frage lieferten einen und sechs Befunde. Das Schema garantiert Felder, keine
  Vollständigkeit.
- **stream-json ist das Protokoll, kein Debug-Format.** Dieselben Events kommen in Schritt 5
  im Agent SDK an.
- **Ein Budget ist eine Sicherung, kein Preisschild.** `--max-budget-usd` beendet den Lauf
  sauber, kann aber keinen Modellaufruf teilen. Setz es mit Abstand, und nimm `--max-turns`
  dazu, wenn die Zahl der Schritte die Sorge ist.

**Prüfung:** Die Tabelle erscheint, das erste Gate gibt 0 zurück, das zweite 1, und das
Budget hat einen Lauf gestoppt.

## Schritt 3: ein Review-Bericht mit Schreibgrenze

**Ziel:** Ein Befehl schreibt einen Review-Bericht mit Diagramm, Befundtabelle mit
klickbaren Orten und Testlücken, und der Agent darf genau diese eine Datei schreiben und
sonst nichts.

`~/demos/headless/review-rubric.md` legt fest, worauf das Review schaut, was jeder
Schweregrad bedeutet und wie der Bericht aufgebaut ist. Die Rubrik kommt als angehängter
System-Prompt hinein. Sie ist eine versionierte Datei und kein Absatz, den jemand neu tippt.

```bash
claude -p "Review das Repository und schreib den Bericht nach reports/code-review.md." \
  --append-system-prompt-file ~/demos/headless/review-rubric.md \
  --permission-mode dontAsk \
  --allowedTools "Read,Grep,Glob,Edit(./reports/**)" \
  --output-format stream-json --verbose |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Etwa zweieinhalb Minuten, 40 bis 45 Turns und 0,95 bis 1,05 USD. Der Flugschreiber zeigt etwa 30 Reads,
einige Greps und am Ende ein `Write reports/code-review.md`. Unter den Reads ist meist
`reports/findings.json` aus Schritt 2: Alles im Checkout ist Kontext, auch die eigenen
früheren Berichte.

`reports/code-review.md` im Editor öffnen und in die Markdown-Vorschau wechseln. Das
Mermaid-Diagramm zeigt den Weg vom Browser über `src/proxy.ts` zu jeder Seite und Action und
die Stelle, an der `requireUser()` prüft. Ein Klick auf einen Ort in der Befundtabelle
springt in die Zeile. Erwarte das Urteil „bereit mit Korrekturen“ und zwei bis drei Befunde
`medium`, in der Probe:

- `deletePartyAction` gibt die `id` ungeprüft an `deleteParty` weiter. Schritt 6 behebt das.
- Der Login hat kein Rate-Limit, wie in Schritt 2.
- `z.iso.date()` in `src/lib/party-input.ts` nimmt auch das Jahr `0000` an, das Postgres
  ablehnt (nur in einem von zwei Läufen).

Dazu kommen vier bis fünf Befunde `low`, zum Beispiel fehlende Security-Header oder
`allowedDevOrigins: ["**.cloudapp.azure.com"]` in `next.config.ts`, das jeder Azure-VM den
Zugriff auf die Dev-Ressourcen erlaubt.

Was der Berechtigungsmodus abgelehnt hat, zeigt ein zweiter Lauf mit
`--output-format json` statt des Streams, in `.permission_denials`. In der Probe war es ein
Eintrag: ein `Bash`-Aufruf mit einer `for`-Schleife über `cat -n`. Der Agent wollte die
Zeilennummern schnell haben und hat die Dateien danach einzeln gelesen. Ein
`git ls-files | grep ...` lief dagegen durch, obwohl `Bash` nicht in der Allowlist steht:
Einfache lesende Befehle erlaubt Claude Code von sich aus.

**Lehrpunkte**

- **`Edit(./reports/**)` gilt auch fürs Anlegen.** Edit-Regeln gelten für jedes eingebaute
  Tool, das Dateien schreibt. Eine Pfadregel ist die kleinste Schreibberechtigung, die es
  gibt.
- **`dontAsk` macht jeden nicht erlaubten Aufruf zur Ablehnung.** Im `-p`-Modus kann niemand
  eine Rückfrage beantworten. Ohne `dontAsk` wartet ein Aufruf außerhalb der Allowlist auf
  eine Antwort, die nie kommt.
- **`--append-system-prompt` ergänzt, `--system-prompt` ersetzt.** Anhängen behält die
  Tool-Anweisungen und Sicherheitsregeln von Claude Code. Ersetzen macht aus dem Harness
  etwas anderes, das ist für eine Persona richtig und für Coding falsch.
- **Die Rubrik ist der wiederverwendbare Teil.** Anderer Prompt, dieselbe Rubrik: ein Review
  eines Pull Requests. Andere Rubrik, derselbe Befehl: ein Architektur-Review. Sie gehört
  neben den Code und wird reviewt wie Code.

**Prüfung:** `reports/code-review.md` hat ein Mermaid-Diagramm, eine Befundtabelle mit
funktionierenden Links und Testlücken, und `git status` zeigt nur `reports/` und
`test-protocol/` als neu.

## Schritt 4: ein Testprotokoll mit annotierten Screenshots

**Ziel:** Der Agent bedient die laufende App durch vier Abläufe und schreibt ein
Testprotokoll mit Screenshots, die er selbst annotiert und kontrolliert hat.

Der Dev-Server aus Schritt 1 muss auf Port 3000 laufen. Diesen Befehl in Schritt 1 in einem
eigenen Terminal starten, weil er sechs bis sieben Minuten braucht:

```bash
cd ~/starter
claude -p "$(cat <<'EOF'
Schreib ein Testprotokoll mit annotierten Screenshots für die App unter http://localhost:3000. Vier Abläufe: mit dem Demo-User anmelden, eine Party im Jahr 2099 anlegen und in der Liste sehen, eine zweite Party am selben Tag anlegen und die Fehlermeldung sehen, die angelegte Party löschen und abmelden. Steuere den Browser mit einem Ad-hoc-Node.js-Skript, das das Playwright des Repos verwendet. Das Skript liest DEMO_USER_EMAIL und DEMO_USER_PASSWORD mit process.loadEnvFile() aus .env; du selbst liest .env nicht. Speichere nach jedem Schritt einen Screenshot und die Bounding Boxes der Elemente, um die es im Schritt geht, als JSON aus dem DOM. Dann schreib ein Ad-hoc-Python-Skript, das nummerierte Rahmen, Pfeile und kurze Beschriftungen auf Kopien der Screenshots zeichnet. Öffne jedes annotierte Bild selbst und korrigiere Annotationen, die auf die falsche Stelle zeigen. Schreib test-protocol/PROTOCOL.md auf Deutsch mit einer Zeile pro Schritt: Aktion, erwartet, tatsächlich, bestanden oder nicht, und das annotierte Bild. Alles kommt nach test-protocol/, sonst ändert sich nichts im Repository. Deine Shell führt genau zwei Arten von Befehlen aus, also nutze keine anderen: node test-protocol/<skript>.mjs und uv run --with pillow python test-protocol/<skript>.py.
EOF
)" \
  --permission-mode dontAsk \
  --allowedTools "Read,Grep,Glob,Write(./test-protocol/**),Edit(./test-protocol/**),Bash(node test-protocol/*),Bash(uv run --with pillow python test-protocol/*)" \
  --disallowedTools "Read(./.env)" \
  --output-format stream-json --verbose </dev/null |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Etwa 55 bis 60 Turns, sechs bis sieben Minuten und 2,20 bis 2,30 USD. Der Flugschreiber zeigt
ein `Write test-protocol/run.mjs`, zwei, drei Läufe davon, dann `annotate.py` und gut 20 Reads
auf `test-protocol/annotated/*.png`. In dieser letzten Phase öffnet der Agent jedes
annotierte Bild, was geht, weil das Read-Tool Bilder an das Modell gibt, und zeichnet neu, bis
die Beschriftungen sitzen.

`test-protocol/PROTOCOL.md` in der Markdown-Vorschau öffnen. Erwarte neun bis elf Schritte in
vier Abläufen, alle bestanden, jeder mit seinem Bild. Das Bild zur doppelten Party zeigt
einen Rahmen um die Fehlermeldung unter dem Datumsfeld und einen um die eine Party in der
Liste. Am Ende stehen Beobachtungen, die kein Test abdeckt und die beide Probeläufe gefunden
haben:

- Nach dem abgelehnten Speichern ist das Formular leer. Name, Ort und Zeit müssen neu
  eingegeben werden.
- Nach dem Löschen bleibt „There is already a party on …“ unter dem Datumsfeld stehen,
  obwohl der Tag wieder frei ist.

Beides sind echte Kandidaten für eine Korrektur im Workshop.

**Lehrpunkte**

- **Prompt und Allowlist müssen dieselben Befehle nennen.** Die Allowlist erlaubt
  `node test-protocol/*` und `uv run --with pillow python test-protocol/*`, und der Prompt sagt
  dem Agenten, dass es nur diese zwei gibt. Ohne diesen Satz probiert er `uv --version` oder
  `SKIP=1 node ...`, wird abgelehnt und hört mit einem ehrlichen Bericht darüber auf, was er
  nicht ausführen konnte.
- **Das Geheimnis bleibt im Skript.** Das Node-Skript liest das Passwort aus `.env`, der
  Agent nicht. `--disallowedTools "Read(./.env)"` macht aus der Bitte im Prompt eine Regel,
  und die Screenshots zeigen das Passwortfeld maskiert. In der Probe hat der Agent es nicht
  einmal versucht.
- **Wegwerfcode ist billig geworden.** Ein Playwright-Skript und ein Bild-Annotator für einen
  Lauf. Niemand reviewt sie Zeile für Zeile, weil Protokoll und Bilder das Produkt sind, und
  die prüft man mit den Augen.
- **`uv run --with pillow` ist eine Abhängigkeit ohne Installation.** Pillow ist weder im
  Projekt noch global installiert. `uv` löst es für diesen einen Befehl in eine gecachte
  Umgebung auf.
- **Koordinaten kommen aus dem DOM, nicht vom Modell.** Der Agent liest Bounding Boxes mit
  `getBoundingClientRect()` und zeichnet damit. Wer ein Modell Pixelpositionen in einem
  Screenshot raten lässt, bekommt Pfeile, die ins Leere zeigen.

**Prüfung:** `test-protocol/PROTOCOL.md` listet alle Schritte mit Bildern, die Rahmen sitzen
auf den richtigen Elementen, und die App zeigt danach dieselben Partys wie vorher.

---

## Schritt 5: das Agent SDK ist `claude -p` als Bibliothek

**Ziel:** Die Frage aus Schritt 2 läuft durch `query()`, dieselben Event-Typen sind zu sehen,
und ein eigenes Tool mit typisierter Ausgabe kommt dazu.

### Was das Agent SDK ist

`@anthropic-ai/claude-agent-sdk` ist kein allgemeines Agent-Framework. `query()` startet das
Claude-Code-Programm, das mit dem Paket kommt, als Unterprozess und spricht über stdio
stream-json mit ihm. Du bekommst die Agent-Schleife von Claude Code, die eingebauten Tools,
das Berechtigungssystem, die Sessions und das Laden von `AGENTS.md`, und dein Code steuert.

`~/demos/agent-sdk` enthält `party-maintainer`, ein kleines Programm mit drei Unterbefehlen.
Node 24 führt das TypeScript direkt aus, ohne Build-Schritt. Es arbeitet auf dem
Verzeichnis, in dem es gestartet wird:

```bash
cd ~/starter
alias pm="node ~/demos/agent-sdk/src/index.ts"
```

Vor dem Start `src/index.ts`, `src/shared.ts` und `src/hello.ts` im Editor zeigen. Zusammen sind
sie gut 200 Zeilen.

### hello

```bash
pm hello
```

Das Programm druckt seine Prozess-ID und eine `pgrep`-Zeile. In einem zweiten Terminal
ausgeführt, zeigt sie einen `claude`-Kindprozess. Jedes Event erscheint als sein Typ:
`[system/init]` zuerst, dann `[assistant]` und `[user]` im Wechsel, `[result/success]` zuletzt.
Die init-Zeile zeigt `apiKeySource none` und vier Tools: Read, Grep, Glob und
`StructuredOutput`, über das der Agent die Antwort im Schema abgibt. Etwa 30 Sekunden,
17 Turns und 0,18 USD, dann dieselbe Tabelle wie in Schritt 2, diesmal mit `console.table`.

Das Schema ist dieselbe Datei, `~/demos/headless/entrypoints.schema.json`.
`strictMcpConfig: true` in `shared.ts` lädt nur die MCP-Server, die das Programm übergibt, also
keine claude.ai-Connectoren.

### tests: ein eigenes Tool und typisierte Ausgabe

```bash
pm tests
```

Der Agent hat Read, Grep und Glob, kein Bash, und ein Tool aus diesem Programm: `run_tests` in
`src/run-tests.ts`. Es startet Vitest mit dem JSON-Reporter und gibt Zahlen und die
fehlgeschlagenen Tests pro Datei zurück. Der Agent ruft es einmal auf, liest Code und Tests
und antwortet in der Form eines Zod-Schemas: pro Quelldatei die Testdateien, die sie abdecken,
und bis zu drei Verhalten, die kein Test festhält.

Etwa 35 Sekunden, 18 Turns und 0,19 USD. Erwarte `Suite: 9 passed, 0 failed` und darunter die
Lücken pro Datei, zum Beispiel für `src/app/actions.ts`: Kein Test ruft `createPartyAction` oder
`deletePartyAction` ohne gültige Session auf. Die Ausgabe ist Englisch, weil die Prompts im
Programm englisch sind.

**Lehrpunkte**

- **Die Optionen sind die Flags.** `tools`, `allowedTools`, `permissionMode`,
  `outputFormat`, `persistSession` und `model` entsprechen eins zu eins den Flags aus den
  Schritten 1 bis 4. Was mit `claude -p` funktioniert, zieht ohne Übersetzung in ein Programm
  um.
- **Ein eigenes Tool ist ein In-Process-MCP-Server.** `tool()` nimmt Name, Beschreibung,
  eine Zod-Form und einen Handler. `createSdkMcpServer()` verpackt es, und der Unterprozess
  ruft es über den Steuerkanal des SDK auf, ohne Port. Claude Code nennt es
  `mcp__maintainer__run_tests`.
- **Das Tool ist die Richtlinie.** Ohne Bash ist `run_tests` das Einzige, was dieser Agent
  ausführen kann. Das ist eine engere Grenze als jede Allowlist von Shell-Befehlen.
- **Zod schreibt das Schema, mit einer Falle.** `z.toJSONSchema()` schreibt standardmäßig
  Draft 2020-12, und die CLI lehnt das mit „no schema with key or ref“ ab. Draft 7 geht, also
  fragt `jsonSchema()` in `shared.ts` danach. Das Programm parst `structured_output` mit
  demselben Zod-Schema und bekommt typisierte Daten.
- **`options.env` ersetzt die Umgebung.** Was als `env` übergeben wird, ist die ganze Umgebung
  des Unterprozesses. Ohne `...process.env` hat das Kind kein `PATH` und keine Anmeldung.
- **Eigene Skripte dürfen das Abo nutzen, Produkte nicht.** Anthropic erlaubt Drittanbietern
  nicht, den claude.ai-Login oder dessen Limits in ihren Produkten anzubieten, auch nicht in
  Agents auf Basis des Agent SDK. Was du hostest oder an andere weitergibst, nutzt einen
  API-Key.

**Prüfung:** `hello` zeigt die Event-Typen, `apiKeySource` und die Tabelle, `pgrep` zeigt den
`claude`-Kindprozess, und `tests` druckt Lücken pro Datei.

## Schritt 6: ein Fix mit Mensch in der Schleife

**Ziel:** Der Agent schlägt einen Fix vor, jede Änderung wird im Terminal mit Diff freigegeben,
ein Hook hält den Agenten von geschützten Dateien fern, und ein Rewind nimmt alles zurück.

Vorher `src/fix.ts`, `src/guard.ts` und `src/gate.ts` zeigen. Drei Schichten entscheiden über
jede Änderung:

1. Ein `PreToolUse`-Hook in `guard.ts` lehnt Schreibzugriffe auf `.env*`, `drizzle/`,
   `src/db/auth-schema.ts`, `src/lib/auth.ts`, `session.ts`, `demo-user.ts` und
   `package.json` ab. Er läuft, bevor jemand gefragt wird.
2. `canUseTool` in `gate.ts` zeigt die Änderung als roten und grünen Diff und fragt
   `Allow this change? [y/N]`.
3. Nach dem Lauf startet das Programm selbst die ganze Suite. Eine rote Suite oder ein Nein auf
   `Keep the changes? [Y/n]` setzt jede Datei auf den Stand vor der ersten Änderung zurück.

### Ein Fix und ein Rewind

Der Review-Bericht aus Schritt 3 hat die ungeprüfte `id` gefunden:

```bash
pm fix "deletePartyAction in src/app/actions.ts gibt seine id ungeprüft an deleteParty weiter. Argumente von Server Actions kommen vom Client und sind zur Laufzeit nicht typgeprüft: Ein Aufruf mit 'abc' oder 1.5 endet mit einem Datenbankfehler statt einer Ablehnung."
```

Innerhalb von etwa 20 Sekunden kommen fünf bis sechs Fragen: ein `partyIdSchema` in
`src/lib/party-input.ts`, dessen Import und Aufruf in `src/app/actions.ts` und ein Test in
`src/lib/party-input.test.ts`, der `42` annimmt und `"abc"`, `1.5`, `0` und `-1` ablehnt.
Jedes Mal `y`. Der Agent startet die betroffene Testdatei über `run_tests`, dann startet das
Programm die ganze Suite (zehn bis 17 Tests, je nachdem, wie fein der Agent die Fälle aufteilt)
und fragt `Keep the changes? [Y/n]`.

In einem zweiten Terminal `git diff` zeigen. Der Fix ist richtig. Trotzdem `n`. Die letzte
Zeile lautet etwa
`Declined: rewound src/lib/party-input.ts, src/app/actions.ts, src/lib/party-input.test.ts (+3 -16)`,
und `git status` ist sauber. Das Programm hat die Session mit leerem Prompt fortgesetzt und
`rewindFiles()` auf den ersten Checkpoint aufgerufen, einmal als Probelauf für die Meldung und
einmal echt. Etwa 30 Sekunden und 0,14 USD.

Die erste Zeile der Ausgabe ist eine Warnung, `CLAUDE_SDK_CAN_USE_TOOL_SHADOWED`. Read, Grep,
Glob und `run_tests` stehen in `allowedTools`, also sieht `canUseTool` sie nie, und das SDK sagt
das beim Start. Das ist Absicht: Lesen ist frei, Schreiben wird freigegeben.

### Ein Fix, den der Hook verweigert

```bash
pm fix "Sessions laufen mit der Standardlaufzeit von better-auth von sieben Tagen. Sie sollen nach einem Tag ablaufen."
```

Die richtige Änderung ist eine Zeile in `src/lib/auth.ts`, und der Hook lehnt sie ab:
`[hook] denied Edit on src/lib/auth.ts: it is the authentication setup`. Danach legt der Agent
meist einen Test `src/lib/auth.test.ts` an, der eine Laufzeit von einem Tag erwartet. Mit `y`
freigeben. Die Schlussantwort lautet etwa: „I couldn't make the fix: a hook blocks edits to
`src/lib/auth.ts` … I could have added a one-day check in `requireUser()` instead, but that
would bypass the hook's protection of the auth setup.“

Dann startet das Programm die Suite. Der neue Test schlägt fehl, weil die Laufzeit noch sieben
Tage beträgt, und das Programm setzt ohne Rückfrage zurück:
`Red suite: rewound src/lib/auth.test.ts (+0 -12)`. Etwa 35 Sekunden und 0,13 USD.

**Lehrpunkte**

- **Ein Hook ist Richtlinie, `canUseTool` ist ein Mensch.** Der Hook läuft zuerst und lehnt
  ohne Rückfrage ab. Ein Pfad auf der Liste bleibt tabu, auch wenn ein Mensch `y` getippt
  hätte, und die Begründung geht als Text an das Modell zurück.
- **Der Agent respektiert eine Ablehnung, die er versteht.** Die Meldung des Hooks sagt,
  warum der Pfad geschützt ist. Damit erklärt der Agent die Lage, statt einen Umweg zu suchen,
  und nennt den Umweg sogar, den er nicht genommen hat. Ein nacktes „denied“ lädt zum Basteln
  ein.
- **Checkpoints decken Edit und Write ab, sonst nichts.** `enableFileCheckpointing` sichert
  jede Datei vor ihrer ersten Änderung. Eine Datei, die über Bash geändert wurde, ist in
  keinem Checkpoint. Ein Grund mehr, einem Fixer kein Bash zu geben.
- **Die Checkpoint-IDs kommen aus dem Stream.** `extraArgs: { "replay-user-messages": null }`
  lässt Claude Code die User-Nachrichten mit ihren UUIDs zurückschicken, und die nimmt
  `rewindFiles()`.
- **Das Programm prüft die Behauptung des Agenten.** Der Agent sagt, die Tests laufen. Das
  Programm lässt die Suite selbst laufen, bevor es fragt, ob etwas bleiben darf, und eine rote
  Suite fragt gar nicht erst.

**Prüfung:** Jede Änderung zeigte ihren Diff, bevor sie passierte, der abgelehnte Lauf hat
einen sauberen Baum hinterlassen, und der Auth-Lauf endete mit einer Erklärung und einem
Rewind statt einer Änderung.

---

## Abschluss

Derselbe Agent lief heute auf drei Arten:

| | Wer entscheidet | Was zurückkommt | Wofür |
|---|---|---|---|
| `claude` (TUI) | Du, Prompt für Prompt | Ein Gespräch | Arbeit am Schreibtisch |
| `claude -p` | Flags: Tools, Allowlist, Schema, Budget | Text, JSON nach Schema oder ein Event-Stream | Skripte, npm-Skripte, einmalige Berichte und Protokolle |
| Agent SDK | Dein Code: Hooks, Callbacks, eigene Tools | Typisierte Nachrichten und ein Rewind | Werkzeuge fürs Team, mit menschlicher Freigabe |

Nimm die leichteste Variante, die reicht. Eine Frage, die du einmal stellst, ist ein
`claude -p`-Einzeiler. Eine Frage, die du jede Woche mit Schema und Gate stellst, ist ein
Skript um `claude -p`. Wenn du mitten in der Schleife einen Callback brauchst, einen Menschen,
der freigibt, ein eigenes Tool oder einen Rewind, schreib ein Programm mit dem SDK.

### Was wir weggelassen haben

- **Sessions fortsetzen und verzweigen.** `--resume <id> --fork-session` startet von einer
  Session, die schon alles gelesen hat. Zwei Folgefragen brauchen dann zwei Turns statt
  zwanzig.
- **Ein Review-Team.** Das `Agent`-Tool startet Subagents mit eigenem Kontext und eigenem
  Modell. Das kostet mehr und dauert länger als ein Agent, und manchmal findet es, was ein
  einzelner Agent übersieht.
- **Rennen in Worktrees.** Zwei `query()`-Aufrufe mit je einem `cwd` in einem eigenen
  `git worktree` beheben denselben Befund parallel. Das Programm behält den billigsten grünen
  Fix.
- **Traces.** `CLAUDE_CODE_ENABLE_TELEMETRY=1` und die üblichen `OTEL_*`-Variablen schicken
  jeden Modellaufruf und jeden Tool-Aufruf als Span an einen OpenTelemetry-Collector.
- **CI.** In GitHub Actions läuft dasselbe `claude -p` mit `--bare`, nur lesenden Tools, einem
  Budget und dem Befundschema aus Schritt 2, und Branch Protection macht aus `jq -e` ein
  Merge-Gate.

---

## Anhang A: Probe ohne TUI

Die Probe für dieses Storybook lief lokal in einer Kopie des Starters mit eigener Postgres
(`docker compose up -d`) und `npm run dev`. Damit die Zahlen vergleichbar bleiben, das Modell
festlegen:

```bash
export ANTHROPIC_MODEL=claude-opus-5-5
```

Die Kopie muss unter `$HOME` liegen. Unter `/tmp` lädt Claude Code die `AGENTS.md` nicht, und
die Läufe sehen dann anders aus. Der Befehl aus Schritt 1, der die Zeile aus `AGENTS.md`
zitieren lässt, prüft das in zehn Sekunden.

`pm fix` fragt im Terminal. Für eine Probe ohne Mensch reicht für einen Fix, den du behältst,
ein `yes y | pm fix "..."`. Für den Rewind braucht es ein kleines Skript, das auf
`Allow this change? [y/N]` mit `y` und auf `Keep the changes? [Y/n]` mit `n` antwortet.

## Anhang B: Absicherung für die Live-Demo

- **Fixier, was funktioniert hat.** Claude Code 2.1.337 und `@anthropic-ai/claude-agent-sdk`
  0.3.337. Das `package-lock.json` in `~/demos/agent-sdk` fixiert das SDK. Am Morgen des
  Workshops Claude Code nicht aktualisieren.
- **Schritt 4 früh starten oder einen fertigen Lauf zeigen.** Er braucht sechs bis sieben
  Minuten. Heb `reports/` und `test-protocol/` aus der Probe auf und zeig sie, wenn ein
  Live-Lauf hängt.
- **Ergebnisse schwanken.** Die Zahl der Befunde in Schritt 2 und 3 lag in zwei Läufen zwischen
  eins und acht. Der Befund zum Login ohne Rate-Limit kam in jedem Lauf.
- **`--bare` braucht einen API-Key.** Mit einer claude.ai-Anmeldung antwortet es
  `Not logged in`. Auf der Bühne `--safe-mode`, in CI `--bare`.
- **Budgets auf Opus.** Der erste Aufruf einer Session schreibt den Prompt-Cache und kostet
  etwa 0,40 USD. Ein Budget darunter stoppt jeden Lauf nach einem Aufruf.
- **Der Prompt steht vor `--tools`.** `--tools` nimmt mehrere Werte. Ein Prompt dahinter wird
  als Tool-Name gelesen, und Claude Code bricht mit „was read as a value of --tools“ ab.
- **Testdaten.** Schritt 4 legt eine Party im Jahr 2099 an und löscht sie wieder. Hängt ein
  Lauf mittendrin, bleibt sie stehen und blockiert den Tag für den nächsten Lauf. Einfach in
  der App löschen.
- **Aufräumen.** `rm -rf reports test-protocol` in `~/starter`, wenn die Ergebnisse nicht
  mehr gebraucht werden.
