@echo off
title Installation du serveur Cobblemon
if not exist "%~dp0fichiers\installer.ps1" (
  echo.
  echo  Fichiers introuvables. Fais d'abord un clic droit sur le .zip, puis "Extraire tout".
  echo  Ensuite, relance ce fichier depuis le dossier extrait.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0fichiers\installer.ps1"
echo.
pause
