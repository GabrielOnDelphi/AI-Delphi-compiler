@echo off
setlocal enabledelayedexpansion
prompt $p
cls

echo Hint: Build without TESTINSIGHT to enable console output

REM NOTE TO CLAUDE! Do not kill the program! Beep me instead!
REM NOTE TO CLAUDE! When compiling put the dcus in Win32_Debug folder
REM NOTE TO CLAUDE! Documentation for MsBuild for Delphi: https://docwiki.embarcadero.com/RADStudio/Athens/en/Building_a_Project_Using_an_MSBuild_Command
REM NOTE TO CLAUDE! Invoke from PowerShell tool: cmd /c Build.cmd
REM NOTE TO CLAUDE! Invoke from Bash tool:       cmd //c Build.cmd   (double slash escapes MSYS path mangling)
REM NOTE TO CLAUDE! Do NOT translate this script into bash or PowerShell - keep it as .cmd.

call "c:\Delphi\Delphi 13\bin\rsvars.bat"

set "MSBuild=c:\Windows\Microsoft.NET\Framework64\v4.0.30319\MSBuild.exe"
set "LogFile=c:\Delphi\AI Delphi compiler\Temp\delphi-compiler_build.log"
if not exist "c:\Delphi\AI Delphi compiler\Temp\" mkdir "c:\Delphi\AI Delphi compiler\Temp"
set "Project1=c:\Delphi\AI Delphi compiler\delphi-compiler.dproj"

if not exist "!Project1!" (
    echo.
    echo ERROR: Project file not found: !Project1!
    exit /b 1
)

REM The build writes delphi-compiler.exe into this folder (DCC_ExeOutput = .\), and MSBuild's Clean deletes it first.
REM While another session is compiling, that exe is RUNNING: Windows refuses to overwrite or delete it, but lets it be renamed.
REM So move it aside first - the running copy keeps working under its new name. (Tested 2026-09-10.)
set "Exe=c:\Delphi\AI Delphi compiler\delphi-compiler.exe"
set "OldExe=c:\Delphi\AI Delphi compiler\delphi-compiler.old.exe"
if exist "!OldExe!" "c:\AI\Tools\System\RecycleBin.exe" "!OldExe!" >nul 2>&1
if exist "!OldExe!" (
    echo.
    echo ERROR: !OldExe! is still running - a compile from an earlier swap has not finished.
    echo Wait and run this script again. Do not kill it.
    exit /b 1
)
if exist "!Exe!" ren "!Exe!" "delphi-compiler.old.exe"

echo Build started %time% > "!LogFile!"
echo.
echo Compiling !Project1! ...
echo === !Project1! === >> "!LogFile!"

"!MSBuild!" "!Project1!" /t:Clean;Build /p:platform=Win32 /p:Config=Release >> "!LogFile!" 2>&1

if errorlevel 1 (
    echo Exit code: !errorlevel! >> "!LogFile!"
    REM Put the previous, working compiler back so a failed build never leaves the machine without one
    if not exist "!Exe!" if exist "!OldExe!" ren "!OldExe!" "delphi-compiler.exe"
    echo.
    echo BUILD FAILED
    echo See !LogFile! for details
    exit /b 1
)

echo Build finished %time% >> "!LogFile!"
echo Exit code: 0 >> "!LogFile!"

echo.
echo BUILD OK