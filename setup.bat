@echo off
setlocal EnableExtensions

if "%~1"=="" goto :run_common
if /i "%~1"=="common" goto :run_common
if /i "%~1"=="gba" goto :run_gba
if /i "%~1"=="nds" goto :run_nds
if /i "%~1"=="clean" goto :run_clean

echo Error: Unsupported command "%~1".
echo Usage: setup.bat [common^|gba^|nds^|clean]
exit /b 1

:run_common
call :common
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
if exist "%~dp0tools\arm-none-eabi\bin\arm-none-eabi-gcc.exe" (
    echo [COMMON] arm-none-eabi already present. Skipping setup.
    exit /b 0
)

echo [COMMON] Setting up shared toolchain...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\arm-none-eabi\arm-none-eabi_setup.ps1"
exit /b %errorlevel%

:gba
echo [GBA] Setting up GBA tools...
echo [GBA] Pending implementation...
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
if exist "%~dp0tools\nogba-d\nogba" (
    rmdir /s /q "%~dp0tools\nogba-d\nogba" 2>nul
    echo Removed tools\nogba-d\nogba
)
echo Cleanup complete.
exit /b 0

:end
exit /b %errorlevel%