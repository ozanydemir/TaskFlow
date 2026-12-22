@echo off
rem OZI kalite kapisi: ayni klasordeki ozi-gate.ps1'i Windows PowerShell ile baslatir ve cikis kodunu dondurur.
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0ozi-gate.ps1" %*
exit /b %ERRORLEVEL%
