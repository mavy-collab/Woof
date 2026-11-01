# Brancher de vraies cartes (lieux, itinéraire à pied, carte)

Trois modes, choisis dans `env.json` :

| Mode | Réglage | Coût |
|---|---|---|
| **OpenStreetMap** | `"MAPS_PROVIDER": "osm"` | Gratuit, ni compte ni clé |
| **Google Maps** | `"GOOGLE_MAPS_KEY": "AIza..."` (prioritaire sur OSM) | Facturation Google (carte bancaire) |
| Démo | rien | Lieux factices et carte dessinée |

Après tout changement de `env.json`, **arrêter complètement l'appli** et relancer :
`flutter run --dart-define-from-file=env.json`

## Position GPS

Avec OpenStreetMap ou Google, l'appli demande la localisation (écran « Avant de partir », ou au besoin sur
l'écran de destination) et utilise votre **position réelle** pour le départ, les lieux proches et le point
bleu sur la carte (suivi continu pendant la balade). Sans autorisation, elle retombe sur l'Odéon (Paris) et
l'écran de destination l'indique ; toucher la ligne « Départ » relance la lecture.

**Sur l'émulateur Android**, la position par défaut est en Californie : dans la barre latérale de l'émulateur,
`⋯ → Location`, entrez une adresse ou des coordonnées, puis **Set location**. Les lieux et l'itinéraire se
recalculent depuis ce point.

Limite actuelle : les chiffres de la balade (minutes restantes, feu rouge, arrivée) restent simulés ; seuls
la carte et le point de position sont réels.

## OpenStreetMap (par défaut ici)

- Recherche : Nominatim. Lieux proches (liste de départ) : Overpass. Itinéraire piéton : routeur FOSSGIS.
  Carte : tuiles `tile.openstreetmap.org` avec `flutter_map`.
- La recherche part **à la validation** (touche Entrée du clavier), pas à chaque lettre : c'est une règle
  d'usage de Nominatim.
- Ce sont des **serveurs communautaires** : parfaits pour tester, mais leur usage est limité (environ 1 requête
  par seconde, pas d'usage intensif). Avant une vraie publication, passer à un hébergeur de cartes
  (Google, Mapbox, MapTiler…) ou héberger soi-même.
- La mention « © contributeurs OpenStreetMap » sur la carte est obligatoire : ne pas la retirer.

## Google Maps

Sans clé Google, l'appli n'utilise pas ces API. Avec une clé, elle utilise :

| Fonction | API Google | Où dans le code |
|---|---|---|
| Recherche de lieux + distance à pied | **Places API (New)** | `GoogleDirectionsService.search` |
| Itinéraire piéton (tracé, durée) | **Routes API** | `GoogleDirectionsService.route` |
| Carte affichée | **Maps SDK for Android** | `lib/widgets/real_map.dart` |

## 1. Créer la clé

1. **console.cloud.google.com** → créer un projet `woof`.
2. **Facturation** : associer un compte de facturation (carte bancaire exigée par Google).
   Un crédit gratuit mensuel couvre largement des tests.
3. **API et services → Bibliothèque** : activer les trois API ci-dessus.
4. **API et services → Identifiants → Créer des identifiants → Clé API**.
5. **Restreindre la clé** (obligatoire, sinon quiconque la trouve dépense à votre place) :
   *Restrictions relatives aux API* → cocher uniquement **Places API (New)**, **Routes API**
   et **Maps SDK for Android**.
6. **Budget** : *Facturation → Budgets et alertes* → créer une alerte (par exemple 10 €).

## 2. Donner la clé à l'appli

Dans `env.json` (ignoré par Git), ajouter :

```json
"GOOGLE_MAPS_KEY": "AIza..."
```

Puis **arrêter complètement l'appli** et relancer (la clé est lue à la compilation, aussi côté Android) :

```
flutter run --dart-define-from-file=env.json
```

## 3. Vérifier

1. Écran « Votre destination » : les lieux réels autour de l'Odéon remplacent les 3 lieux factices.
2. Écran « Votre itinéraire » : la vraie carte Google s'affiche avec le tracé vert.
3. Si la carte reste grise : la clé n'autorise pas **Maps SDK for Android**, ou la facturation n'est pas activée.
4. Si la recherche affiche « clé Maps refusée » : **Places API (New)** ou **Routes API** n'est pas activée.

## Limites actuelles

- Le **point de départ est fixe** (Odéon, Paris), constante `startPoint` dans
  `lib/services/directions_service.dart`. Le GPS réel est l'étape suivante.
- Le guidage est toujours **simulé** le long du vrai tracé.
- **Android seulement** : pour iOS, il faudra ajouter la clé dans `AppDelegate.swift`.
- **Sécurité** : une clé dans l'appli peut être extraite d'un APK. Pour la publication, passer par une
  fonction serveur (Supabase Edge Function) qui garde la clé secrète et limite les appels par utilisateur.
  Les appels web (Places, Routes) ne peuvent pas être restreints à votre appli Android, d'où cette étape.
