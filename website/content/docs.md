---
title: Getting Started
---

## Install BuddyDrive 0.2.0

Install Nim 2.2.8 or newer, Nimble, and the [system dependencies](https://github.com/gokr/buddydrive/blob/master/docs/MANUAL.md#installation) for your platform. Then build on each machine:

```sh
git clone https://github.com/gokr/buddydrive.git
cd buddydrive
export PATH="$HOME/.nimble/bin:$PATH"
mkdir -p bin
nim c --parallelBuild:2 --nimCache:nimcache/production -o:bin/buddydrive src/buddydrive.nim
export PATH="$PWD/bin:$PATH"
```

The release tarball includes the CLI and the Linux GTK4 client, icons, desktop entry and man pages; `make release` builds it locally under `release/` with `SHA256SUMS`. On Debian systems, `make deb` builds a native package. To install the desktop client from source, run `nimble gui_release` and then `nimble install_gui`.

Verify the installed build and wire protocol:

```sh
buddydrive version
```

Keep the control port private. Review the [security notes](security.html) before using personal files. The full [CLI tutorial](https://github.com/gokr/buddydrive/blob/master/docs/TUTORIAL.md) below uses two real machines or two local test instances.

## Guidance before you start

- Recovery words unlock your encrypted configuration, not the files. Your buddy still needs a current backup.
- Do not test restore by deleting files on a machine that already has them in its index. Deletions normally propagate. A normal sync also ignores stored files with no local index record; only recovery or an explicit takeover restores them.
- Both peers must run a protocol version 7 build. Direct and relayed connections are both supported; the relay does not add transport encryption.
- Configuration uploads go to the relay API. Recovery from a buddy without the API is not implemented in 0.2.0.
