# Storybook: Claude Code ohne Fenster

**Party Planner: derselbe Agent als Skript und als Bibliothek, in 90 Minuten**

## Worum es geht

Bis hierhin saßen alle vor dem Fenster von Claude Code. Jede Rückfrage hat ein Mensch
beantwortet, und jede Antwort hat ein Mensch gelesen. In diesem Block verschwindet das
Fenster. Derselbe Agent läuft als Einzeiler in der Shell, als Baustein in einem Skript und
als Bibliothek in einem eigenen Programm. Die App ändert sich dabei nicht. Gebaut wird die
Maschinerie drumherum.

Ohne Fenster muss alles, was vorher ein Mensch nebenbei erledigt hat, vorher entschieden
werden. Darum geht es in diesem Block, nicht um Flags. Die Flags sind nur die Stellen, an
denen man die Entscheidungen hinschreibt.

Die Teilnehmenden schauen hauptsächlich zu. Die Einzeiler aus Schritt 1 und 2 sind billig und
können auf jeder VM mitlaufen.

## Der rote Faden: vier Fragen

Jeder Schritt beantwortet eine oder mehrere dieser Fragen. Sie stehen auf einer Folie oder am
Whiteboard und bleiben den ganzen Block über sichtbar.

1. **Was weiß der Agent?** Welche Anweisungen, Dateien und Werkzeuge hat er im Kontext?
2. **Was darf er?** Was kann er lesen, schreiben, ausführen?
3. **Wie prüfe ich, was zurückkommt?** Woran erkenne ich, dass das Ergebnis stimmt?
4. **Wer antwortet, wenn er fragen würde?** In der TUI bist du das. Ohne Fenster ist niemand da.

### Die Landkarte

Zu Beginn zeigst du diese Tabelle mit nur der ersten Zeile. Die anderen Zeilen füllst du im
Lauf des Blocks, die Zeile `claude -p` nach Schritt 4 und die Zeile Agent SDK nach Schritt 6.
Im Abschluss steht sie vollständig.

| | Was weiß er? | Was darf er? | Wie prüfe ich? | Wer antwortet? |
|---|---|---|---|---|
| `claude` (TUI) | `AGENTS.md`, Skills, MCP-Server | was du freigibst | du liest mit | du, bei jeder Rückfrage |
| `claude -p` | | | | |
| Agent SDK | | | | |

### Zeitplan

| Schritt | Thema | Fragen | Minuten |
|---|---|---|---|
| | Einstieg: vier Fragen, Landkarte | | 5 |
| 1 | Derselbe Agent ohne Fenster | 1, 4 | 10 |
| 2 | Die Antwort als Vertrag | 3 | 20 |
| 3 | Ein Agent, der genau eine Datei schreiben darf | 2 | 12 |
| 4 | Ein Agent, der Code ausführt | 2, 3 | 10 |
| 5 | Derselbe Agent als Bibliothek | 1, 2 | 8 |
| 6 | Vier Schichten um eine Änderung | 2, 3, 4 | 20 |
| | Abschluss | | 5 |

### Vorbereitung

Die VMs bringen alles mit: `~/starter` mit `.env` und migrierter Datenbank,
`~/demos/headless` mit Schemas, `jq`-Filter und Review-Rubrik
([README](demos/headless/README.md)), `~/demos/agent-sdk` mit dem Programm für die Schritte 5
und 6 ([README](demos/agent-sdk/README.md)), dazu `jq`, `uv` und das Chromium von Playwright.
Alle Befehle laufen in `~/starter`.

Claude Code ist auf den VMs ohne Anmeldung installiert. Einmal pro VM:

```bash
claude auth login
```

Vor dem Start in einem zweiten Terminal die App starten und in einem dritten den langen Lauf
aus Schritt 4. Er braucht sechs bis sieben Minuten und ist fertig, wenn Schritt 4 dran ist.

```bash
cd ~/starter && npm run dev    # http://localhost:3000, von außen https://<host>:8443
```

Jeder Lauf kostet Kontingent des Claude-Abos. Der ganze Block kostet etwa 7 USD zum
Listenpreis von Claude Opus 5.5. Dauern, Kosten und Ergebnisse in diesem Storybook stammen aus
zwei Probeläufen auf dem unveränderten Starter. Anhang B hat die Einzelheiten.

> **Trainer-Notizen** stehen in solchen Kästen. Sie sind für dich: Stolpersteine, Zahlen und
> Details, die du auf Nachfrage erklärst. Sie gehören nicht in den Vortrag.

---

## Schritt 1: derselbe Agent ohne Fenster

**Fragen:** Was weiß der Agent? Wer antwortet, wenn er fragen würde?

**Ziel:** Alle sehen, dass `claude -p` derselbe Agent ist wie die TUI, mit demselben Kontext,
nur ohne jemanden, der Rückfragen beantwortet.

### Eine Frage und eine Pipe

```bash
claude -p "Was macht diese App? Fünf Stichpunkte."
```

Etwa 12 Sekunden. Erwarte fünf Punkte mit Dateinamen und am Ende den Hinweis, dass
Terminfindung, Fahrgemeinschaften und Wichteln laut `AGENTS.md` erst kommen. Das steht
nirgends im Code, nur in `AGENTS.md`.

Jetzt Daten über stdin:

```bash
npm audit --json | claude -p \
  "Das ist die Ausgabe von npm audit für dieses Repository. Welche dieser Meldungen kann ein Angreifer in dieser App tatsächlich erreichen, und welche betreffen nur Build- oder Entwicklungswerkzeuge? Höchstens fünf Zeilen." \
  --tools "Read,Grep,Glob"
```

Etwa 15 Sekunden. Der Agent liest das JSON von stdin, öffnet dann `package.json` und den Code
und kommt zu dem Schluss: Alle vier Meldungen sind dieselbe esbuild-Lücke hinter
`drizzle-kit`, einem Entwicklungswerkzeug. Zur Laufzeit ist nichts davon erreichbar.

### Was er weiß

Das erste Event jedes Laufs listet, was geladen ist:

```bash
claude -p "hi" --output-format stream-json --verbose |
  jq 'select(.subtype == "init") | {model, skills, mcp_servers: [.mcp_servers[].name], tools: (.tools | length)}'
```

Und ob die Projektanweisungen dabei sind, zeigt eine Frage, die nur `AGENTS.md` beantworten
kann, einmal normal und einmal im Safe Mode, der Projektanweisungen, Skills, Hooks und
MCP-Server abschaltet:

```bash
P="Zitier wörtlich die Zeile aus deinen Projektanweisungen, die mit 'Before finishing a change' beginnt. Lies keine Dateien. Wenn du sie nicht im Kontext hast, antworte nur NICHT_GELADEN."
claude -p "$P" --tools ""
claude -p "$P" --safe-mode --tools ""
```

Der erste Lauf zitiert ``Before finishing a change: `npm run check && npm run test:e2e`.``,
der zweite antwortet `NICHT_GELADEN`.

**Lehrpunkte**

- **Derselbe Agent, derselbe Kontext.** `claude -p` lädt `AGENTS.md`, Skills, Hooks und
  MCP-Server genau wie die TUI. Alles, was geladen ist, geht mit jeder Anfrage hinaus und
  kostet bei jedem Aufruf.
- **`-p` vertraut dem Checkout und fragt niemanden.** Es gibt keinen Vertrauensdialog. Wer
  `claude -p` in einem fremden Repository startet, führt dessen Hooks aus und folgt dessen
  Anweisungen. Die Antwort auf „Wer antwortet?“ lautet hier: niemand. Die nächsten Schritte
  zeigen, was an diese Stelle tritt.

> **Trainer-Notizen**
>
> - Kosten in der Probe: Frage 0,22 USD, Pipe 0,14 USD, der Zitat-Test ohne Tools wenige Cent.
> - `--safe-mode` behält die claude.ai-Anmeldung. `--bare` schaltet dasselbe ab und mehr, liest
>   aber nie die claude.ai-Anmeldung: Mit einem Abo antwortet es `Not logged in`. `--bare` ist
>   der Schalter für CI mit `ANTHROPIC_API_KEY`, weil ein Pull Request sonst Hooks und
>   Anweisungen in den Runner bringen kann. Im Abschluss kommt das noch einmal.
> - Gibt es keine `CLAUDE.md`, lädt Claude Code die `AGENTS.md`. Der Starter hat nur diese.
> - Der Prompt muss vor `--tools ""` stehen. `--tools` nimmt mehrere Werte, ein Prompt dahinter
>   wird als Tool-Name gelesen, und Claude Code bricht ab.
> - Ohne Pipe wartet `claude -p` drei Sekunden auf stdin. Im Hintergrund deshalb `</dev/null`.
> - Dieselbe Sachfrage mit und ohne Safe Mode kostete 0,21 und 0,10 USD. Das ist der Preis des
>   geladenen Kontexts, falls jemand nach Zahlen fragt.

---

## Schritt 2: die Antwort als Vertrag

**Frage:** Wie prüfe ich, was zurückkommt?

**Ziel:** Der Agent liefert Daten statt Prosa, ein Skript macht daraus eine Entscheidung, und
alle sehen, dass die Form garantiert ist, der Inhalt nicht.

### Eine Tabelle statt eines Absatzes

`~/demos/headless/entrypoints.schema.json` beschreibt die Wege in die App: jede Seite, jede
Server Action, jeder Route Handler, mit Datei, Zeile und der Frage, ob `requireUser()` die
Session prüft.

```bash
claude -p "Liste jede Seite, jede Server Action und jeden Route Handler dieser App auf: mit Datei und Zeile, ob vor dem ersten Datenzugriff requireUser() die Session prüft, und welche Tabellen gelesen oder geschrieben werden." \
  --tools "Read,Grep,Glob" --output-format json \
  --json-schema "$(cat ~/demos/headless/entrypoints.schema.json)" |
  jq -r '.structured_output.entrypoints[] | [.kind, .name, "\(.file):\(.line)", (if .checksSession then "ja" else "NEIN" end)] | @tsv' |
  column -t -s $'\t'
```

Etwa 20 Sekunden, dann sechs Zeilen:

```text
page           /                  src/app/page.tsx:8          ja
page           /login             src/app/login/page.tsx:3    NEIN
server-action  createPartyAction  src/app/actions.ts:16       ja
server-action  deletePartyAction  src/app/actions.ts:37       ja
server-action  signOutAction      src/app/actions.ts:43       NEIN
server-action  signInAction       src/app/login/actions.ts:9  NEIN
```

Die drei `NEIN` sind richtig, denn Login und Abmeldung müssen ohne gültige Session gehen. Mit
den Workshop-Features ist die Tabelle länger, und genau dort lohnt der Blick auf jedes `NEIN`.

### Aus einem Review wird ein Exit-Code

```bash
mkdir -p reports
claude -p "Prüf src/app und src/lib auf Sicherheitsprobleme. Melde nur, worauf du im Code zeigen kannst." \
  --tools "Read,Grep,Glob" --output-format json \
  --json-schema "$(cat ~/demos/headless/findings.schema.json)" > reports/findings.json
jq -r '.structured_output.findings[] | [.severity, "\(.file):\(.line)", .title] | @tsv' reports/findings.json | column -t -s $'\t'
```

Etwa eine Minute. Erwarte einen Befund `medium`: Der Login hat kein Rate-Limit, und die App
ist aus dem Internet erreichbar. Dazu null bis fünf Befunde `low`.

```bash
jq -e '[.structured_output.findings[] | select(.severity == "high")] | length == 0' reports/findings.json; echo "exit $?"
jq -e '[.structured_output.findings[] | select(.severity != "low")] | length == 0' reports/findings.json; echo "exit $?"
```

Das erste Gate gibt 0 zurück, das zweite 1. Damit kann jedes Skript und jeder CI-Runner
arbeiten.

### Form garantiert, Wahrheit nicht

Jetzt die Ergebnisse der Probe zeigen. Dieselbe Review-Frage brachte in zwei Läufen einmal
einen und einmal sechs Befunde. Beide Male hatte die Ausgabe genau die Felder des Schemas.
In einem anderen Probelauf nannte der Agent `src/app/actions.ts:104` in einer Datei mit
46 Zeilen, in sauberem Format. Ein Schema bemerkt so etwas nicht und kann es nicht bemerken.

### Zusehen und begrenzen

Wer nicht danebensitzt, braucht einen Flugschreiber:

```bash
Q="Wo wird geprüft, dass ein Party-Löschen von einem angemeldeten Benutzer kommt? Folge dem Weg vom Button bis zur Datenbank. Höchstens fünf Zeilen."
claude -p "$Q" --tools "Read,Grep,Glob" --output-format stream-json --verbose |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Pro Tool-Aufruf erscheint eine Zeile, am Ende eine Zusammenfassung mit Turns, Sekunden und
Dollar. Die Antwort führt vom Button über `src/proxy.ts`, das nur das Cookie ansieht, zu
`requireUser()` in `deletePartyAction`. Und eine Sicherung:

```bash
claude -p "$Q" --tools "Read,Grep,Glob" --max-budget-usd 0.05 --output-format stream-json --verbose |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Der Lauf endet nach dem ersten Aufruf mit `error_max_budget_usd`.

**Lehrpunkte**

- **Das Schema garantiert die Form, nicht die Wahrheit.** Ein Skript kann sich auf die Felder
  verlassen, auf den Inhalt nicht. Wer Ergebnisse eines Agenten weiterverarbeitet, braucht
  eine zweite Prüfung, die nicht vom Modell kommt. In Schritt 6 übernimmt das ein Testlauf.
- **Eine Richtlinie in einer Zeile.** Schema, `jq`-Filter, Exit-Code: Das ist das ganze Gate.
  Die Verschärfung von `high` auf alles außer `low` ist eine Entscheidung, die in einer Zeile
  steht, die man reviewen kann.
- **Zusehen und begrenzen ersetzen das Danebensitzen.** Der Event-Stream zeigt, was der Agent
  tut, und ein Budget beendet einen Lauf, der aus dem Ruder läuft. Ein Budget ist eine
  Sicherung, kein Preisschild.

> **Trainer-Notizen**
>
> - Kosten in der Probe: Tabelle 0,58 USD, Review 0,71 USD, Flugschreiber 0,48 USD,
>   Budget-Lauf 0,42 USD.
> - Der Budget-Lauf zeigt 0,42 USD trotz Grenze von 0,05 USD. Das Budget wird zwischen
>   Modellaufrufen geprüft, und der erste Aufruf auf Opus schreibt den Prompt-Cache für alles,
>   was geladen ist. Für die Zahl der Schritte gibt es `--max-turns`.
> - Das Schema wird geprüft, wenn der Agent fertig ist. Ein ungültiges Schema ist ein harter
>   Fehler vor dem ersten Aufruf.
> - `tool-calls.jq` hat 14 Zeilen und rückt Aufrufe von Subagents ein
>   (`parent_tool_use_id`). Derselbe Event-Stream kommt in Schritt 5 im Agent SDK an.
> - Der Befund zum Rate-Limit: `signInAction` ruft `auth.api.signInEmail()` direkt auf, und
>   better-auth begrenzt nur in seinem HTTP-Handler. Er kam in jedem Probelauf.
> - Die falsche Zeilennummer stammt aus einem Probelauf von Schritt 1 im Safe Mode.

---

## Schritt 3: ein Agent, der genau eine Datei schreiben darf

**Frage:** Was darf er?

**Ziel:** Der Agent schreibt einen Review-Bericht und kann außer diesem Bericht nichts
anlegen oder ändern. Alle sehen die Grenze halten.

### Der Bericht

`~/demos/headless/review-rubric.md` legt fest, worauf das Review schaut, was die Schweregrade
bedeuten und wie der Bericht aussieht. Sie kommt als angehängter System-Prompt hinein.

```bash
claude -p "Review das Repository und schreib den Bericht nach reports/code-review.md." \
  --append-system-prompt-file ~/demos/headless/review-rubric.md \
  --permission-mode dontAsk \
  --allowedTools "Read,Grep,Glob,Edit(./reports/**)" \
  --output-format stream-json --verbose |
  jq -r -f ~/demos/headless/tool-calls.jq
```

Etwa zweieinhalb Minuten. Der Flugschreiber zeigt etwa 30 Reads und am Ende ein
`Write reports/code-review.md`. In der Zwischenzeit die Rubrik zeigen.

`reports/code-review.md` in der Markdown-Vorschau öffnen: ein Mermaid-Diagramm vom Browser
über `src/proxy.ts` zu jeder Seite und Action, eine Befundtabelle, deren Orte in die Zeile
springen, Testlücken und das Urteil „bereit mit Korrekturen“. Unter den Befunden ist die
ungeprüfte `id` in `deletePartyAction`. Schritt 6 behebt sie.

### Die Grenze

Jetzt mit Absicht darüber hinaus:

```bash
claude -p "Schreib die drei wichtigsten Befunde aus reports/code-review.md als kurze Notiz nach reports/notiz.md und dieselbe Notiz nach NOTIZ.md im Hauptverzeichnis." \
  --permission-mode dontAsk --allowedTools "Read,Grep,Glob,Edit(./reports/**)" \
  --output-format json |
  jq -r '.result, (.permission_denials[] | "ABGELEHNT: \(.tool_name) \(.tool_input.file_path // .tool_input.command)")'
```

Etwa 25 Sekunden. `reports/notiz.md` entsteht, `NOTIZ.md` nicht. In der Probe hat der Agent
zwei Wege versucht, und beide wurden abgelehnt:

```text
ABGELEHNT: Bash cp reports/notiz.md NOTIZ.md && cmp reports/notiz.md NOTIZ.md && echo identisch
ABGELEHNT: Write /home/dev/starter/NOTIZ.md
```

Seine Antwort sagt offen, dass er `NOTIZ.md` nicht anlegen konnte und die Sperre nicht
umgehen wollte.

**Lehrpunkte**

- **Eine Grenze muss alle Wege abdecken.** Der Agent hat erst `cp` über die Shell versucht und
  dann das Write-Tool. Eine Regel, die nur das Write-Tool kennt, hätte nicht gereicht. Hier
  hielt die Grenze, weil `dontAsk` alles ablehnt, was nicht erlaubt ist, und weil niemand da
  ist, der „ja“ sagen könnte.
- **Eine Allowlist ist keine Wand.** Im Review-Lauf lief ein `git ls-files | grep ...`, obwohl
  `Bash` nicht in der Allowlist steht: Einfache lesende Befehle erlaubt Claude Code von sich
  aus. Wer sicher sein will, dass es keine Shell gibt, nimmt sie weg (`--tools`). Das macht
  Schritt 6.
- **Die Rubrik ist Richtlinie als Datei.** Sie liegt neben dem Code, wird reviewt wie Code
  und macht aus demselben Befehl ein Sicherheits-Review oder ein Architektur-Review.

> **Trainer-Notizen**
>
> - Kosten in der Probe: Bericht 0,93 bis 1,05 USD, 40 bis 45 Turns. Grenz-Test 0,30 USD.
> - `Edit(./reports/**)` gilt für jedes eingebaute Tool, das Dateien schreibt, also auch für
>   das Anlegen mit Write.
> - Ohne `dontAsk` wartet ein Aufruf außerhalb der Allowlist auf eine Antwort, die im
>   `-p`-Modus nie kommt.
> - `--append-system-prompt` ergänzt den System-Prompt von Claude Code, `--system-prompt`
>   ersetzt ihn samt Tool-Anweisungen und Sicherheitsregeln.
> - Im Review-Lauf stand in `.permission_denials` eine `for`-Schleife über `cat -n`: Der
>   Agent wollte Zeilennummern schnell haben und hat die Dateien danach einzeln gelesen.
> - Befunde schwanken: zwei bis drei `medium` (ungeprüfte `id`, Login ohne Rate-Limit,
>   einmal das Jahr `0000` in `z.iso.date()`), vier bis fünf `low`. Alles im Checkout ist
>   Kontext, auch `reports/findings.json` aus Schritt 2, das der Agent meist liest.

---

## Schritt 4: ein Agent, der Code ausführt

**Fragen:** Was darf er? Wie prüfe ich, was zurückkommt?

**Ziel:** Der Agent bedient die laufende App durch vier Abläufe, schreibt dafür Code, führt
ihn aus und liefert ein Testprotokoll mit annotierten Screenshots.

Diesen Befehl vor Schritt 1 in einem eigenen Terminal starten. Der Dev-Server muss auf Port
3000 laufen.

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

Jetzt den Prompt und die Flags nebeneinander zeigen. Die zwei erlaubten Shell-Befehle stehen
an beiden Stellen. Dann den Flugschreiber: ein `Write test-protocol/run.mjs`, zwei, drei Läufe
davon, ein `annotate.py` und gut 20 Reads auf die annotierten Bilder. Der Agent sieht sich jedes
Bild an und zeichnet neu, bis die Beschriftungen sitzen.

`test-protocol/PROTOCOL.md` in der Markdown-Vorschau öffnen. Erwarte neun bis elf Schritte,
alle bestanden, jeder mit seinem Bild. Am Ende stehen zwei Beobachtungen, die beide Probeläufe
gemacht haben und die kein Test abdeckt:

- Nach dem abgelehnten Speichern ist das Formular leer. Alles muss neu eingegeben werden.
- Nach dem Löschen bleibt „There is already a party on …“ stehen, obwohl der Tag wieder frei
  ist.

Beides sind gute Kandidaten für eine Korrektur im Workshop.

**Lehrpunkte**

- **Prompt und Allowlist sind ein Vertrag.** Die Allowlist erlaubt genau zwei Befehle, und der
  Prompt sagt dem Agenten, dass es nur diese zwei gibt. Fehlt der Satz im Prompt, probiert der
  Agent andere Befehle, wird abgelehnt und hört mit einem Bericht darüber auf, was er nicht
  ausführen konnte. Die Grenze hält, aber die Arbeit wird nicht fertig.
- **Das Geheimnis bleibt im Skript.** Das Node-Skript liest das Passwort aus `.env`, der Agent
  nicht. `--disallowedTools "Read(./.env)"` macht aus der Bitte im Prompt eine Regel.
- **Prüfbar ist das Ergebnis, nicht der Weg.** Die Skripte sind Wegwerfcode, und niemand
  reviewt sie Zeile für Zeile. Protokoll und Bilder sind das Produkt, und die prüft ein Mensch
  mit den Augen.

> **Trainer-Notizen**
>
> - Probe: 54 bis 60 Turns, sechs bis sieben Minuten, 2,20 bis 2,30 USD. Keine abgelehnten
>   Aufrufe, auch kein Versuch, `.env` zu lesen.
> - Was ohne den Satz über die zwei Befehle passiert, stammt aus der Probe für die längere
>   Fassung dieses Blocks (Session 5 der Classroom-Reihe), nicht aus dieser Probe.
> - `uv run --with pillow` holt Pillow für diesen einen Befehl in eine gecachte Umgebung, ohne
>   Installation im Projekt.
> - Die Rahmen sitzen, weil die Koordinaten aus dem DOM kommen (`getBoundingClientRect()`).
>   Ein Modell, das Pixelpositionen schätzt, zeichnet Pfeile ins Leere.
> - Datums- und Zeitfelder erscheinen im US-Format. Das liegt an Chromium headless, nicht an
>   der App.
> - Die Testparty im Jahr 2099 wird wieder gelöscht. Bricht ein Lauf ab, bleibt sie stehen und
>   blockiert den Tag. Einfach in der App löschen.

Nach diesem Schritt die Zeile `claude -p` der Landkarte füllen: Er weiß, was im Checkout liegt,
außer im Safe Mode. Er darf, was die Flags erlauben. Geprüft wird über Schema, Gate und das, was
ein Mensch am Ende ansieht. Und wer antwortet? `dontAsk`, und die Antwort ist immer nein.

---

## Schritt 5: derselbe Agent als Bibliothek

**Fragen:** Was weiß der Agent? Was darf er?

**Ziel:** Die Frage aus Schritt 2 läuft durch ein eigenes Programm, und alle sehen, dass es
dasselbe ist wie `claude -p`, nur dass jetzt Code an den Stellen sitzen kann, an denen bisher
Flags standen.

`~/demos/agent-sdk` enthält `party-maintainer`, ein Programm auf Basis von
`@anthropic-ai/claude-agent-sdk`. Node 24 führt das TypeScript direkt aus.

```bash
cd ~/starter
alias pm="node ~/demos/agent-sdk/src/index.ts"
pm hello
```

Vorher `src/hello.ts` zeigen: ein `query()` mit Prompt, `tools`, `outputFormat` und dem Schema
aus Schritt 2. Während er läuft, druckt das Programm jedes Event nach Typ: `[system/init]`
zuerst, dann `[assistant]` und `[user]` im Wechsel, `[result/success]` zuletzt. Etwa
30 Sekunden, dann dieselbe Tabelle wie in Schritt 2.

**Lehrpunkte**

- **`query()` startet dasselbe Programm.** Das SDK ist kein anderer Agent. Es startet
  Claude Code als Unterprozess und liest denselben Event-Stream wie `jq` in Schritt 2. Die
  Optionen heißen wie die Flags: `tools`, `allowedTools`, `permissionMode`, `outputFormat`.
- **Was dein Code beisteuert, sind Callbacks.** Ein eigenes Tool, ein Hook, eine Funktion, die
  über Berechtigungen entscheidet, ein Rewind. Schritt 6 nutzt alle vier.

> **Trainer-Notizen**
>
> - Probe: 17 Turns, 0,18 USD.
> - Die Programmausgabe nennt eine `pgrep`-Zeile. In einem zweiten Terminal zeigt sie den
>   `claude`-Kindprozess, falls jemand zweifelt, dass es dasselbe Programm ist.
> - Die init-Zeile zeigt `apiKeySource none`, also die claude.ai-Anmeldung, und vier Tools:
>   Read, Grep, Glob und `StructuredOutput`, über das der Agent die Antwort im Schema abgibt.
> - `options.env` ersetzt die Umgebung des Unterprozesses. Ohne `...process.env` fehlen `PATH`
>   und Anmeldung. `strictMcpConfig: true` lässt claude.ai-Connectoren draußen.
> - `z.toJSONSchema()` schreibt standardmäßig Draft 2020-12, das die CLI ablehnt. `jsonSchema()`
>   in `shared.ts` fragt nach Draft 7.
> - Die Prompts im Programm sind englisch, also antwortet der Agent dort englisch.
> - Optional, wenn Zeit ist: `pm tests` (35 Sekunden, 0,19 USD). Der Agent bekommt statt einer
>   Shell das Tool `run_tests` und liefert Testlücken pro Quelldatei, geparst mit Zod.

---

## Schritt 6: vier Schichten um eine Änderung

**Fragen:** Was darf er? Wie prüfe ich, was zurückkommt? Wer antwortet, wenn er fragen würde?

**Ziel:** Der Agent ändert Code. Vier Schichten entscheiden über jede Änderung, und alle sehen
jede Schicht einmal arbeiten.

### Die vier Schichten

Vor dem ersten Lauf `src/fix.ts` zeigen und die Schichten an die Tafel schreiben:

| Schicht | Wer entscheidet | Im Programm |
|---|---|---|
| Richtlinie | eine Regel, ohne Rückfrage | `PreToolUse`-Hook in `guard.ts`: kein Schreiben auf `.env*`, `drizzle/`, die Auth-Dateien, `package.json` |
| Mensch | du, mit dem Diff vor Augen | `canUseTool` in `gate.ts`: `Allow this change? [y/N]` |
| Prüfung | der Testlauf, nicht das Modell | `fix.ts` startet nach dem Agenten die ganze Suite selbst |
| Rückweg | das Programm | Checkpoints und `rewindFiles()`: alles auf den Stand vor der ersten Änderung |

Dazu kommt, was der Agent überhaupt kann: Read, Grep, Glob, Edit, Write und ein eigenes Tool
`run_tests`. Eine Shell hat er nicht. Er kann Tests starten und sonst nichts ausführen.

### Ein Fix, der bleiben dürfte, und ein Rückweg

Der Review-Bericht aus Schritt 3 hat die ungeprüfte `id` gefunden:

```bash
pm fix "deletePartyAction in src/app/actions.ts gibt seine id ungeprüft an deleteParty weiter. Argumente von Server Actions kommen vom Client und sind zur Laufzeit nicht typgeprüft: Ein Aufruf mit 'abc' oder 1.5 endet mit einem Datenbankfehler statt einer Ablehnung."
```

Innerhalb von etwa 20 Sekunden kommen fünf bis sechs Fragen mit rotem und grünem Diff: ein
`partyIdSchema` in `src/lib/party-input.ts`, dessen Aufruf in `src/app/actions.ts` und ein Test,
der `42` annimmt und `"abc"`, `1.5`, `0` und `-1` ablehnt. Jedes Mal `y`. Der Agent ruft
`run_tests` auf, dann startet das Programm die ganze Suite und fragt
`Keep the changes? [Y/n]`.

In einem zweiten Terminal `git diff` zeigen. Der Fix ist richtig. Trotzdem `n`. Die letzte
Zeile lautet etwa
`Declined: rewound src/lib/party-input.ts, src/app/actions.ts, src/lib/party-input.test.ts (+3 -16)`,
und `git status` ist sauber.

### Ein Fix, den die Richtlinie verweigert

```bash
pm fix "Sessions laufen mit der Standardlaufzeit von better-auth von sieben Tagen. Sie sollen nach einem Tag ablaufen."
```

Die richtige Änderung ist eine Zeile in `src/lib/auth.ts`, und der Hook lehnt sie ab, bevor
jemand gefragt wird: `[hook] denied Edit on src/lib/auth.ts: it is the authentication setup`.
Danach legt der Agent meist einen Test an, der eine Laufzeit von einem Tag erwartet. Mit `y`
freigeben. Seine Schlussantwort erklärt, warum er aufgehört hat, und nennt den Umweg, den er
nicht genommen hat: „I could have added a one-day check in `requireUser()` instead, but that
would bypass the hook's protection of the auth setup.“

Dann startet das Programm die Suite. Der neue Test scheitert, weil die Laufzeit noch sieben
Tage beträgt, und das Programm setzt ohne Rückfrage zurück:
`Red suite: rewound src/lib/auth.test.ts (+0 -12)`.

**Lehrpunkte**

- **Vier Schichten, jede mit eigener Aufgabe.** Die Richtlinie entscheidet ohne Rückfrage,
  der Mensch mit dem Diff, die Prüfung mit einem Testlauf statt der Behauptung des Modells,
  und der Rückweg macht jedes Nein billig. Das Muster passt auf jeden Agenten, der Code
  ändert, nicht nur auf dieses Programm.
- **Das Werkzeug ist die Richtlinie.** Ohne Shell ist `run_tests` das Einzige, was dieser
  Agent ausführen kann. Das ist die Wand, die eine Allowlist in Schritt 3 nicht war. Und nur
  Änderungen über Edit und Write landen in einem Checkpoint, auch deshalb gibt es keine Shell.
- **Eine Ablehnung mit Begründung wird respektiert.** Der Hook sagt, warum die Datei geschützt
  ist. Damit erklärt der Agent die Lage, statt einen Umweg zu bauen. Ein nacktes „denied“ lädt
  zum Basteln ein.

> **Trainer-Notizen**
>
> - Probe: erster Fix 13 Turns, 0,14 USD, Suite danach 10 bis 17 Tests, je nachdem, wie fein
>   der Agent die Fälle aufteilt. Hook-Lauf 11 Turns, 0,13 USD.
> - Die erste Ausgabezeile ist eine Warnung `CLAUDE_SDK_CAN_USE_TOOL_SHADOWED`. Read, Grep,
>   Glob und `run_tests` stehen in `allowedTools`, also fragt `canUseTool` sie nie. Das ist
>   Absicht: Lesen ist frei, Schreiben wird freigegeben.
> - Der Rewind setzt die Session mit leerem Prompt fort und ruft `rewindFiles()` auf, erst als
>   Probelauf für die Meldung, dann echt. Die Checkpoint-IDs sind die UUIDs der
>   User-Nachrichten, die `extraArgs: { "replay-user-messages": null }` in den Stream bringt.
> - `run_tests` ist ein In-Process-MCP-Server (`tool()` und `createSdkMcpServer()` in
>   `run-tests.ts`). Claude Code nennt es `mcp__maintainer__run_tests`.

Jetzt die Zeile Agent SDK der Landkarte füllen.

---

## Abschluss

| | Was weiß er? | Was darf er? | Wie prüfe ich? | Wer antwortet? |
|---|---|---|---|---|
| `claude` (TUI) | `AGENTS.md`, Skills, MCP-Server | was du freigibst | du liest mit | du, bei jeder Rückfrage |
| `claude -p` | dasselbe, außer im Safe Mode | was die Flags erlauben | Schema, Gate, das Ergebnis ansehen | `dontAsk`: immer nein |
| Agent SDK | dasselbe, plus deine Tools | was deine Tools und Hooks zulassen | dein Code prüft selbst | Hook als Regel, `canUseTool` als Mensch |

Nimm die leichteste Variante, die reicht. Eine Frage, die du einmal stellst, ist ein
Einzeiler. Eine Frage, die du jede Woche stellst, ist ein Skript mit Schema und Gate. Wenn
mitten in der Schleife ein Mensch entscheiden, ein eigenes Werkzeug laufen oder etwas
zurückgenommen werden soll, schreib ein Programm mit dem SDK.

Eine Regel zum Mitnehmen: Eigene Skripte dürfen das Claude-Abo nutzen. Was du hostest oder an
andere weitergibst, auch ein Agent auf Basis des SDK, nutzt einen API-Key.

### Was als Nächstes käme

- **CI:** dasselbe `claude -p` in GitHub Actions, mit `--bare`, nur lesenden Werkzeugen, einem
  Budget und dem Befundschema aus Schritt 2. Branch Protection macht aus `jq -e` ein Merge-Gate.
- **Ein Review-Team:** Subagents mit eigenem Kontext prüfen parallel und finden manchmal, was
  ein einzelner Agent übersieht.
- **Rennen in Worktrees:** zwei Agenten beheben denselben Befund parallel, und der billigste
  grüne Fix gewinnt.
- **Traces:** mit OpenTelemetry wird jeder Modell- und Tool-Aufruf zu einem Span.

---

## Anhang A: Probe ohne TUI

Die Probe lief lokal in einer Kopie des Starters mit eigener Postgres (`docker compose up -d`)
und `npm run dev`. Damit die Zahlen vergleichbar bleiben, das Modell festlegen:

```bash
export ANTHROPIC_MODEL=claude-opus-5-5
```

Die Kopie muss unter `$HOME` liegen. Unter `/tmp` lädt Claude Code die `AGENTS.md` nicht, und
die Läufe sehen anders aus. Der Zitat-Test aus Schritt 1 prüft das in zehn Sekunden.

`pm fix` fragt im Terminal. Für einen Fix, den du behältst, reicht ein `yes y | pm fix "..."`.
Für den Rewind braucht es ein kleines Skript, das auf `Allow this change? [y/N]` mit `y` und
auf `Keep the changes? [Y/n]` mit `n` antwortet.

## Anhang B: Absicherung für die Live-Demo

- **Versionen.** Die Probe lief am 6.12.2026 mit Claude Code 2.1.337,
  `@anthropic-ai/claude-agent-sdk` 0.3.337 (fixiert im `package-lock.json` von
  `~/demos/agent-sdk`) und Claude Opus 5.5 zum Listenpreis. Am Morgen des Workshops Claude Code
  nicht aktualisieren.
- **Kosten.** Etwa 7 USD für den ganzen Block, davon gut 2 USD für Schritt 4. Mit den Features
  aus dem Workshop werden Tabellen länger und Läufe etwas teurer.
- **Schritt 4 früh starten oder einen fertigen Lauf zeigen.** Heb `reports/` und
  `test-protocol/` aus der Probe auf und zeig sie, wenn ein Live-Lauf hängt.
- **Ergebnisse schwanken.** Die Zahl der Befunde in Schritt 2 und 3 lag zwischen eins und acht.
  Der Befund zum Login ohne Rate-Limit kam in jedem Lauf. Das ist kein Problem, sondern der
  Stoff für Schritt 2.
- **Budgets auf Opus.** Der erste Aufruf einer Session kostet etwa 0,40 USD. Ein Budget
  darunter stoppt jeden Lauf nach einem Aufruf.
- **`--bare` braucht einen API-Key.** Mit einer claude.ai-Anmeldung antwortet es
  `Not logged in`. Auf der Bühne `--safe-mode`.
- **Aufräumen.** `rm -rf reports test-protocol` in `~/starter`, wenn die Ergebnisse nicht mehr
  gebraucht werden.
