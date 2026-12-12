@echo off
rem Opens the setup with questions. Bypass is valid only for this run; the PC setting does not change.
rem Abre a preparacao com perguntas. O Bypass vale so para esta execucao; a configuracao do PC nao muda.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Setup.ps1" -Interactive %*
pause
