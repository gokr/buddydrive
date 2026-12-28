# Your first BuddyDrive backup from the terminal

You need two people or two computers. **Alice** has a file to protect. **Bob** provides storage. Bob does not need a matching folder. If you have just one computer, try the [local recovery drill](#one-computer-recovery-drill) below instead.

## 1. Start on both machines

Use the same BuddyDrive build on both sides (`buddydrive version` must report the same wire protocol version). See [installation](MANUAL.md#installation) if needed. If you built from source, run `export PATH="$PWD/bin:$PATH"` in each terminal from the repository root.

```sh
buddydrive init
buddydrive config
```

Exchange **only the full ID** under `Buddy:`. Do not send the whole config. In the examples, replace `BOB_ID`, `ALICE_ID` and `CODE` with real values.

## 2. Pair once

On **Alice**:

```sh
buddydrive add-buddy --generate-code --id BOB_ID
```

Send Bob the command Alice's terminal prints, privately. **Bob** runs that command. It looks like this:

```sh
buddydrive add-buddy --id ALICE_ID --code CODE
```

Do not generate another code on Bob. Both sides need the same one. On both machines, configure relay fallback:

```sh
buddydrive config set relay-region eu
```

The API default is `https://api.buddydrive.org`. Direct connections are tried first. For two peers on the same local network, also give each side the other’s address after pairing, for example `buddydrive config set buddy-addresses BOB_ID /ip4/192.0.2.20/tcp/41721` (set a unique P2P `listen_port` in `config.toml` if the machines share one).

## 3. Choose a folder and save the recovery words

On **Alice**, start with a new test folder:

```sh
mkdir "$HOME/buddy-demo"
printf 'Hello from Alice!\n' > "$HOME/buddy-demo/hello.txt"
buddydrive add-folder "$HOME/buddy-demo" --name demo --buddy BOB_ID
buddydrive setup-recovery
```

Write down all **12 words in order**, offline. Confirm words 3, 7 and 11. Never send Bob the words. Look for `Config synced to relay.` If the upload fails, retry with `buddydrive sync-config`, not `setup-recovery`.

The words unlock an encrypted copy of your settings, including the folder keys. **Run `buddydrive sync-config` after changing folders, buddies or settings.** This uploads settings, not files.

## 4. Run both daemons

Start **Bob**, then **Alice**, and leave both running:

```sh
buddydrive start
```

The default setup uses public discovery. A direct connection is preferred. If necessary, both peers join the EU relay after about a minute. If one started before the other was discoverable, allow another five minutes for a retry. Keep the control port private; do not forward it on your router.

## 5. Check the result

In another terminal on **Alice**:

```sh
curl -fsS http://127.0.0.1:17521/folders
curl -fsS http://127.0.0.1:17521/sessions
```

Look for `synced` on `demo` and a completed `ok` session. A session alone can succeed even if a folder was skipped. `buddydrive status` shows configuration, not live results.

On **Bob**, with default storage:

```sh
find "$HOME/.buddydrive/storage/ALICE_ID" -type f
```

Expect a `.blob`, a `.meta` file and an ownership record, not `hello.txt`. To request another sync from Alice, run `curl -fsS -X POST http://127.0.0.1:17521/sync`. This queues a request; it does not mean the sync has finished. Relay connections still need the other buddy to join.

Use `buddydrive stop` on each machine or Ctrl+C in each daemon terminal to finish.

## Restore after losing Alice's machine

**Do not delete `hello.txt` to test recovery.** A deletion on an indexed machine normally deletes the backup at the next sync. BuddyDrive does not keep version history.

Retire the original machine. On a replacement with a fresh BuddyDrive data directory, run:

```sh
buddydrive recover
buddydrive list-folders
```

Enter the words at the prompt. After `Recovery successful!`, check the paths. Create the empty destination at the **original absolute path** before starting. For the demo, if the home path is unchanged:

```sh
mkdir -p "$HOME/buddy-demo"
buddydrive start
```

Keep Bob online. The replacement claims ownership on first sync; that takeover session is also what allows it to restore files it has no index row for. A normal sync ignores stored files the owner never had. Check `cat "$HOME/buddy-demo/hello.txt"` in another terminal. Recovery needs both the saved configuration on the API and Bob's intact backup. The words alone cannot recreate either.

## One-computer recovery drill

From the source checkout with Nim dependencies installed and Python 3.9+ on Linux or macOS:

```sh
nim c --parallelBuild:2 --hints:off -o:testresults/testrunner tests/testrunner.nim
testresults/testrunner pattern all --filter:cli_restore --jobs:2 --verbose
```

You can also run `sh tests/test_runner.sh` to verify the test-runner fixture,
and `make build` / `make build-gui` for release binaries.

This runs the CLI with temporary homes, loopback listeners and local test services. It pairs two peers, backs up a file, stops the owner, recovers on a fresh instance, compares the restored contents and metadata, then checks that a second sync transfers no files. It repeats with a TCP relay stand-in. Look for `takeover, bytes, mode, mtime, index and unchanged resync verified` for **direct** and **relay**. No real recovery words, public service or router changes are needed. This is not a test of production NAT traversal or TiDB.
