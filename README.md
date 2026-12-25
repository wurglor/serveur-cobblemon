# Serveur Cobblemon

**Pour jouer : [ouvre le site](https://wurglor.github.io/serveur-cobblemon/) et télécharge `Jouer.bat`.**

Le fichier installe le jeu, Java et les mods, demande la connexion au compte Microsoft une seule fois, puis rejoint le serveur. Il faut Windows 10 ou 11 et un compte Minecraft Java.

## Pour la personne qui tient le serveur

- **Adresse :** mets l'adresse playit.gg dans `serveur.json`, à la ligne `adresse`. Les joueurs la reçoivent au lancement suivant, sans rien réinstaller.
- **Nouveau joueur :** dans la fenêtre du serveur, tape `whitelist add Pseudo`.
- **Nouvelle version de Cobblemon :** change `version`, `url` et `sha512` dans `serveur.json`, et mets la même version de Cobblemon sur le serveur.
- **Installer le serveur sur un autre PC :** copie le dossier `hebergeur`, lance `1-INSTALLER.bat`, puis `2-LANCER-LE-SERVEUR.bat`.

## Ce que fait Jouer.bat

Il crée `%LOCALAPPDATA%\ServeurCobblemon` et un raccourci sur le Bureau, sans droits administrateur. Il télécharge [Prism Launcher](https://prismlauncher.org) depuis GitHub et les mods depuis Modrinth, en vérifiant l'empreinte de chaque fichier. La connexion se fait chez Microsoft, le script ne voit jamais le mot de passe.

Projet de fans, sans lien avec Mojang, Microsoft ou l'équipe de Cobblemon.
