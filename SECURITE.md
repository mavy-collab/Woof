# Sécurité : ce qui est fait dans l'appli, et ce que vous devez régler dans Supabase

## Ce qui est fait dans le code

| Point | Ce qui change |
|---|---|
| Session chiffrée | Le jeton de connexion est stocké dans le coffre du téléphone (Android Keystore / Keychain), plus en clair. `lib/services/secure_storage.dart`. Les utilisateurs déjà connectés devront se reconnecter une fois. |
| Mot de passe oublié | Le lien reçu par e-mail rouvre l'appli (`woof://reset-password`) sur un écran « Nouveau mot de passe ». `lib/screens/new_password.dart`. |
| Anti-robots | Prêt côté appli (Cloudflare Turnstile), **inactif** tant que `CAPTCHA_SITE_KEY` n'est pas dans `env.json`. `lib/widgets/captcha.dart`. |
| Limites des cartes | Les recherches et trajets récents sont mémorisés (5 min) et les appels sont plafonnés à 60 par 10 minutes. `GuardedDirectionsService`. |
| Code brouillé (partiel) | `scripts\build_release.ps1` compile avec brouillage. Flutter signale que des informations de débogage restent lisibles dans la bibliothèque native : le brouillage gêne la lecture du code, il ne l'interdit pas. |

## À régler dans Supabase (je n'y ai pas accès)

Tableau de bord → votre projet.

### 1. Lien « mot de passe oublié » (obligatoire pour qu'il fonctionne)
1. **Authentication → URL Configuration → Redirect URLs** : ajouter `woof://reset-password`.
2. **Authentication → Email Templates → Reset Password** : le message doit contenir `{{ .ConfirmationURL }}`.
3. **Authentication → Sign In / Providers → Email → Email OTP Expiration** : mettre `1800` (30 minutes), pour
   correspondre au texte affiché dans l'appli.

### 2. Règles de mot de passe
**Authentication → Sign In / Providers → Email** : longueur minimale **12**, et si disponible exiger lettres et
chiffres. La protection contre les mots de passe déjà piratés (« Prevent use of leaked passwords ») est réservée
aux offres payantes : à activer au passage à l'offre Pro.

### 3. Protection anti-robots (CAPTCHA)
Sans elle, quelqu'un peut créer des milliers de faux comptes.
1. Compte gratuit sur **dash.cloudflare.com** → *Turnstile* → *Add widget* : vous obtenez une **clé du site**
   (publique) et une **clé secrète**.
2. Supabase : **Authentication → Attack Protection → Enable CAPTCHA protection** → fournisseur *Turnstile* →
   coller la **clé secrète**.
3. Dans `env.json`, ajouter `"CAPTCHA_SITE_KEY": "<clé du site>"`, puis recompiler.
4. **Important : activez les deux côtés ensemble.** Si Supabase l'exige et que l'appli n'a pas la clé du site (ou
   l'inverse), toutes les inscriptions et connexions échouent.

Pour essayer sans risque, Cloudflare fournit des clés de test qui valident toujours :
clé du site `1x00000000000000000000AA`, clé secrète `1x0000000000000000000000000000000AA`.

Limite : l'écran de vérification est chargé depuis l'adresse `https://localhost`. Pour une clé de production,
ajoutez `localhost` dans les domaines autorisés du widget Turnstile, ou hébergez une petite page sur votre
domaine (plus strict).

### 4. Envoi des e-mails (SMTP) et limites
1. **Authentication → SMTP Settings** : votre propre service (Resend, Brevo…), avec un **domaine à vous** dont
   les enregistrements **SPF, DKIM et DMARC** sont validés chez le fournisseur (sinon les messages finissent en
   indésirables ou sont refusés).
2. **Authentication → Rate Limits** : fixer des plafonds raisonnables pour « e-mails envoyés par heure »,
   « inscriptions et connexions par adresse IP » et « tentatives de vérification de code ». Valeurs de départ
   prudentes : 30 e-mails/heure au début, 30 inscriptions/connexions par heure et par IP.
3. Ne jamais utiliser un mot de passe de messagerie personnelle comme mot de passe SMTP : créer une clé
   d'envoi dédiée, révocable.

## Compiler pour la production

```
.\scripts\build_release.ps1
```
Gardez le dossier `build\symbols` (il permet de relire les erreurs d'une version brouillée) ; ne le publiez pas.

## Pas encore fait (hors de cette étape)
Signature de l'appli avec votre propre clé, identifiant d'application définitif, `allowBackup`, textes légaux,
suppression de compte complète (fichiers vidéo inclus), fonction serveur pour les clés de cartes payantes.
