# delphi-compiler

A command-line wrapper around MSBuild for Delphi projects that produces structured JSON output. Designed for integration with AI coding assistants and automated build pipelines.

## What it does

1. Runs PreBuild events from the `.dproj` (if defined)
2. Invokes MSBuild via RAD Studio's `rsvars.bat` to compile a `.dproj` project
3. Runs PostBuild events (if defined, only on successful compilation)
4. Parses the compiler output (errors, warnings, hints)
5. Enriches each issue with source code context around the error line
6. Optionally looks up undeclared identifiers and missing files
7. Outputs everything as a single JSON object to stdout

## Usage

```
delphi-compiler.exe <project.dproj> [options]
```

The project path can be either Windows (`W:\path\project.dproj`) or Linux/WSL (`/mnt/w/path/project.dproj`) format.

### Options

| Option | Default | Description |
|--------|---------|-------------|
| `--config=Debug\|Release` | `Debug` | Build configuration |
| `--platform=Win32\|Win64\|Linux64` | `Win32` | Target platform. **(local)** For any other platform (Android64, ...) use `--property=Platform=X`. |
| `--test` | off | Compile to a temp folder (don't overwrite existing output). **(local)** The folder is `<EXE folder>\Temp\TestBuilds\<PID>`; folders older than one day are deleted at the start of the next `--test` run. |
| `--max-errors=N` | `3` | Max errors to include in output (1-10) |
| `--context-lines=N` | `5` | Lines of source context around each error (0-20) |
| `--raw` | off | Echo raw MSBuild output to stderr |
| `--full` | off | List warning/hint items in `issues` too (default: error items only; warnings/hints stay as counters plus `issues_omitted`) |
| `--wsl` | off | Output file paths in Linux format (`/mnt/x/...`) |
| `--version` | — | As sole/first argument: print `{"tool": "delphi-compiler", "version": "..."}` and exit 0 (no compile). Every JSON output also carries a `version` field. The local EXE has no version resource (its `FileVersion` is empty, checked 2026-10-30), so `--version` is the only way to read the version. |
| `--property=Name=Value` | — | **(local)** Pass an arbitrary MSBuild property, forwarded as one quoted `/p:"Name=Value"`. Repeatable. The quoting keeps a value containing `;` inside ONE property, and `$(...)` still evaluates. Emitted last, so `--property=Config=PreRelease` overrides `--config` and `--property=Platform=Android64` overrides `--platform` (MSBuild: last `/p:` wins); the JSON `config` and `platform` fields then name the overriding value. |
| `--define=SYMBOL` | — | **(local)** Shorthand for `--property=DCC_Define=SYMBOL;$(DCC_Define)`. Repeatable. Adds a conditional define without editing the `.dproj`. |

> **This build is a local fork** of upstream v1.11, with the options marked *(local)* and other local changes.
> One change alters behaviour: the default MSBuild target stays `/t:rebuild` rather than upstream's `/t:build`.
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
| `error` | Compilation failed |
| `output_locked` | **NOT a successful build.** The output binary was not rewritten (another process holds it), so the binary on disk does not match this compilation. `errors: 0` is meaningless here. Also printed on stderr. |
| `build_failed` | **(local) NOT a successful build.** MSBuild exited non-zero without a single parseable compiler diagnostic — the compiler usually never ran (malformed `.dproj`, `MSB3191`, a Clean abort with no binary present). `errors: 0` means "nothing to count", not "code is clean". `output_message` says which of the three cases it was. Also printed on stderr. |
| `prebuild_error` | PreBuild event failed (compilation not attempted) |
| `invalid` | Bad command-line arguments |
| `internal_error` | Unexpected failure (MSBuild not found, etc.) |

### Details proven from the source (local fork, checked 2026-10-03)

- **`output` appears only when the binary file exists on disk.** `output_stale` is printed only under it. `output_message` is printed on its own, so it also appears when no binary exists (a first build, a malformed `.dproj`). Source: `Compilar.ProjectInfo.pas`:171-178 and :197-214 (`FileExists` before the path is returned), `Compilar.Output.pas`:182-194.
- **Timeout: 5 minutes, then exit code -2.** `MSBUILD_TIMEOUT_MS = 300000` (`Compilar.MSBuild.pas`:34). After it, the tool kills the process it started (`cmd.exe /c ... MSBuild.exe ...`, :221), adds `[TIMEOUT: Process killed after 300 seconds]` to the output and sets the exit code to -2 (:309-313). With no compiler error parsed, that becomes `build_failed` with the timeout text in `output_message` (`delphi-compiler.dpr`:82, :221-223).
- **The severity word decides the issue type, not the code.** The parser accepts any `[A-Z]\d+` code after `Fatal`, `Error`, `Warning` or `Hint` (`Compilar.Parser.pas`:41); the word sets the type, and an unknown word counts as an error (:150-160). So a warning that MSBuild promotes to `error W1000:` counts as an error, never as a warning.
- **How `output_message` tells the three `build_failed` cases apart** (`delphi-compiler.dpr`:212-236), in this order: exit code -2 = timeout kill; else an existing, fresh binary (`output` set, not stale) = compile and link worked and a later MSBuild step failed; else = the compiler never ran.
- **A CR+LF line end counts as one line break** when the tool splits MSBuild's output (`delphi-compiler.dpr`:55, `Split([sLineBreak, #10])`): `TStringHelper.IndexOfAny` takes the earliest match (`c:\Delphi\Delphi 13\source\rtl\sys\System.SysUtils.pas`:31596), and CR+LF starts one character before its LF.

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

MIT with Commons Clause. See [LICENSE](LICENSE).
