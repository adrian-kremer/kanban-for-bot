# Build aus Quellcode (reproduzierbar)

Gepinnter Stand: `Brekit/kanban-for-bot` `v0.3.1`, Commit
`e5ae1278ad55b01e041e48b67609e33874aae820` (Fork: `adrian-kremer/kanban-for-bot`).

Die beiden ausgelieferten Dateien `editor/board.html` und `server/board-server.cjs` werden
aus `ui/`, `src/core/` und `src/server/` gebaut. Sie sind im Repo eingecheckt und müssen aus
dem Quellcode reproduzierbar sein. Die Abhängigkeiten sind über `packageManager`
(`pnpm@10.28.0`), exakte Versionen in `package.json` und `pnpm-lock.yaml` (Lockfile-Version
9.0 mit Integritäts-Hashes) gepinnt; der Build selbst nutzt nur feste Dev-Abhängigkeiten
(insbesondere `esbuild@0.25.12`) und die Repo-Dateien.

## Voraussetzungen

- Git, Bash, curl
- Node.js 22 (getestet mit `v22.22.1`)
- pnpm 10.28.0 (über Corepack: `corepack enable pnpm`, alternativ `corepack pnpm …`;
  die `packageManager`-Angabe pinnt die Version)
- Optional für `orca plugin validate/inspect`: die `orca`-CLI (>= 1.4.274). Für den Build
  selbst nicht nötig.

## Schnellweg

```bash
git clone https://github.com/adrian-kremer/kanban-for-bot.git kanban-for-bot-build
cd kanban-for-bot-build
git checkout e5ae1278ad55b01e041e48b67609e33874aae820   # oder Branch mit diesen Doku-Änderungen
bash scripts/build-reproducible.sh
```

Das Skript `scripts/build-reproducible.sh` macht:

1. `pnpm install --frozen-lockfile`
2. fehlende `.orca/types` über `scripts/host-types.sh` holen (gepinnter Orca-Tag `v1.4.274`)
3. `pnpm run build` (führt `node scripts/build-editor.mjs` aus)
4. `git diff --exit-code` gegen `editor/board.html` und `server/board-server.cjs`; bricht mit
   Fehler ab, wenn der Build von den eingecheckten Dateien abweicht
5. gibt die SHA-256-Summen der beiden Artefakte aus

## Manuelle Schritte

```bash
pnpm install --frozen-lockfile
bash scripts/host-types.sh          # oder auf einer Orca-Desktop-Maschine: orca plugin types .
pnpm check                          # build + typecheck + lint + test
pnpm build
git diff --exit-code -- editor/board.html server/board-server.cjs
sha256sum editor/board.html server/board-server.cjs
```

`scripts/host-types.sh` lädt die Typdefinitionen von
`raw.githubusercontent.com/stablyai/orca/v1.4.274/resources/plugins` (Tag gepinnt, aber ohne
Checksummen). Sie werden nur für `tsc` und die Tests gebraucht; `pnpm run build` liest sie
nicht. Falls eine Orca-Desktop-Installation vorhanden ist, kann stattdessen
`orca plugin types .` die passenden Typen schreiben.

## Erwartete Artefakte am gepinnten Stand `e5ae127`

| Datei                     | Größe         | SHA-256                                                            |
| ------------------------- | ------------- | ------------------------------------------------------------------ |
| `editor/board.html`       | 97.544 Bytes  | `9ac971bb343f5de131328b224f44881f0481f020b1dc49ae3fd10f9028c51697` |
| `server/board-server.cjs` | 149.008 Bytes | `3f4a51232607a8b07fbb4cf76a6fb15d68cf71117aa0956b67e2281ea46e5d07` |

Der Build ist reproduzierbar: In der Sandbox (Linux x64, Node `v22.22.1`, pnpm `10.28.0`)
wurden die Dateien neu gebaut und waren byte-identisch zu den eingecheckten Dateien
(`git diff` leer; gleiche SHA-256). `editor/board.html` und `server/board-server.cjs` sind
nicht minifiziert und lesbar; das Build-Skript `scripts/build-editor.mjs` ist deterministisch
(esbuild-Bundle, feste Geist-Schrift als Data-URL, keine Zeitstempel/Zufallswerte).

## Tests (Sandbox-Lauf 2026-12-19)

- `pnpm check`: TypeScript, ESLint und Build erfolgreich.
- Vitest: **61 Tests, alle bestanden** – mit einer Einschränkung:
  - Standardlauf in der Sandbox: 60/61, fehlgeschlagen ist
    `test/web.test.ts > the button, to a server with nothing installed > opens nothing when orca on the server does not answer`.
    Ursache: Der Test setzt einen kaputten Fake-`orca` an den Anfang von `PATH`, erwartet aber,
    dass gar kein funktionierendes `orca` gefunden wird. In der Sandbox liegt zusätzlich ein
    funktionierendes `orca` unter `/home/agent/.orca/cli/bin` im `PATH`, auf das der Code
    absichtlich zurückfällt (`src/worker/cli.ts:44-69`). Das ist eine Test-Isolationslücke,
    kein Produktfehler.
  - Mit einem `PATH` ohne das zweite `orca` laufen alle 61 Tests durch:
    ```bash
    PATH=/home/agent/.local/bin:/usr/local/share/npm-global/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
      pnpm run test
    ```
    (Allgemein: Orca-CLI-Verzeichnis aus `PATH` entfernen, `node` und Shell-Werkzeuge müssen
    verfügbar bleiben.)
- `orca plugin validate . --json` auf einem sauberen Klon ohne `node_modules`: gültig;
  `pluginKey: local.kanban-for-bot`, `needsApproval: true`, Version `0.3.1`.
- `orca plugin inspect . --json` auf dem sauberen Klon von `e5ae127`:
  `contentHash = 86bfa786153248c73e80eda5597739148d3cf8e131a495bd580e6a2f90fd2e3e`,
  77 Dateien, 3.079.672 Bytes. (Ein Klon mit `node_modules` wird abgelehnt, weil pnpm
  Symlinks anlegt; für Validierung/Installation immer einen sauberen Klon verwenden.)
- `orca plugin check . --json` konnte in der Worker-Sandbox nicht laufen: die CLI erwartet
  `/home/agent/resources/plugins/declarative/orca-test-hooks.mjs`, das in dieser Runtime fehlt.
  Auf einer vollständigen Orca-Installation nachholen.

## Smoke-Test des gebauten Board-Servers

Der gebaute `server/board-server.cjs` (aus `e5ae127`) wurde in einem temporären Datenordner
mit echtem lokalem `orca` gestartet (`node …/board-server.cjs ensure <base64 request>`,
Aktion `serve`, Port 47889):

- `ensure` antwortete `ok`, `started: true`, Server gebunden; Schlüssel per RSA-OAEP
  versiegelt zurückgegeben.
- `GET /api/bots` mit Bearer-Schlüssel: `200` mit den echten Bots der lokalen Orca-Instanz.
- `GET /api/board?bot=<Robert>&range=today`: `200`, Board mit 1 Task, 1 Chat, 0 Warnungen.
- `GET /api/board?bot=<Robert>&range=week&demo=1`: `200`, 12 Demo-Tasks.
- `ensure` mit Aktion `stop`: `ok: true`; danach war der Port geschlossen (Verbindung
  abgelehnt). Temporärer Ordner wurde danach gelöscht.
- Es wurden keine Bots/Items verändert; der Server nutzt ausschließlich lesende
  `orca`-Kommandos.

Die vollständige Installations- und Ladeprüfung in einer Orca-Desktop-App ist in der
Worker-Sandbox nicht möglich (siehe `INSTALL.md`, „Offene Punkte“).
