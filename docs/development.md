# Running it, and the traps

## Node

Needs Node 22 or newer: better-sqlite3 13, the database driver, asks for it. On this machine that is
Node 22 through nvm; the system Node 18 cannot run the tooling and fails in two ways that do not say
what is wrong.

```bash
export NVM_DIR="$HOME/.nvm"; . "$NVM_DIR/nvm.sh"; nvm use 22
```

## First run

```bash
npm install
cp .env.example .env      # every setting has a working default; read the comments before changing one
npm run db:migrate
npm run db:seed           # sample data
npm run dev               # API on 8787, browser app on 5173
```

On a fresh clone the migrate line is a formality — the server would create the tables itself on the
way up. It stops being one as soon as the database holds anything.

### When the install stops at better-sqlite3

`npm install` and `npm ci` both install from package-lock.json. A lock file entry does not say that
better-sqlite3 needs no build, so npm runs `node-gyp rebuild` for it. On a platform the package carries a
ready-built binary for (Linux, macOS and Windows, on x64 and arm64), that build compiles nothing: the
package's build file leaves both of its targets empty when its binary is there. It still needs Python 3
to set the build up and `make` to run it. Without `make` the install stops with
`gyp ERR! stack Error: not found: make`.

- Debian or Ubuntu: `sudo apt-get install make python3`
- macOS: `xcode-select --install`, which brings `make`

Only where no ready-built binary matches, on another processor or system, does the build compile SQLite,
and then it also needs a C++ compiler: `build-essential` on Debian or Ubuntu. On Windows, node-gyp asks
for Visual Studio Build Tools with the "Desktop development with C++" workload. Windows has not been
tried with this repository.

Measured on 2 October 2026 with npm 10.9.8 and Node 22.23, on Linux x64. In a folder with no
package-lock.json, `npm install better-sqlite3` used the ready-built binary and ran no build. Installed
from a package-lock.json, it ran the build and stopped where there was no `make`. With `make` added and no
compiler, `npm ci` finished and better-sqlite3 loaded its ready-built binary. `npm ci --ignore-scripts`
also installs it with no `make`, but it skips the install scripts of every other package as well.

## The commands

```bash
npm test          # the tests
npm run build     # type-check and build the browser app
npm run typecheck # type-check only
npm start         # serve the built app; needs npm run build first
npm run db:backup # a verified point-in-time copy
npm run db:reset  # DESTRUCTIVE — deletes a database and rebuilds it from the seed
```

## Your work is in one file

The database file named by `MOLE_OFFICE_DB` is the only copy of your work. It defaults to
`./data/panelx.db`, named after PanelX, the product's earlier name, and it is gitignored.

**Do not back it up by copying it.** The database runs in write-ahead-log mode, so recent writes sit
beside the file until a checkpoint folds them in, and a plain `cp` copies neither. Measured 12
August 2026 with the server running: the copy held 423 records and a newest change 55 minutes old
while the database held 429, and nothing said anything was wrong.

```bash
npm run db:backup                       # verified copy → data/backups/mole-office-<stamp>.db
npm run db:backup -- --check-only <f>   # is this file a usable database? ask before you trust it
npx tsx scripts/export.ts               # write the readable archive beside the database, and commit it
npx tsx scripts/import.ts               # DRY RUN — says what it would do and writes nothing
npx tsx scripts/import.ts --apply       # read the archive back into the database
npx tsx scripts/restore-check.ts        # the destructive restore proof, in a temporary directory
```

Two ways home, and you want both: the file copy restores exactly; the archive is readable and
survives the product itself. Both were run against the live corpus on 12 August 2026 and both came
back.

One trap that is invisible until you need the backup: **a database holding links that cross a
project boundary exports happily and cannot be imported.** The exporter writes the archive, the
importer refuses the whole of it and writes nothing. The migration command says so out loud when it
leaves crossing links behind, and names the file copy as the route that is unaffected.

## Starting a server never migrates a database that holds work

A start does bring an empty or seeded database up to date, which is why a fresh clone and every
throwaway test file come up on their own. Any other database is only ever **read** at startup. If
bringing it up to date would write to it, the server prints what a migration would do and **refuses
to serve**, naming the command you run deliberately, having taken a copy first.

That rule exists because the alternative happened. The development command runs the server under a
file watcher, so every save restarts it; a server left running against the live corpus overnight
re-ran the migrations on every save, and a migration that moved 394 records between projects ran
unattended because somebody saved a file.

## Ports

**Both halves of the development command take the port they were asked for or fail.** Neither moves
to the next free port, because a browser app on an unannounced port still proxies to the configured
API port — that is a second instance's interface wired to the first instance's database, and it
looks completely normal.

```bash
ss -ltn | grep -E ':(8787|5173) '
```

Check before you take a port, and do not assume a server you find is yours. This project has had
five orphaned-process incidents. One was a server holding a database file that had already been
deleted; it served stale data into a diagnosis that was written down and worked from, and it cost an
afternoon. If you need a server of your own, take a port nobody else could be using, point the
database setting at a scratch copy, start it with `setsid` and stop it by process group.

## Looking at every screen

```bash
node tools/review.mjs     # every page, four widths, both themes, then a contact sheet
```

Nothing has to be running first. It takes two free ports, seeds a throwaway database in the system
temp directory, starts both halves, photographs every page the router knows about at 1440, 990, 660
and 390 in light and dark, and then stops both processes, deletes the database, and fails the run if
either port is still held.

The page list is read out of the router rather than written down again, so a new page is
photographed without anyone remembering to add it. `tools/shot.mjs` is the smaller tool for one
address on a server you already have running.

Four widths, not two: the two layout breakpoints cut the range into three bands, and 1440 and 390
alone left the middle one unphotographed.

## Continuous integration on Linux

[CI](../.github/workflows/ci.yml) checks pull requests and pushes to `main`. The core
tests exercise SQLite records and links, model selection, quota fallback and launcher
refusals. Mondays at 03:23 UTC and on manual runs, the same job adds search, provider
bridges, delegated workers and Linux process handling. The [file lists](../scripts/ci-tests.sh)
are disjoint. Add a file only after running it with one worker and no credentials.

Use a fresh Git clone under `/home` with Node 22 and the build tools above. Worker
fixtures read `HEAD`, so a source archive alone will fail. In Docker use
`--init --cpus=2 --memory=7g` and a non-root user. The manual-start test waits for
an orphaned process to disappear, which requires an init process that reaps children.

```bash
(
  set -e
  export CI=true ELECTRON_SKIP_BINARY_DOWNLOAD=1
  npm ci --no-audit --no-fund
  GOMEMLIMIT=6GiB GOMAXPROCS=2 npm run typecheck -- --checkers 1
  ./node_modules/.bin/vite build
  # The suite guards the original home against writes, including checkout-local logs.
  export HOME="$(mktemp -d)"
  bash scripts/ci-tests.sh core
  bash scripts/ci-tests.sh extended
)
```

The type check and Vite command split `npm run build` into two steps. TypeScript 7
uses one checker to reduce peak memory. The Go memory target is soft.
The default build exhausted a 6 GiB container on `5b4d17c`.
Vitest uses one isolated fork at a time, real local servers
and temporary databases, with stand-ins for providers and agent programs.

On `5b4d17c` with Node 22.24.0 and npm 10.9.9 in Debian Bookworm (arm64), the
type check took 53 seconds and Vite took 16 seconds. Core passed 133 tests in 12
files (34 seconds). Extended passed another 175 in 17 files (106 seconds).
These are local measurements with two CPUs.

This is a subset of the 4,280 Vitest files at that revision. The [browser and window
groups](../tests/the-test-lists.ts) need Chromium or Electron. The real tmux tests
need tmux, and permission tests can skip under root. The [timing group](../tests/the-timing-tests.ts)
requires a quiet machine. The full `sandbox-launcher.test.ts` alone took over five
minutes locally. The separate Modal runner needs a token and a remote VM.

### Known supervisor guard failures

Select **supervisor_guards** on a manual run or run `bash scripts/ci-tests.sh guards`
in the same test environment. The entire [guard file](../tests/the-supervisor-stops-at-the-guards-refusal.test.ts)
runs and failures turn the job red. It is outside the core and extended lists.

On Linux at `5b4d17c`, 11 cases passed and two timed out.

- After a `REFUSING TO SERVE` refusal, writing the missing migration row did not
  trigger a second start within 30 seconds.
- In case F the supervisor never saw the second refusal within 15 seconds.

Both fixtures copy `drizzle/` and replace the journal with two entries. The copied
`meta/_original_hashes.json` still names migrations absent from that journal.
The [migration reader](../src/config/migration-look.mjs) reported the scratch
migrations as unreadable in both cases. The [supervisor](../tools/serve-dev.mjs)
keeps polling on that result without restarting. Investigate the fixture separately.

## Running the suite in a worktree

Put it under `~/.cache/mole-office/worktrees` (inside `/home`, so the restore check's rule holds; never directly under your home directory), and build before you run.

```bash
git worktree add --detach ~/.cache/mole-office/worktrees/<name> HEAD
ln -s <checkout>/node_modules ~/.cache/mole-office/worktrees/<name>/node_modules
cd ~/.cache/mole-office/worktrees/<name> && npm run build && npm test
```

Two tests fail if you skip either half, and they are the recipe failing rather than the code. With
no build output, a test about where the scan did not look fails, because the skip list only names
the build directory when it is there. Outside `/home`, a test that asks whether `/home` contains
this checkout fails. **Do not weaken either test to make a misplaced worktree pass**; move the
worktree.

## Editing the READMEs

The English README is the default at the repository root; translations live in `readme/`. The
convention, and what the two versions must agree on, is in [README.md](README.md) in this folder.
