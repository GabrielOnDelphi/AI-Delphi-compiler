<p align="center"><img src="logo.png" alt="delphi-compiler logo" width="160"></p>

# delphi-compiler

A wrapper around MSBuild for Delphi projects designed to make the compiler output easier to parse (faster Claude/wastes less tokens).

## What it does

1. Runs PreBuild events from the `.dproj` (if defined)
2. Invokes MSBuild via RAD Studio's `rsvars.bat` to compile a `.dproj` project
3. Runs PostBuild events (if defined, only after a pass — `ok`/`hints`/`warnings` — and never in workspace or `--test` mode; a defined event that does not run is reported as `skipped` with its reason)
4. Parses the compiler output (errors, warnings, hints) and MSBuild task errors (`MSBnnnn`); a failed MSBuild run is never reported as a pass
5. Enriches each issue with source code context around the error line
6. Optionally looks up undeclared identifiers and missing files
7. Outputs everything as a single JSON object to stdout

## Usage

```
delphi-compiler.exe <project.dproj> [options]
```

The project path can be either Windows (`W:\path\project.dproj`) or Linux/WSL (`/mnt/w/path/project.dproj`) format.

Options and the project path may appear **in any order**, and an argument that is not recognized is an error (`invalid`, exit 2) — never silently ignored. `--version` and `--help` are informational in **any** position: they print and exit 0 without compiling.

### Local changes (this fork, compared to upstream v1.16)

Each change, its reason and its test are in `CHANGELOG.md`, under the `+gm.N` versions.

| Change | Since | What it does |
|--------|-------|--------------|
| `--property=Name=Value` | `1.11+gm.1` | Passes any MSBuild property, as one quoted `/p:"Name=Value"`, last on the command line. |
| `--define=SYMBOL` | `1.11+gm.1` | Adds a conditional define without editing the `.dproj`. |
| Default target `/t:rebuild` | `1.11+gm.1` | Upstream uses `/t:build`. An incremental build may skip a DCU when only the defines changed, and then report a false pass. |
| Status `build_failed` | `1.11+gm.1` | MSBuild failed and no error line explains it. Upstream reports this as `error` with an `MSBUILD_EXIT` issue. `output_message` tells apart: timeout kill, compiled-then-a-later-step-failed, compiler never ran. Exit code 1. |
| `output_message` on its own | `1.11+gm.1` | Printed also when no binary exists, not only under `output`. |
| `--test` folder beside the EXE | `1.11+gm.1`, `gm.4` | `<EXE folder>\Temp\TestBuilds\<PID>` instead of upstream's `W:\temp\compilar\<PID>`, which fails with `MSB3191` on a PC without a `W:` drive (upstream issue 4, still open). Folders older than one day are deleted at the next `--test` run. |
| `/p:ProductVersion` supplied | `1.11+gm.2` | Read from the Delphi install, so `$(ProductVersion)` in an output path matches the IDE (`37.0_Win32_Debug`, not `_Win32_Debug`). |
| Platform `Linux64` | `1.11+gm.3` | Accepted by `--platform` and as a positional keyword; the output name has no extension. |
| `--property=Config=X` / `Platform=X` reported | `1.11+gm.3`, `gm.5` | The JSON `config` and `platform`, the build-event lookup and the output-age check use the value MSBuild really built. |
| Output check per platform | `1.11+gm.5` | A bare `.dpr` name on the dcc line means the project folder; a `DeployFile` entry counts only for the built platform; on platforms other than Win32/Win64/Linux64 no file of another platform is checked. Fixes a false `output_locked`. |
| Duplicate filter keeps distinct warnings | `1.11+gm.6`, `1.16+gm.1` | Two different warnings with the same file, line and code are both counted (49 W1033 on one `.dpk` line). `MSBnnnn` errors keep upstream's key, so their continuation lines still join. |
| `CmxWorkspace.Detect.pas` stand-in | `1.16+gm.1` | Upstream v1.12+ compiles in a unit from the author's private `cmx-slots` repository. The local stand-in always reports "no slot"; `--workspace=ROOT` still works. `--version` shows `cmx_ws_contract: 0`. |
| `--help` lists the local options | `1.16+gm.1` | Also names `build_failed` in the exit codes. |
| Version `<upstream>+gm.N` | `1.11+gm.1` | `--version` tells the local build apart from upstream. |

### Options

| Option | Default | Description |
|--------|---------|-------------|
| `--config=Debug\|Release` | `Debug` | Build configuration |
| `--platform=Win32\|Win64\|Linux64` | `Win32` | Target platform. **(local)** For any other platform (Android64, ...) use `--property=Platform=X`. |
| `--test` | off | Compile to a per-process temp folder, DCUs included (don't overwrite existing output); the PostBuild event is not run. **(local)** The folder is `<EXE folder>\Temp\TestBuilds\<PID>`, not upstream's `W:\temp\compilar\<PID>`; folders older than one day are deleted at the start of the next `--test` run. |
| `--max-errors=N` | `3` | Max errors to include in output (1-10) |
| `--context-lines=N` | `5` | Lines of source context around each error (0-20) |
| `--raw` | off | Echo raw MSBuild output to stderr |
| `--full` | off | List warning/hint items in `issues` too (default: error items only; warnings/hints stay as counters plus `issues_omitted`) |
| `--wsl` | off | Output file paths in Linux format (`/mnt/x/...`) |
| `--version` | — | In **any** position: print `{"tool": "delphi-compiler", "version": "...", "cmx_ws_contract": N}` and exit 0 (no compile). Every JSON output also carries a `version` field. **(local)** The local EXE has no version resource, so `--version` is the only way to read the version; `cmx_ws_contract` is `0`, which marks the local stand-in for `CmxWorkspace.Detect.pas`. |
| `--help` | — | In **any** position: print usage, notes, exit codes and the option table as JSON, and exit 0 (no compile). |
| `--property=Name=Value` | — | **(local)** Pass an arbitrary MSBuild property, forwarded as one quoted `/p:"Name=Value"`. Repeatable. The quoting keeps a value containing `;` inside ONE property, and `$(...)` still evaluates. Emitted last, so `--property=Config=PreRelease` overrides `--config` and `--property=Platform=Android64` overrides `--platform` (MSBuild: last `/p:` wins); the JSON `config` and `platform` fields then name the overriding value. |
| `--define=SYMBOL` | — | **(local)** Shorthand for `--property=DCC_Define=SYMBOL;$(DCC_Define)`. Repeatable. Adds a conditional define without editing the `.dproj`. |

> **This build is a local fork** of upstream v1.16, with the options marked *(local)* and other local changes.
> One change alters behaviour: the default MSBuild target stays `/t:rebuild` rather than upstream's `/t:build`.
> Upstream v1.12+ needs `CmxWorkspace.Detect.pas` from the author's private `cmx-slots` repository; this fork compiles a local stand-in of that unit, which always reports "no slot".
> `--version` prints the local version, which is `COMPILER_VERSION` in `Compilar.Types.pas`.
> `CHANGELOG.md` lists every local change (`1.11+gm.1` and later) and the reason for each.

### Example

```bash
delphi-compiler.exe W:\MyProject\MyProject.dproj --config=Release --max-errors=5
```

## JSON Output

### Successful compilation

```json
{
  "status": "ok",
  "project": "MyProject.dproj",
  "project_path": "W:\\MyProject\\MyProject.dproj",
  "config": "Release",
  "platform": "Win32",
  "output": "W:\\MyProject\\Win32\\Release\\MyProject.exe",
  "time_ms": 2340,
  "exit_code": 0,
  "errors": 0,
  "warnings": 0,
  "hints": 0,
  "issues": []
}
```

### Compilation with errors

```json
{
  "status": "error",
  "project": "MyProject.dproj",
  "project_path": "W:\\MyProject\\MyProject.dproj",
  "config": "Debug",
  "platform": "Win32",
  "time_ms": 1580,
  "exit_code": 1,
  "errors": 1,
  "warnings": 0,
  "hints": 0,
  "issues": [
    {
      "type": "error",
      "code": "E2003",
      "file": "W:\\MyProject\\MainForm.pas",
      "line": 42,
      "column": 5,
      "message": "Undeclared identifier: 'DoSomething'",
      "context": [
        "  40:   begin",
        "  41:     Result := 0;",
        "  42: >>> DoSomething(Value);",
        "  43:     Exit;",
        "  44:   end;"
      ]
    }
  ]
}
```

### Status values

| Status | Meaning |
|--------|---------|
| `ok` | Compiled successfully, no issues |
| `hints` | Compiled successfully, only hints |
| `warnings` | Compiled successfully, warnings present |
| `error` | Compilation or an MSBuild task failed (issue code `MSBnnnn`). **(local)** Upstream's `MSBUILD_EXIT` issue does not exist here: that case is `build_failed`. |
| `output_locked` | Output binary locked by another process: NOT compiled (`errors` is 0, or 1 for the `MSB3061` naming the locked file). Also printed on stderr. |
| `build_failed` | **(local) NOT a successful build.** MSBuild exited non-zero and no error line explains it: a timeout kill, a custom `<Error>` without an `MSBnnnn` code, an unrecognised format. `errors: 0` means "nothing to count", not "code is clean". `output_message` says which case it was. Also printed on stderr. Exit code 1. |
| `prebuild_error` | PreBuild event failed (compilation not attempted) |
| `postbuild_error` | Sources compiled, but the `.dproj` PostBuild event failed (exit 1: the declared build did not complete) |
| `invalid` | Bad command-line arguments |
| `internal_error` | Unexpected failure (MSBuild not found, etc.) |

### Details proven from the source (local fork)

- **`output` appears only when the binary file exists on disk.** `output_stale` is printed only under it. `output_message` is printed on its own, so it also appears when no binary exists. Source: `TProjectInfo.FindOutputFile` in `Compilar.ProjectInfo.pas` (`FileExists` before the path is returned), `TJSONOutput.Generate` in `Compilar.Output.pas`.
- **Timeout: 5 minutes, then exit code -2.** `MSBUILD_TIMEOUT_MS = 300000` in `Compilar.MSBuild.pas`. After it, the tool kills the process it started, adds `[TIMEOUT: Process killed after 300 seconds]` to the output and sets the exit code to -2. With no error line parsed, that becomes `build_failed` with the timeout text in `output_message` (`MSBUILD_KILLED_EXIT` in `delphi-compiler.dpr`).
- **The severity word decides the issue type, not the code.** The parser accepts any `[A-Z]\d+` code after `Fatal`, `Error`, `Warning` or `Hint` (`COMPILER_MSG_PATTERN` in `Compilar.Parser.pas`); the word sets the type, and an unknown word counts as an error. So a warning that MSBuild promotes to `error W1000:` counts as an error, never as a warning.
- **How `output_message` tells the three `build_failed` cases apart** (step 7b2 in `delphi-compiler.dpr`), in this order: exit code -2 = timeout kill; else an existing, fresh binary (`output` set, not stale) = compile and link worked and a later MSBuild step failed; else = the compiler never ran.
- **Two distinct warnings on one line are both counted.** The duplicate filter keys a compiler diagnostic on file + line + code + message (upstream: without the message). An `MSBnnnn` error keeps upstream's key without the message, because its continuation lines repeat origin and code and are recognised by that key.
- **A CR+LF line end counts as one line break** when the tool splits MSBuild's output (`FirstMSBuildErrorLine` in `delphi-compiler.dpr`, `Split([sLineBreak, #10])`): `TStringHelper.IndexOfAny` takes the earliest match (`c:\Delphi\Delphi 13\source\rtl\sys\System.SysUtils.pas`), and CR+LF starts one character before its LF.

## Configuration

The compiler auto-detects RAD Studio from the Windows registry. To override or configure optional features, create a `delphi-compiler.env` file next to the executable:

```env
# Required: path to rsvars.bat (auto-detected from registry if not set)
RSVARS_PATH=C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\rsvars.bat

# Optional: always output Linux-style paths
WSL=true
```

Settings can also be provided as environment variables (environment variables take precedence over the `.env` file).

### Multiple Delphi versions

To select a specific RAD Studio version, set `RSVARS_PATH` to its `rsvars.bat`. If only one version is installed, it is auto-detected. If multiple are found, you must set the path explicitly.

| Delphi | Codename | Studio version |
|--------|----------|---------------|
| 13 | Florence | 37.0 |
| 12 | Athens | 23.0 |
| 11 | Alexandria | 22.0 |
| 10.4 | Sydney | 21.0 |
| 10.3 | Rio | 20.0 |

Example for Delphi 11:

```env
RSVARS_PATH=C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat
```

Or as a one-off environment variable:

```bash
RSVARS_PATH='C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat' delphi-compiler.exe MyProject.dproj
```

## Building from source

Requires RAD Studio 12 (Delphi 12 Athens) or later.

Locally, build with `c:\Delphi\AI Delphi compiler\Build.cmd` (Release Win32).
Never build this project with `delphi-compiler.exe` itself: the `.dproj` writes the EXE into its own folder, and the Clean step cannot delete the running EXE, so the result is `output_locked`.
`Build.cmd` renames the running EXE to `delphi-compiler.old.exe` first, which Windows allows.
Plain MSBuild does no such rename and fails while another session uses the compiler:

```bash
msbuild delphi-compiler.dproj /p:Config=Release /p:Platform=Win32
```

## Project structure

```
delphi-compiler.dpr           Main project file
CmxWorkspace.Detect.pas       (local) Stand-in for the private cmx-slots unit: always "no slot"
Compilar.Args.pas             Command-line argument parsing
Compilar.Config.pas           Configuration (.env, registry, auto-detection)
Compilar.Context.pas          Source code context extraction for errors
Compilar.MSBuild.pas          MSBuild invocation
Compilar.Output.pas           JSON output formatting
Compilar.Parser.pas           Compiler output parsing
Compilar.PathUtils.pas        Linux/Windows path conversion (WSL support)
Compilar.ProjectInfo.pas      .dproj parsing and output path resolution
Compilar.Types.pas            Type definitions
Compilar.BuildEvents.pas      PreBuild/PostBuild event parsing and execution
```

## License

Based on "Delphi compiler" JavierusTk.
MIT with Commons Clause. See [LICENSE](LICENSE).
