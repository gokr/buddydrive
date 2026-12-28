# BuddyDrive

BuddyDrive 0.2.0 backs up folders to a friend’s machine. Each of you can lend the other disk space. By default your buddy stores encrypted contents and filenames, not a readable mirror of your documents.

**[Start here: CLI tutorial](docs/TUTORIAL.md)** · [Manual](docs/MANUAL.md) · [Architecture](docs/architecture.md) · [Development plan](docs/PLAN.md) · [Changelog](CHANGELOG.md)

## Try it

With Nim 2.2.8 or newer, Nimble and the [system dependencies](docs/MANUAL.md#installation) installed:

```sh
nimble build
./bin/buddydrive help
```

If Nimble stalls with dependencies installed, use the [direct Nim build](docs/MANUAL.md#installation). `make build`, `make build-gui`, `make deb` and `make release` are also available; release artifacts are written under `release/`.

On two machines, initialize both identities, exchange IDs, generate **one** pairing code, and choose the folders to back up. Run `setup-recovery` after pairing and adding folders, keep the 12 words private, and run `start` on both machines. The [walkthrough](docs/TUTORIAL.md) includes verification and recovery steps.

On one machine, use the [local recovery drill](docs/TUTORIAL.md#one-computer-recovery-drill). It runs real CLI processes with disposable data and local services. Use `nimble test` for the whole suite, including the drill (Python 3.9+ required). Test executables under `testresults/` are not production builds.

## What to expect

- Both peers must be online together to transfer files. Direct libp2p connections use Noise. When direct dialing fails, BuddyDrive can use a raw TCP relay. Keep folder encryption enabled.
- The default [relay service](https://github.com/gokr/buddydrive-relay) provides discovery, relay addresses and encrypted configuration storage. The relayer does not store your files. The files are stored by your buddy. Run `buddydrive sync-config` after changing settings so recovery has the latest keys and paths.
- The owner controls edits, moves and deletes. An indexed deletion is **not** a restore request. A normal sync ignores stored files with no local index record; only a takeover after `recover` or `buddydrive takeover` restores them, so a buddy cannot inject files. Append-only storage retains existing copies; it is not version history. Keep another independent backup.
- The foreground daemon serves a [web UI](docs/MANUAL.md#web-gui) at `http://127.0.0.1:17521/`. Restrict access to this port. A GTK4 desktop client is also available on Linux.

## Development

Use matching builds (wire protocol 7). The [plan](docs/PLAN.md) lists tested behavior, limitations and the remaining work before relying on recovery. Reports with reproducible steps and regression tests are welcome. Never include your config, pairing code, keys or recovery words in a report.

[MIT license](LICENSE)
