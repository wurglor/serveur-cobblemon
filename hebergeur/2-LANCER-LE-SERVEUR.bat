@echo off
title Serveur Cobblemon - tape stop pour arreter proprement
if not exist "%~dp0serveur\fabric-server.jar" goto absent
if not exist "%~dp0java\bin\java.exe" goto absent
cd /d "%~dp0serveur"
set "RAM=6"
if exist ram.txt set /p RAM=<ram.txt
echo.
echo  Demarrage avec %RAM% Go de RAM. Le premier lancement prend quelques minutes.
echo  Le serveur est pret quand tu vois : Done
echo  Pour l'arreter : tape stop puis Entree. Ne ferme pas la fenetre avec la croix.
echo.
"%~dp0java\bin\java.exe" -Xms2G -Xmx%RAM%G -jar fabric-server.jar nogui
echo.
echo  Le serveur est arrete.
pause
exit /b
:absent
echo.
echo  Le serveur n'est pas installe. Lance d'abord 1-INSTALLER.bat.
echo.
pause
exit /b 1
