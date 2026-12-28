import std/[algorithm, os, osproc, sequtils, strformat, strutils, times]

const
  RunTimeout = 600.0
  CompileTimeout = 900.0
  PollIntervalMs = 25

type
  Job = ref object
    label: string
    files: seq[string]
    binary: string
    cacheDir: string
    modulePath: string
    logPath: string
    process: Process
    started: float

  Config = object
    jobs: int
    timeout: float
    filter: string
    verbose: bool
    mode: string

proc repoRoot(): string =
  currentSourcePath().parentDir().parentDir()

proc quoteSh(value: string): string =
  "'" & value.replace("'", "'\\''") & "'"

proc formatSeconds(value: float): string =
  if value < 10.0:
    &"{value:.2f} sec"
  else:
    &"{value:.1f} sec"

proc expandPattern(pattern: string): seq[string] =
  if pattern == "all":
    return expandPattern("tests/unit/*/*.nim") & expandPattern("tests/integration/*.nim")
  result = toSeq(walkPattern(pattern)).filterIt(it.endsWith(".nim"))
  result.sort()

proc combinedJob(root: string, files: seq[string]): Job =
  let name = "suite"
  let modulePath = root / "testresults" / "mega" / (name & ".nim")
  createDir(modulePath.parentDir())
  var body = ""
  for i, path in files:
    body.add "import ../../" & path.changeFileExt("") & " as suiteFile" & $i & "\n"
  if not fileExists(modulePath) or readFile(modulePath) != body:
    writeFile(modulePath, body)
  Job(label: name, files: files, modulePath: modulePath,
      binary: root / "testresults" / "bin" / name,
      cacheDir: root / "nimcache" / name,
      logPath: root / "testresults" / "logs" / (name & ".compile.log"))

proc compileCommand(modulePath, cacheDir, binary: string, cf: Config): string =
  var parts = @["nim", "c", "--hints:off", "-d:testing",
                "--parallelBuild:" & $cf.jobs, "--nimCache:" & quoteSh(cacheDir),
                "-o:" & quoteSh(binary),
                quoteSh(modulePath)]
  if not cf.verbose:
    parts.insert("--warnings:off", 3)
  parts.join(" ")

proc launch(job: Job, root: string, command: string) =
  createDir(job.logPath.parentDir())
  let full = "exec " & command & " > " & quoteSh(job.logPath) & " 2>&1"
  job.process = startProcess("/bin/sh", workingDir = root, args = ["-c", full], options = {})
  job.started = epochTime()

proc logTail(path: string, maxLines = 60): string =
  if not fileExists(path):
    return ""
  let lines = readFile(path).splitLines()
  let tail = lines[max(0, lines.len - maxLines) .. ^1]
  result = tail.join("\n").strip()

proc elapsed(job: Job): float =
  epochTime() - job.started

proc stopJob(job: Job) =
  if job.process == nil:
    return
  terminate(job.process)
  if waitForExit(job.process, 5000) == -1:
    kill(job.process)
    discard waitForExit(job.process, 2000)
  close(job.process)
  job.process = nil

proc finish(job: Job): int =
  result = waitForExit(job.process)
  close(job.process)
  job.process = nil

proc newestSourceTime(root: string): float =
  result = 0.0
  for path in walkDirRec(root / "src", yieldFilter = {pcFile}):
    result = max(result, getLastModificationTime(path).toUnixFloat())
  for name in ["tests/testrunner.nim", "config.nims", "buddydrive.nimble", "nimble.paths"]:
    let path = root / name
    if fileExists(path):
      result = max(result, getLastModificationTime(path).toUnixFloat())

proc ensureCliBinary(root: string, cf: Config) =
  let binary = root / "testresults" / "bin" / "buddydrive"
  let cache = root / "nimcache" / "buddydrive-cli"
  let logPath = root / "testresults" / "logs" / "buddydrive-cli-build.log"
  var needed = not fileExists(binary)
  if not needed:
    needed = newestSourceTime(root) > getLastModificationTime(binary).toUnixFloat()
  if needed:
    var parts = @["nim", "c", "--hints:off", "-d:buddyTestCli",
                  "--parallelBuild:" & $cf.jobs, "--nimCache:" & quoteSh(cache),
                  "-o:" & quoteSh(binary), "src/buddydrive.nim"]
    if not cf.verbose:
      parts.insert("--warnings:off", 3)
    createDir(binary.parentDir())
    createDir(logPath.parentDir())
    let started = epochTime()
    let outcome = execCmdEx(parts.join(" ") & " > " & quoteSh(logPath) & " 2>&1", workingDir = root)
    if outcome.exitCode != 0:
      echo "The buddydrive binary the integration tests drive failed to build:"
      echo logTail(logPath, 80)
      quit(1)
    echo &"built testresults/bin/buddydrive in {formatSeconds(epochTime() - started)}"
  putEnv("BUDDYDRIVE_TEST_CLI", binary)

proc parseArgs(): tuple[config: Config, pattern: string, list: bool] =
  result.config.jobs = min(2, max(1, countProcessors()))
  result.config.timeout = RunTimeout
  result.config.mode = "combined"
  for arg in commandLineParams():
    if arg.startsWith("--jobs:"):
      result.config.jobs = parseInt(arg.split(':', 1)[1])
    elif arg.startsWith("--timeout:"):
      result.config.timeout = parseFloat(arg.split(':', 1)[1])
    elif arg.startsWith("--filter:"):
      result.config.filter = arg.split(':', 1)[1]
    elif arg in ["--mode:shard", "--mode:combined"]:
      result.config.mode = "combined"
    elif arg == "--mode:file":
      result.config.mode = "file"
    elif arg == "--verbose":
      result.config.verbose = true
    elif arg == "--list":
      result.list = true
    elif arg == "pattern":
      discard
    elif result.pattern.len == 0:
      result.pattern = arg
    else:
      quit("Unexpected argument: " & arg, 2)
  if result.pattern.len == 0:
    quit("Usage: testrunner pattern \"<glob>\" [--jobs:N] [--mode:combined|file]", 2)
  if result.config.jobs < 1:
    quit("--jobs must be positive", 2)

proc buildJobs(cf: Config, root: string, files: seq[string]): seq[Job] =
  if cf.mode == "file":
    for path in files:
      let binary = root / "testresults" / "bin" / path.changeFileExt("")
      result.add Job(
        label: path,
        files: @[path],
        binary: binary,
        cacheDir: root / "nimcache" / path.parentDir() / path.extractFilename(),
        modulePath: root / path,
        logPath: root / "testresults" / "logs" / (path.changeFileExt("") & ".log"),
      )
    return

  result.add combinedJob(root, files)

proc describeExit(code: int): string =
  if code == 143 or code == 128 + 15:
    "killed (SIGTERM)"
  elif code == 137 or code == 128 + 9:
    "killed (SIGKILL, likely out of memory)"
  elif code > 128:
    &"killed by signal {code - 128}"
  else:
    &"exit code {code}"

proc reportFailure(job: Job, kind: string) =
  echo &"FAIL: {job.label}  ({kind})"
  echo "      files: " & job.files.join(", ")
  let output = logTail(job.logPath)
  if output.len > 0:
    for line in output.splitLines():
      echo "      " & line

proc execute(job: Job, root, command, phase: string, timeout: float): bool =
  launch(job, root, command)
  while running(job.process):
    if elapsed(job) > timeout:
      stopJob(job)
      reportFailure(job, &"{phase} timed out after {timeout} sec")
      return false
    sleep(PollIntervalMs)
  let code = finish(job)
  if code != 0:
    reportFailure(job, phase & ": " & describeExit(code))
    return false
  true

proc main() =
  let (cf, pattern, listOnly) = parseArgs()
  let root = repoRoot()
  var files = expandPattern(pattern)
  if cf.filter.len > 0:
    files = files.filterIt(it.contains(cf.filter))
  if files.len == 0:
    quit("No test files matched " & pattern, 2)
  if listOnly:
    for path in files:
      echo path
    quit(0)

  let overallStart = epochTime()
  let jobs = buildJobs(cf, root, files)
  if files.anyIt(it.startsWith("tests/integration")):
    ensureCliBinary(root, cf)

  var failures = 0
  for job in jobs:
    createDir(job.binary.parentDir())
    echo &"Building {job.label} ({job.files.len} files, {cf.jobs} compiler jobs)"
    let command = compileCommand(job.modulePath, job.cacheDir, job.binary, cf)
    if not job.execute(root, command, "compile", CompileTimeout):
      inc failures
      continue
    job.logPath = root / "testresults" / "logs" / (job.label & ".run.log")
    if not job.execute(root, quoteSh(job.binary), "run", cf.timeout):
      inc failures
      continue
    echo &"PASS: {job.label} ({formatSeconds(elapsed(job))})"
    if cf.verbose:
      echo readFile(job.logPath)

  if failures > 0:
    quit(&"{failures} of {jobs.len} test binaries failed", 1)
  echo &"{files.len} test files passed in {formatSeconds(epochTime() - overallStart)}"

main()
