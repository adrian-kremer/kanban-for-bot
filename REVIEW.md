# Code-Review Kanban for Bot (Fork)

Stand: 2026-12-19
Geprüfter Stand: `Brekit/kanban-for-bot`, Tag `v0.3.1`, Commit
`e5ae1278ad55b01e041e48b67609e33874aae820`
Ursprüngliches Upstream: `guilatrova/bot-kanban-board`, Basis `v0.15.3`, Commit
`02481d69e6072f0f4ff9bcefa54df7d5f2676418`
Fork: `adrian-kremer/kanban-for-bot` (dieser Stand ist der Fork-`main` vor den Doku-Änderungen)

## Ergebnis

**Der gepinnte Stand ist vertrauenswürdig; ein kompletter Nachbau ist nicht nötig.**
Es wurden keine Telemetrie, keine versteckten Netzwerkverbindungen zu Dritten, keine
Schreibzugriffe auf Orca-Konfiguration/Datenbank, Hooks, Shell-Profile oder Autostart-Dateien
und keine mutierenden `orca bot item …`-Aufrufe gefunden. Die eingriffsreichsten Stellen sind
dokumentiert und entsprechen dem Manifest und der README des Forks:

- Der Worker läuft als `trusted-worker` mit Benutzerrechten (`orca-plugin.json:52`).
- Für die Web-Board-Funktion startet er auf dem Rechner des Bots einen Hintergrund-Server,
  der auf `0.0.0.0` lauscht (Standardport 47615, nächster freier Port), ohne TLS, aber mit
  Zugriffsschlüssel, Host-/Origin-Prüfung, Privatadressen-Filter (außer `webPublic=true`) und
  ausschließlich lesenden `GET`/`HEAD`-Endpunkten.
- Auf einem gepaarten Server tippt er kurzlebige Setup-Kommandos in ein Terminal in Orca
  (`orca terminal create/read/close`), um denselben Server dort zu installieren und zu starten.
- Er schreibt `Tasks.botboard` (nur wenn nicht vorhanden) im Bot-Home und seinen eigenen
  Ordner `~/.orca/kanban-for-bot/` (Schlüssel, Konfiguration, Zustand, Log, Server-Bundle).
- Kein Auto-Update: Das Plugin enthält keinen Update-Mechanismus; Aktualisierung passiert nur
  bewusst über Orca (`orca plugin update`) bzw. Neuinstallation aus dem lokalen Klon.

Restrisiko: Die Vertrauensgrenze ist wie bei jedem `trusted-worker` der Benutzeraccount
selbst. Wer den Code oder die Plugin-Einstellungen ändern kann, kann Code als dieser Benutzer
ausführen. Empfehlung für den Betrieb: `webPublic` aus lassen, nur in vertrauenswürdigem
Netz/Tailscale nutzen, Board bei Nichtgebrauch stoppen, Schlüssel bei Verdacht löschen.

## Vorgehen

- Manifest, Build-Skripte, `src/`, `ui/` und die eingecheckten Bundles `editor/board.html` und
  `server/board-server.cjs` gelesen.
- Diff gegen das ursprüngliche Upstream `guilatrova/bot-kanban-board@02481d6` geprüft
  (`git diff 02481d6..e5ae127`).
- Build aus Quellcode mit `pnpm-lock.yaml` (`--frozen-lockfile`, pnpm 10.28.0) wiederholt:
  beide Bundles sind byte-identisch zu den eingecheckten Dateien (siehe `BUILD.md`).
- Automatisierte Tests (61) und ein Smoke-Test des gebauten `server/board-server.cjs` gegen
  die lokale Orca-Instanz durchgeführt (siehe `BUILD.md`).
- Kein dynamisches Netzwerk-Mitscheiden und kein Laden des Plugins in einer Orca-Desktop-App
  möglich (Worker-Runtime ohne Plugin-Service); diese Grenze ist in `INSTALL.md` beschrieben.

## Manifest und Rechte

- `execution: "trusted-worker"`, `main: "src/worker/index.ts"` (`orca-plugin.json:52-54`).
- Angeforderte Fähigkeiten (`orca-plugin.json:169-188`): `notifications:show`,
  `storage:own`, `settings:own`, `workspace:read`, `workspace:write`, `agent:read`.
  Das ist dieselbe Rechteklasse wie beim Original; hinzugekommen sind keine zusätzlichen
  Fähigkeiten, aber 0.3.x nutzt `workspace:write`/Terminal-Setup und startet einen Server
  (in README und CHANGELOG ausdrücklich beschrieben, `README.md:83-96`, `CHANGELOG.md:17-31`).
- Einstellungen (`orca-plugin.json:112-167`): Demo, Default-Bot, `orcaPath`, `webPort`,
  `webPublic`, Refresh-Intervalle. `orcaPath` kann den auszuführenden `orca`-Pfad setzen;
  das ist eine bewusste Owner-Einstellung, kein von außen steuerbarer Wert.
- Kein Update-Feld im Manifest; das Schema hat kein `autoUpdate`.

## Netzwerkzugriffe

### Laufzeit (ausgehend)

- Keine Aufrufe an Dritte, kein Telemetrie-/Analytics-Endpunkt, kein GitHub/`gh` mehr
  (im Original vorhanden, im Fork entfernt; siehe Abschnitt „Abweichungen“).
- Der Worker prüft nur den selbst gestarteten Board-Server per `fetch` an dessen
  Kandidaten-Adressen (`/ping` mit Nonce, HMAC-Beweis; `src/worker/web.ts:221-230`,
  Kandidaten aus Endpoint/Tailscale/privaten Adressen `src/worker/web.ts:255-264`,
  Tailscale-Bevorzugung `src/worker/web.ts:309-316`).
- Die Web-Seite spricht ausschließlich mit dem Ursprung, von dem sie geladen wurde
  (`/api/bots`, `/api/board`, Authorization-Header; `ui/web-shim.ts:27-44,81-90`).
- Der Board-Server selbst macht keine ausgehenden Netzwerkverbindungen; er ruft lokal die
  `orca`-CLI per `execFile` auf (`src/worker/cli.ts:117-133`, `src/server/data.ts:12-49`).
- Der Bot-Auswahldialog (Launcher) lauscht nur auf `127.0.0.1` und prüft Host-Header und
  Zufallstoken (`src/worker/launcher.ts:31-36,76-78,96-103`).
- Links werden über das OS geöffnet (`open`/`rundll32`/`xdg-open`, `src/worker/jump.ts:10-18`);
  Item-Links sind `orca://bot/<id>?botItem=<n>` (`src/core/board.ts:167-169`).

### Laufzeit (einkommend)

- Board-Server bindet an `0.0.0.0` (`src/server/serve.ts:75-90`) und schreibt Port/PID/Instanz
  nach `state.json` (`src/server/serve.ts:92`).
- Zugriffsschutz:
  - Schlüssel: 32 Zufallsbytes, Datei `0600` (`src/server/ensure.ts:112-113`); Vergleich im
    Authorization-Header timing-safe (`src/server/http.ts:70-75,122-124`).
  - Schlüssel liegt im URL-Fragment (`#k=…`), das Browser nicht an den Server senden
    (`ui/web-shim.ts:1-4,11-14`); Fehlermeldungen schneiden das Fragment ab
    (`src/worker/web-commands.ts:113-118`); Tests prüfen, dass er nicht in Logs/Kommandos steht.
  - Öffentliche Quell-IPs werden abgelehnt, solange `allowPublic` (Einstellung `webPublic`)
    nicht gesetzt ist (`src/server/http.ts:27-46,104-106`). `webPublic` ist standardmäßig
    `false` (`orca-plugin.json:145-150`).
  - Host-Header muss den Rechner/die erlaubten Hosts nennen (DNS-Rebinding-Schutz),
    Origin muss passen (`src/server/http.ts:57-65,107-109`).
  - Nur `GET` und `HEAD`; alles andere `405` (`src/server/http.ts:110-113`).
  - CSP `default-src 'none'`, `connect-src 'self'`, keine Frames (`src/server/http.ts:77-80`),
    `nosniff`, `no-referrer`, `no-store` (`src/server/http.ts:82-95`).
  - `/ping` liefert nur einen HMAC-Beweis, nie den Schlüssel (`src/server/http.ts:67-68,117-121`).
  - `/` (leere Seite) und `/ping` sind ohne Schlüssel erreichbar; `/` enthält keine Bot-Daten.
  - Es gibt keine schreibenden HTTP-Endpunkte; `/api/board?demo=1` liefert Demo-Daten.
- Klartext-HTTP: Der Schlüssel und die Aufgaben sind im Netz lesbar; das ist in README und
  CHANGELOG dokumentiert (`README.md:122-131`). Tailscale/vertrauenswürdiges LAN empfohlen.
- Launcher-Seite escaped HTML (`src/worker/launcher.ts:18-19`) und nutzt einen Token.

### Build-Zeit

- `scripts/host-types.sh:1-12` lädt die Orca-Typdefinitionen von
  `raw.githubusercontent.com/stablyai/orca/v1.4.274/...` (gepinnter Tag, aber ohne
  Checksummen-Prüfung). Das ist nur für `tsc`/Tests nötig, nicht für die ausgelieferten
  Bundles; `pnpm build` braucht diesen Download nicht. Als geringes Restrisiko dokumentiert.
- Keine npm-Install-Skripte nötig; `pnpm install --frozen-lockfile` nutzt die gepinnten
  Versionen und Integritäts-Hashes in `pnpm-lock.yaml` (Lockfile-Version 9.0).
  pnpm blockiert Build-Skripte standardmäßig; der Build funktioniert ohne Freigabe.

## Schreibzugriffe (Dateisystem, Orca, Prozesse)

- **`Tasks.botboard`** im Bot-Home (`~/.orca/bots/<bot>/`):
  - nur beim Öffnen des Tabs/Kanban-Buttons, nur wenn die Datei fehlt, mit `wx`
    (kein Überschreiben), Inhalt nur Bot-Name/-ID/Host/Hinweis (`src/worker/open-board.ts:62-74`,
    `src/core/boardfile.ts:19-35`).
  - auf dem gepaarten Server über denselben `ensure`-Pfad (`src/worker/web.ts:143-147,279-291`)
    und `writeFileSync(..., {flag:'wx'})` (`src/server/ensure.ts:74-81,98-99`).
- **`~/.orca/kanban-for-bot/`** (bzw. `kanban-for-bot` neben `bots/`):
  - Verzeichnis `0700` (`src/server/ensure.ts:102-103`); `key`, `config.json`, `state.json`,
    `server.log`, Lock-Verzeichnis (`src/server/serve.ts:26-32`); Dateien `0600` über
    `writeFileSync`/`writeJson`/`openSync` (`src/server/ensure.ts:112,140,123-130`,
    `src/server/serve.ts:41-44`).
  - `app/<version>/board-server.cjs` (`0600`, atomar über `.tmp` + `rename`,
    `src/worker/web.ts:173-179`; auf Remote über Terminal-Upload `src/worker/shell.ts:65-77`).
  - `stop` entfernt `state.json` und beendet den Server-PID nur, wenn `/ping` den Beweis mit
    Schlüssel und Instanz bestätigt (`src/server/ensure.ts:15-40,105-111,134-138`).
- **Keine** Schreibzugriffe auf Orca-Konfiguration, SQLite-Datenbanken, Hooks, Shell-RC,
  Cron/systemd/launchd oder Fremdprojekte gefunden (Grep auf `src/`, `ui/`, `scripts/`).
- Genutzte Orca-Host-APIs: `statusBar.update` (`src/worker/status.ts:65-71,83-91`,
  `src/worker/web-commands.ts:31-33`), `notifications.show` (`src/worker/index.ts:178-180`,
  `src/worker/web-commands.ts:149-151`), `workspace.readContext` (`src/worker/open-board.ts:107`),
  `workspace.open`/`editor.open` (`src/worker/open-board.ts:76,86`).
- Der Board-Server läuft als detachter Node-Prozess weiter, auch wenn die Plugin-Oberfläche
  geschlossen oder das Plugin deaktiviert wird (`src/server/ensure.ts:141-147`); stoppen über
  Command `kanban-for-bot.stop` oder manuell. README nennt das ausdrücklich.
- `ensure action=file` schreibt einen vom Aufrufer gelieferten Pfad mit `wx`
  (`src/server/ensure.ts:74-81,98-99`). Der Aufrufer ist das Plugin selbst; der Pfad wird aus
  Bot-Home + festem Dateinamen gebildet (`src/worker/web.ts:190-197,279-291`). Wer `ensure`
  als Benutzer aufrufen kann, hat ohnehin Benutzerrechte.

## Prozessausführung und CLI-Aufrufe

- `execFile` statt Shell für `orca` (`src/worker/cli.ts:3,8,117-133`); Pfadauflösung aus
  Einstellung oder üblichen Installationsordnern (`src/worker/find-orca.ts:9-23`,
  `src/worker/cli.ts:25-69`).
- Schutz: Läuft der Worker in einer Bot-Session (`ORCA_AGENT_SESSION_ID`,
  `ORCA_AGENT_SESSION_SPAWN_TOKEN`, `ORCA_BOT_TOOLS_TOKEN`), verweigert er die CLI-Nutzung
  (`src/worker/cli.ts:11,95-96`). Der Board-Server entfernt diese und weitere `ORCA_*`-Variablen
  aus seiner Umgebung (`src/server/ensure.ts:66-72,115`).
- Ausgeführte `orca`-Kommandos (alle lesend, außer Setup-Terminal):
  - `environment list`, `bot list` (`src/worker/discovery.ts:44,65`, `src/server/data.ts:19`);
  - `bot item list`, `bot chats`, `bot work list`, `worktree ps`,
    `orchestration worker-show/task-list/gate-list` (`src/worker/read-bot.ts:77-131`,
    `src/worker/status.ts:30-46`, `src/worker/open-board.ts:52,118`);
  - `workingOrca` prüft Kandidaten mit `bot list` (`src/worker/cli.ts:54`);
  - Setup auf gepaartem Server: `terminal create`, `terminal read`, `terminal close`
    (`src/worker/web.ts:96-141`).
  - **Keine** mutierenden Kommandos (`bot item set|comment|done|cancel`, `bot reply/post`,
    GitHub/`gh`, Merge).
- Setup-Kommandos im Terminal: `umask 077`, Datenordner und Request base64-kodiert, Bundle
  gzip+base64 in Chunks, Node-Kandidaten inkl. Orca-Runtime/App (`src/worker/shell.ts:12-13,
29-77`). Keine Interpolation ungeprüfter Nutzereingaben in die Shell-Zeile; die Antwort
  kommt zwischen Markern base64-kodiert zurück (`src/core/web.ts:56-67`), der Schlüssel wird
  mit RSA-OAEP versiegelt übertragen (`src/worker/web.ts:234-254`, `src/server/ensure.ts:83-87`).
- OS-Opener nutzt `execFile` mit Argumentliste (`src/worker/jump.ts:10-18`).

## Abweichungen zum Upstream `guilatrova/bot-kanban-board`

Basis: `02481d69e6072f0f4ff9bcefa54df7d5f2676418` (`v0.15.3`), Fork-Commits `eae7ca8`,
`905a9d6`, `e5ae127`. Diff: 52 Dateien neu, 75 gelöscht, 20 geändert, 2 umbenannt.

- **Entfernt:** GitHub-PR-/Merge-Funktionen, `gh`-CLI-Nutzung, GitHub-GraphQL, Merge-Queue,
  Bot-Nachrichten nach Merge, Avatare, Bells, gespeicherte Views, Multi-Bot-Board
  (u. a. `src/worker/sources/github.ts`, `src/core/merge.ts`, `src/worker/avatars.ts`,
  `editor/merge-*.ts`, `editor/merge-queue.ts`).
- **Neu:** Ein-Bot-Item-Board mit Orca-Statusspalten, Sub-Issues/Workern, Blocked-Marker,
  Web-Board-Server (`src/server/*`, `server/board-server.cjs`), Setup per Terminal auf
  gepaartem Server (`src/worker/web.ts`, `src/worker/shell.ts`), Paired-Server-Discovery
  (`src/worker/discovery.ts`), Orca-CLI-Suche (`src/worker/find-orca.ts`), eigenständige
  UI (`ui/*`), Build-Skript (`scripts/build-editor.mjs`), neue Tests.
- **Geändert:** `src/worker/cli.ts` auf lesenden `orca`-Runner mit Session-Schutz reduziert;
  `src/core/*` auf Items/Board zugeschnitten; `orca-plugin.json` mit neuem id/author/repository,
  Commands, Statusleiste, Web-Einstellungen, gleicher Capability-Satz; `LICENSE` um
  Fork-Copyright ergänzt; `README.md`/`CHANGELOG.md` neu.
- Keine Reste der GitHub-/Merge-/`gh`-Funktionalität in `src/`, `ui/`, `scripts/` oder den
  Bundles gefunden (Grep).
- Die eingecheckten Bundles wurden aus dem Quellcode neu gebaut und stimmen byte-identisch
  überein; keine versteckten Zusätze in `editor/board.html` oder `server/board-server.cjs`.

## Geprüfte Build-Artefakte

| Datei                     | SHA-256 (Commit `e5ae127`)                                         |
| ------------------------- | ------------------------------------------------------------------ |
| `editor/board.html`       | `9ac971bb343f5de131328b224f44881f0481f020b1dc49ae3fd10f9028c51697` |
| `server/board-server.cjs` | `3f4a51232607a8b07fbb4cf76a6fb15d68cf71117aa0956b67e2281ea46e5d07` |

Content-Hash des Plugin-Ordners am sauberen Klon von `e5ae127` (laut `orca plugin inspect`):
`86bfa786153248c73e80eda5597739148d3cf8e131a495bd580e6a2f90fd2e3e`.
(Doku-Änderungen auf einem Branch ändern den Content-Hash; beim Installieren daher den
Commit prüfen und den Approval-Fingerprint aus der Orca-Ausgabe verwenden.)

## Tests und Smoke-Test

- `pnpm check` (Build, TypeScript, ESLint, Vitest): 61 Tests, alle bestanden, sofern im
  `PATH` kein zweites funktionierendes `orca` liegt (Details und Ursache in `BUILD.md`).
- Smoke-Test des gebauten `server/board-server.cjs` gegen die lokale Orca-Instanz:
  `ensure serve` startet den Server, `/api/bots` liefert die echten Bots, `/api/board`
  liefert ein echtes Board (z. B. Robert), `demo=1` liefert die 12 Demo-Tasks, `ensure stop`
  beendet den Server und der Port ist zu. Kein Schreibzugriff auf Bots/Items.
- Nicht möglich in der Worker-Sandbox: Installation/Laden als Orca-Plugin (Runtime hat keinen
  Plugin-Service) und `orca plugin check` (fehlende Orca-Ressourcen). Siehe `INSTALL.md`.

## Hinweise für den Betrieb

- Installation nur aus einem **sauberen** lokalen Klon ohne `node_modules` (Orca lehnt
  Symlinks im Plugin-Ordner ab).
- `webPublic` aus lassen. Falls aktiv: nur mit Vertrauen im Netz und Bewusstsein, dass der
  Link als Passwort wirkt.
- Nach Gebrauch `Kanban for Bot: stop the web board` ausführen; Deinstallieren stoppt den
  Server nicht. Vollständige Entfernung: `~/.orca/kanban-for-bot/` löschen.
- Kein `orca plugin update --all` automatisch einplanen. Bei Git-Installation mit Commit-Pin
  bleibt `update` laut CLI-Hilfe auf dem Commit; bei Ordner-Installation wird nur der lokale
  Ordner neu kopiert. Updates nur bewusst nach erneutem Review des neuen Commits.
