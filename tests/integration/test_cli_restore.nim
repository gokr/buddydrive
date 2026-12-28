when defined(posix):
  import std/[os, osproc, streams, unittest]
  import chronos
  import ../support/[integration_harness, test_relay]

  suite "CLI disaster recovery":
    test "backup, replacement, takeover and unchanged resync over direct and relay":
      var cached: string
      let cli = ensureBuiltBinary(cached, "drill", "nim c --parallelBuild:2 -d:buddyTestCli --nimCache:$CACHE -o:$OUT src/buddydrive.nim")
      let relay = startTestRelay()
      defer: waitFor relay.stop()
      let driver = startProcess("python3", workingDir = repoRoot(),
        args = @["tests/support/restore_drill.py", cli, relay.apiUrl()],
        options = {poUsePath, poStdErrToStdOut})
      defer: stopProcessCleanly(driver)
      while driver.running():
        waitFor sleepAsync(chronos.milliseconds(25))
      echo driver.outputStream.readAll()
      check driver.peekExitCode() == 0
