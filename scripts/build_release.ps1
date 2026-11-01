# Construit l'APK de production : clés lues dans env.json, code brouillé (plus difficile à décortiquer).
# Usage (depuis le dossier du projet) :  .\scripts\build_release.ps1
#
# Les fichiers de symboles (build\symbols) servent à relire les messages d'erreur du code brouillé :
# gardez-les en lieu sûr, ne les publiez pas.
$ErrorActionPreference = 'Stop'
if (-not (Test-Path 'env.json')) { throw "env.json introuvable : copiez env.example.json en env.json et remplissez-le." }
flutter build apk --release --dart-define-from-file=env.json --obfuscate --split-debug-info=build\symbols
if ($LASTEXITCODE -ne 0) { throw "La compilation a échoué." }
Write-Host "APK : build\app\outputs\flutter-apk\app-release.apk"
