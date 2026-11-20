@echo off
rem Oyun ve Gizlilik Ayarlari - cift tikla. Yonetici izni ister, sonra arayuzu acar.
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
start "" powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0Oyun