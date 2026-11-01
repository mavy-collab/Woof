# Connecter Woof à Supabase (base de données + comptes)

Sans clés, l'appli tourne en **mode démo** (rien n'est enregistré). Avec tes clés, elle utilise un vrai
serveur : comptes, code de vérification par e-mail, profil, favoris et historique des balades.

## 1. Sur ton ordinateur (une seule fois)

Active le **mode développeur de Windows** (nécessaire aux paquets natifs de Flutter) :
`Paramètres → Système → Espace développeurs → Mode développeur : Activé`
(ou lance `start ms-settings:developers`). Puis, dans le dossier du projet : `flutter pub get`.

## 2. Créer le projet Supabase

1. Compte gratuit sur **supabase.com** → **New project**.
2. Région proche de tes utilisateurs (Paris ou Francfort pour la France), nom `woof`.
3. Mot de passe de la base : génère-en un solide et garde-le dans un gestionnaire de mots de passe
   (l'appli n'en a pas besoin).

## 3. Créer les tables et la sécurité

**SQL Editor → New query** → colle tout le contenu de [`supabase/schema.sql`](supabase/schema.sql) → **Run**.
Tu dois voir « Success ». Dans **Table Editor** apparaissent `profiles`, `favorites`, `trips`.

Ce script active aussi la sécurité par ligne (RLS) : chaque utilisateur ne voit que ses propres données,
et personne n'y accède sans être connecté.

## 4. Régler les comptes (Authentication)

| Où | Réglage |
|---|---|
| Sign In / Providers → **Email** | activé ; **Confirm email : activé** (sinon il n'y a pas de code à saisir) |
| Même page, longueur minimale du mot de passe | **12** (comme l'appli) |
| **Email Templates → Confirm signup** | le message doit contenir `{{ .Token }}` (c'est le code à 6 chiffres) |

Exemple de modèle « Confirm signup » :

```
Sujet : Votre code Woof
Corps : Bonjour ! Votre code de vérification Woof est : {{ .Token }}
        Il expire dans 10 minutes. Si ce n'est pas vous, ignorez ce message.
```

## 5. Récupérer les deux valeurs (et seulement celles-ci)

**Project Settings → API** (ou **API Keys**) :
- **Project URL** (`https://xxxx.supabase.co`)
- la clé **publique** : « publishable key » (`sb_publishable_…`) ou, sur les anciens projets, la clé **anon**.

> ⚠️ N'utilise **jamais** la clé secrète / `service_role` dans l'appli ni dans une discussion :
> elle ouvre toutes les données. La clé publique, elle, peut être dans l'appli : c'est la sécurité par ligne
> (étape 3) qui protège les données.

## 6. Donner les clés à l'appli

1. Copie `env.example.json` en `env.json` (même dossier) et remplis les deux valeurs.
   `env.json` est ignoré par Git : ne le publie jamais.
2. Lance l'appli :

```
flutter run --dart-define-from-file=env.json
```

3. Version téléphone (APK) :

```
flutter build apk --release --dart-define-from-file=env.json
```

En bas des écrans, la mention « Mode démo » disparaît quand la connexion est active.

## 7. Vérifier que ça marche

1. Crée un compte dans l'appli → tu reçois un e-mail avec un code → saisis-le.
2. **Authentication → Users** : ton compte apparaît. **Table Editor → profiles** : ta ligne aussi
   (prénom, compagnon choisi).
3. Termine une balade démo → une ligne dans `trips`. « Enregistrer ce lieu » → une ligne dans `favorites`.
4. Ferme et rouvre l'appli : tu es reconnecté automatiquement.

## Ce qui reste à faire avant de publier

- **Envoi des e-mails** : l'envoi intégré à Supabase est très limité (quelques e-mails par heure) et ne convient
  que pour tester. Branche ton propre service (Resend, Brevo…) dans *Authentication → SMTP Settings*.
- **Mot de passe oublié** : l'e-mail part, mais le lien ne rouvre pas encore l'appli (il faut configurer un
  lien profond / *deep link* et une page « nouveau mot de passe »). À faire dans une prochaine étape.
- **Déconnexion et suppression de compte** : la fonction SQL `delete_my_account()` existe déjà ; il faut
  encore un écran « Profil » pour s'y connecter (droit à l'effacement, RGPD).
- **Connexion Google** : à configurer (identifiants Google Cloud) quand tu voudras l'ajouter.
- **Textes légaux** : conditions d'utilisation et politique de confidentialité à rédiger (relecture juridique).
