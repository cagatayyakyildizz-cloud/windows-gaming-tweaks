@echo off
setlocal
rem Oyun ve Gizlilik Ayarlari - cift tikla. Yonetici izni ister, sonra arayuzu acar.
set "OYUN_BETIK=%~dp0OyunAyarlari.ps1"
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -STA -File ' + [char]34 + $env:OYUN_BETIK + [char]34) } catch {}"
    exit /b
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%OYUN_BETIK%"
