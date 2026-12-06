@echo off
setlocal EnableExtensions

if "%~1"=="" goto :run_common
if /i "%~1"=="-help" goto :show_help
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="help" goto :show_help
if /i "%~1"=="/?" goto :show_help
if /i "%~1"=="common" goto :run_common
if /i "%~1"=="arm-none-eabi" goto :run_arm_eabi
if /i "%~1"=="build-tools" goto :run_build_tools
if /i "%~1"=="devkitpro" goto :run_devkitpro
if /i "%~1"=="libgba" goto :run_libgba
if /i "%~1"=="gba" goto :run_gba
if /i "%~1"=="nds" goto :run_nds
if /i "%~1"=="clean" goto :run_clean

echo Error: Unsupported command "%~1".
echo Run "setup.bat -help" to see available commands.
exit /b 1

:show_help
echo Usage: setup.bat [command]
echo.
echo Commands and values:
echo   (none) / common   Installs shared build dependencies (arm-none-eabi and build-tools) if missing.
echo   arm-none-eabi     Installs only xPack GNU Arm Embedded GCC into tools\arm-none-eabi.
echo   build-tools       Installs only xPack Windows Build Tools (make, rm, etc.) into tools\build-tools.
echo   devkitpro         Downloads devkitarm-rules, devkitarm-crtls and sys/iosupport.h into tools\devkitpro.
echo   libgba            Ensures common tools and devkitpro exist, then sets up libgba into lib\libgba.
echo   gba               Ensures common tools exist and runs the GBA setup routine (includes devkitpro and libgba).
echo   nds               Ensures common tools exist and runs the NDS setup routine (pending).
echo   clean             Removes extracted/built tool and library files while preserving setup scripts and patches.
echo   -help             Displays this help message (also supports --help, help, and /?).
exit /b 0

:run_common
call :common
goto :end

:run_arm_eabi
call :setup_arm_eabi
goto :end

:run_build_tools
call :setup_build_tools
goto :end

:run_devkitpro
call :setup_devkitpro
goto :end

:run_libgba
call :common
if errorlevel 1 goto :end
call :setup_libgba
goto :end

:run_gba
call :common
if errorlevel 1 goto :end
call :gba
goto :end

:run_nds
call :common
if errorlevel 1 goto :end
call :nds
goto :end

:run_clean
call :clean
goto :end

:: ==========================================
:: Subroutines
:: ==========================================

:common
call :setup_arm_eabi
if errorlevel 1 exit /b %errorlevel%

call :setup_build_tools
if errorlevel 1 exit /b %errorlevel%

exit /b 0

:setup_arm_eabi
if exist "%~dp0tools\arm-none-eabi\bin\arm-none-eabi-gcc.exe" (
    echo [ARM-NONE-EABI] Already present. Skipping setup.
    exit /b 0
)

echo [ARM-NONE-EABI] Setting up shared toolchain...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\arm-none-eabi\arm-none-eabi_setup.ps1"
exit /b %errorlevel%

:setup_build_tools
if exist "%~dp0tools\build-tools\bin\make.exe" (
    echo [BUILD-TOOLS] Already present. Skipping setup.
    exit /b 0
)

echo [BUILD-TOOLS] Setting up build tools...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build-tools\build-tools_setup.ps1"
exit /b %errorlevel%

:setup_devkitpro
if exist "%~dp0tools\devkitpro\newlib-src\newlib\configure" (
    echo [DEVKITPRO] Already present. Skipping setup.
    exit /b 0
)

echo [DEVKITPRO] Setting up devkitPro files...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\devkitpro\devkitpro_setup.ps1"
exit /b %errorlevel%

:setup_libgba
call :setup_devkitpro
if errorlevel 1 exit /b %errorlevel%

if exist "%~dp0lib\libgba\lib\libgba.a" (
    echo [LIBGBA] Already present. Skipping setup.
    exit /b 0
)

echo [LIBGBA] Setting up libgba...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0lib\libgba\libgba_setup.ps1"
exit /b %errorlevel%

:gba
echo [GBA] Setting up GBA tools...
call :setup_libgba
if errorlevel 1 exit /b %errorlevel%
exit /b 0

:nds
echo [NDS] Setting up NDS tools...
echo [NDS] Pending implementation...
exit /b 0

:clean
echo [CLEAN] Removing downloaded tools...
if exist "%~dp0tools\arm-none-eabi" (
    for /d %%D in ("%~dp0tools\arm-none-eabi\*") do (
        rmdir /s /q "%%D" 2>nul
    )
    for %%F in ("%~dp0tools\arm-none-eabi\*") do (
        if /i not "%%~nxF"=="arm-none-eabi_setup.ps1" (
            del /f /q "%%F" 2>nul
        )
    )
    echo Cleaned extracted content in tools\arm-none-eabi (preserved arm-none-eabi_setup.ps1)
)
if exist "%~dp0tools\build-tools" (
    for /d %%D in ("%~dp0tools\build-tools\*") do (
        rmdir /s /q "%%D" 2>nul
    )
    for %%F in ("%~dp0tools\build-tools\*") do (
        if /i not "%%~nxF"=="build-tools_setup.ps1" (
            del /f /q "%%F" 2>nul
        )
    )
    echo Cleaned extracted content in tools\build-tools (preserved build-tools_setup.ps1)
)
if exist "%~dp0tools\devkitpro" (
    for /d %%D in ("%~dp0tools\devkitpro\*") do (
        rmdir /s /q "%%D" 2>nul
    )
    for %%F in ("%~dp0tools\devkitpro\*") do (
        if /i not "%%~nxF"=="devkitpro_setup.ps1" (
            del /f /q "%%F" 2>nul
        )
    )
    echo Cleaned extracted content in tools\devkitpro (preserved devkitpro_setup.ps1)
)
if exist "%~dp0lib\libgba" (
    for /d %%D in ("%~dp0lib\libgba\*") do (
        rmdir /s /q "%%D" 2>nul
    )
    for %%F in ("%~dp0lib\libgba\*") do (
        if /i not "%%~nxF"=="libgba_setup.ps1" if /i not "%%~nxF"=="libgba-makefile.patch" (
            del /f /q "%%F" 2>nul
        )
    )
    echo Cleaned extracted/built content in lib\libgba (preserved libgba_setup.ps1 and libgba-makefile.patch)
)
if exist "%~dp0tools\nogba-d\nogba" (
    rmdir /s /q "%~dp0tools\nogba-d\nogba" 2>nul
    echo Removed tools\nogba-d\nogba
)
echo Cleanup complete.
exit /b 0

:end
exit /b %errorlevel%