@echo off
setlocal EnableExtensions

set "ROOT_DIR=%~dp0"
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"

set "TARGET=%~1"
set "ACTION=%~2"

if "%TARGET%"=="" (
    echo Usage: build.bat ^<target^> [clean]
    echo Example: build.bat dummy
    echo          build.bat dummy clean
    exit /b 1
)

if /i not "%TARGET%"=="dummy" (
    echo [ERROR] Unknown target "%TARGET%". Currently supported: dummy
    exit /b 1
)

if not "%ACTION%"=="" if /i not "%ACTION%"=="clean" (
    echo [ERROR] Unknown action "%ACTION%" for target "%TARGET%". Supported: clean
    exit /b 1
)

set "BUILD_TOOLS_BIN=%ROOT_DIR%\tools\build-tools\bin"
set "MSYS2_BASH=%ROOT_DIR%\tools\build-tools\msys64\usr\bin\bash.exe"
set "DKP_UNIX_BASE=/c/Users/danie/Documents/PokeC/tools/build-tools/msys64/opt/devkitpro"
set "PROJECT_DIR_UNIX=/c/Users/danie/Documents/PokeC/src"

if not exist "%MSYS2_BASH%" (
    echo [ERROR] MSYS2 bash not found at "%MSYS2_BASH%".
    exit /b 1
)

if not exist "%BUILD_TOOLS_BIN%\make.exe" (
    echo [ERROR] make.exe not found at "%BUILD_TOOLS_BIN%\make.exe".
    exit /b 1
)

set "MAKE_GOAL="
if /i "%ACTION%"=="clean" set "MAKE_GOAL=clean"

if /i "%ACTION%"=="clean" (
    echo [BUILD] Cleaning target: %TARGET%
) else (
    echo [BUILD] Target: %TARGET%
)
echo [BUILD] Project dir: %PROJECT_DIR_UNIX%

"%MSYS2_BASH%" -lc "export PATH='/c/Users/danie/Documents/PokeC/tools/build-tools/bin:%DKP_UNIX_BASE%/devkitARM/bin:%DKP_UNIX_BASE%/tools/bin:/usr/bin:/bin:'\"$PATH\"; cd '%PROJECT_DIR_UNIX%' && make -f Makefile %MAKE_GOAL%"
exit /b %errorlevel%