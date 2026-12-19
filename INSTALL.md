# Installation aus lokalem Klon (gepinnt, ohne Drittanbieter-Update)

Gepinnter Stand: `Brekit/kanban-for-bot` `v0.3.1`, Commit
`e5ae1278ad55b01e041e48b67609e33874aae820`.
Fork: `adrian-kremer/kanban-for-bot` (`main` steht auf diesem Commit, bevor die Doku-Commits
gemergt werden).

Der Fork wird **nicht** aus dem Community-Katalog oder direkt von `Brekit/kanban-for-bot`
installiert, sondern aus einem sauberen lokalen Klon unter `adrian-kremer`. Dadurch bleibt
der ausgelieferte Code auf dem geprüften Commit; es gibt keinen automatischen Update-Pfad
zu Dritten.

## 1. Sauberen Klon anlegen (ohne `node_modules`)

Auf dem Rechner, auf dem die Orca-Desktop-App läuft (dort läuft der Plugin-Worker):

```bash
git clone https://github.com/adrian-kremer/kanban-for-bot.git kanban-for-bot-install
cd kanban-for-bot-install
git checkout e5ae1278ad55b01e041e48b67609e33874aae820
git rev-parse HEAD    # muss e5ae1278ad55b01e041e48b67609e33874aae820 ausgeben
sha256sum editor/board.html server/board-server.cjs
```

Erwartete SHA-256 (gepinnter Stand):

- `editor/board.html`: `9ac971bb343f5de131328b224f44881f0481f020b1dc49ae3fd10f9028c51697`
- `server/board-server.cjs`: `3f4a51232607a8b07fbb4cf76a6fb15d68cf71117aa0956b67e2281ea46e5d07`

**In diesem Installationsordner kein `pnpm install` ausführen.** Orca lehnt Plugin-Ordner mit
Symlinks ab, und `node_modules` enthält Symlinks. Für Build/Test einen separaten zweiten Klon
nutzen (siehe `BUILD.md`); die fertigen Bundles sind im Repo eingecheckt.

Der Ordner muss auf dem Rechner liegen, auf dem `orca plugin install` läuft (Orca-Host bzw.
Desktop-Rechner). Bei einem per Environment verbundenen Rechner den Pfad dort wählen.

## 2. Installieren und freigeben

In der Orca-Desktop-App oder in einem Terminal auf dem Orca-Host (nicht in der headless
Worker-Runtime – siehe „Offene Punkte“):

```bash
orca plugin install "$PWD" --json
```

Orca prüft das Plugin und antwortet bei Code-Plugins mit `approval_required` samt
Fingerprint und der Liste der angeforderten Rechte (u. a. `trusted-worker`,
`workspace:read`, `workspace:write`, `agent:read`, `notifications:show`,
`storage:own`, `settings:own`). Wenn Commit, Dateien und Rechte den Erwartungen entsprechen
(Review siehe `REVIEW.md`), mit dem ausgegebenen Fingerprint freigeben:

```bash
orca plugin install "$PWD" --approve <fingerprint> --json
```

Zum Prüfen vor der Installation ohne Schreiben:

```bash
orca plugin inspect "$PWD" --json   # valid, contentHash, capabilities, pluginKey local.kanban-for-bot
orca plugin validate "$PWD" --json
```

Der Fingerprint wird von Orca aus Plugin, Version, Dateien und Rechten gebildet und ist an
genau diesen Stand gebunden. Er wird nicht im Repo hinterlegt; bei Änderungen (z. B. einem
anderen Commit oder gemergten Doku-Commits) verlangt Orca eine neue Freigabe.

Alternativ per Git mit Commit-Pin (ebenfalls mit Freigabe):

```bash
orca plugin install adrian-kremer/kanban-for-bot@e5ae1278ad55b01e041e48b67609e33874aae820 --json
```

Laut `orca plugin help` bleiben Commit-Pins bei `orca plugin update` stehen. Ein Tag wie
`@v0.3.1` oder ein Branch kann bei einem ausdrücklichen Update weiterwandern; deshalb ist
der volle Commit-SHA die sicherste Variante. Die empfohlene Variante bleibt der lokale Klon.

Danach prüfen (auf der Desktop-Instanz):

```bash
orca plugin list --json
orca plugin logs local.kanban-for-bot
```

Erwartet: Plugin `local.kanban-for-bot` (bei Ordnerinstallation) mit Version `0.3.1`,
aktiviert; Statusleisten-Einträge **Needs you** und **Kanban**, Commands
`kanban-for-bot.web`, `kanban-for-bot.open`, `kanban-for-bot.tab`,
`kanban-for-bot.needs-you`, `kanban-for-bot.stop`.

## 3. Grundfunktion testen

In Orca (Desktop-App):

1. Einen Bot bzw. dessen Arbeitsbereich fokussieren und **Kanban** in der Statusleiste drücken
   (oder Command Palette → **Open Kanban for Bot**).
2. Beim ersten Mal installiert/startet der Worker auf dem Rechner des Bots den Web-Board-Server
   in `~/.orca/kanban-for-bot/` und öffnet die Seite im Browser; der Link enthält den
   Zugriffsschlüssel im Fragment. Alternativ **Open Kanban for Bot as a tab in Orca** legt
   `Tasks.botboard` im Bot-Home an und öffnet den Tab.
3. Prüfen: Board zeigt die Items des Bots, Spalten Needs you / In progress / Waiting / Planned /
   Closed, Demo-Ansicht ggf. über `examples/Demo.botboard` oder Einstellung **Demo data**.
4. Logs prüfen: `orca plugin logs local.kanban-for-bot` (dürfen keinen Zugriffsschlüssel
   enthalten).
5. Web-Board wieder beenden: Command Palette → **Kanban for Bot: stop the web board**.

Hinweis zur Architektur: Plugins laufen dort, wo die Orca-Desktop-App läuft, nicht in einem
headless `orca serve` (siehe `automation/README.md` in `personal-ops`). Der Web-Board-Server
läuft auf dem Rechner des Bots und bleibt bis zum Stopp oder Neustart aktiv; Deaktivieren oder
Deinstallieren des Plugins stoppt ihn nicht.

## 4. Kein Auto-Update von Drittanbietern

- Das Plugin selbst enthält **keinen** Update-Checker, keine Update-URL und kein
  Selbst-Update (siehe `REVIEW.md`). Im Manifest gibt es kein Update-Feld.
- `orca plugin update` ist ein ausdrücklicher manueller Befehl. Laut CLI-Hilfe:
  - Ordner-Installation: kopiert den lokalen Ordner neu (kein Drittanbieter-Download).
  - Git-Installation mit Commit-Pin: bleibt auf dem Commit.
  - Git-Installation von Tag/Branch oder Katalog: kann auf neuere Version wechseln – für
    diesen Fork also **nicht** aus Katalog oder Tag/Branch installieren, wenn der Stand
    gepinnt bleiben soll.
- Keine Automatisierung/Cron/systemd-Timer für `orca plugin update` oder `orca plugin update --all`
  einrichten. Falls eine bestehende Automation das tut, für dieses Plugin deaktivieren.
- Updates nur bewusst: neuen Commit reviewen, Build prüfen, dann neu installieren bzw.
  `orca plugin update local.kanban-for-bot` (Ordner: neuer lokaler Stand) ausführen.

## 5. Stoppen und entfernen

```text
Command Palette → Kanban for Bot: stop the web board
```

- Stoppt den Board-Server auf allen erreichbaren Rechnern mit Bots. Deaktivieren/Entfernen
  des Plugins allein beendet den Prozess nicht.
- Vollständig entfernen: `orca plugin uninstall local.kanban-for-bot` (bzw. den
  Git-Installationsnamen) und danach auf dem Rechner des Bots `~/.orca/kanban-for-bot/`
  löschen. `Tasks.botboard` im Bot-Home kann gelöscht werden, wenn der Tab nicht mehr
  gebraucht wird.
- Schlüssel widerrufen: `~/.orca/kanban-for-bot/key` löschen und den Kanban-Button erneut
  drücken; der alte Link wird ungültig.

## 6. Offene Punkte (Worker-Sandbox, 2026-12-19)

In der Umgebung dieses Workers ließ sich das Plugin **nicht** in eine Orca-App installieren
oder laden:

- `orca plugin install <klon> --json` → `runtime_error: Plugin installs are not available on
this runtime`
- `orca plugin list`, `orca plugin dev load <klon> --json` → ebenfalls
  `Plugin service is not available on this runtime` (headless/Worker-Runtime; bestätigt auch
  `automation/README.md` in `personal-ops`: headless `orca serve` kann keine Plugins
  installieren)
- `orca plugin check . --json` → fehlt `/home/agent/resources/plugins/declarative/orca-test-hooks.mjs`

Daher ist die eigentliche Installation, Freigabe mit Fingerprint, das Laden in der
Orca-Desktop-Oberfläche und der Klick-Test (Statusleiste/Tab/Web-Board) noch beim Owner auf
der Orca-Desktop-Instanz zu erledigen. Was in der Sandbox getestet wurde: Build aus Quellcode
(byte-identisch), 61 automatisierte Tests (mit sauberem `PATH`), `orca plugin validate` und
`inspect` am sauberen Klon, sowie ein Smoke-Test des gebauten `server/board-server.cjs`
gegen die lokale Orca-CLI (siehe `BUILD.md`). Der Rest ist eine offene Frage an den Owner:
Installation auf dem Desktop durchführen und Freigabe-/Ladefehler zurückmelden.
