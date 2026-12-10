# Kaddug Seriñ Saam Mbay

Application mobile et site web consacrés aux enseignements de Seriñ Saam Mbay :
écoute des enseignements audio, lecture du Coran, Xassida, Kourouss (tasbih)
et biographie. Une interface d'administration permet de gérer tout le contenu.

- Site : https://kaddugserignesaam.com
- Android : [Google Play](https://play.google.com/store/apps/details?id=com.kaaduk.serignesaammbaye)

## Fonctionnalités

**Auditeurs** (sans compte)
- Enseignements audio : catégories, recherche, lecteur avec file de lecture,
  vitesse, minuteur de sommeil, lecture en arrière-plan et sur l'écran verrouillé.
- Favoris, historique et reprise de la lecture, téléchargements hors ligne.
- Coran : texte arabe en Hafs et en Warsh, mise en page Mushaf, traduction
  française (Hamidullah), récitation par verset ou par sourate, marque-pages,
  téléchargement des récitations.
- Xassida : lecteur PDF intégré, mode nuit, reprise à la dernière page.
- Kourouss : compteur de dhikr avec objectif, son et vibration, historique.
- Notifications d'annonces (push Firebase et Supabase Realtime).
- Partage d'un audio par un lien qui ouvre l'application (Android App Links),
  ou une page web de repli.

**Administration** (web)
- Audios, catégories, Xassida, liens du Coran, annonces et notifications.
- Paramètres : biographie, contact, partage, politique de confidentialité, dons.
- Rôles et permissions, journal des actions, 2FA (TOTP) pour l'administrateur
  principal, déconnexion après inactivité.

## Architecture

- **Flutter** pour Android, iOS et le web, avec une seule base de code. Le
  site public et l'administration sont la même application web.
- **Supabase** : base PostgreSQL protégée par RLS, authentification des
  administrateurs, stockage des fichiers, Realtime et Edge Functions.
- **Riverpod** pour l'état, **go_router** pour la navigation.
- **Hive** pour les données locales des auditeurs : favoris, historique,
  téléchargements et compteurs. Aucune donnée d'écoute ne quitte l'appareil.
- **just_audio** pour les enseignements et le Coran, **audioplayers** pour le
  clic du Kourouss.
- **Firebase Cloud Messaging** pour les notifications push sur Android.

```
lib/
  core/        constantes, thème, routeur, services (Supabase, audio,
               téléchargements, notifications, stockage local, Coran)
  models/      modèles de données
  providers/   état Riverpod
  screens/     écrans par fonctionnalité, dont admin/
  widgets/     composants partagés
supabase/
  schema.sql, schema_v2.sql … schema_v10.sql   schéma et migrations
  functions/send-push/                         envoi des notifications push
web/           pages du site (liens audio, App Links, redirections)
test/          tests de mise en page et de téléchargement
```

## Installation

Prérequis : [Flutter](https://docs.flutter.dev/get-started/install) (SDK Dart 3.3
ou plus) et un projet [Supabase](https://supabase.com).

1. Installer les dépendances :
   ```
   flutter pub get
   ```
2. Base de données : dans l'éditeur SQL de Supabase, exécuter
   `supabase/schema.sql`, puis les migrations `schema_v2.sql` à
   `schema_v10.sql` dans l'ordre.
3. Configuration : copier `.env.example` vers `app.env` et renseigner
   `SUPABASE_URL` et `SUPABASE_ANON_KEY`. Le fichier n'est pas versionné.
4. Premier administrateur : créer l'utilisateur dans Supabase Auth, puis
   l'ajouter à la table `admins` avec le rôle `principal` (requête en fin de
   `supabase/schema.sql`).
5. Lancer l'application :
   ```
   flutter run
   ```

Notifications push : déployer `supabase/functions/send-push` et le relier par
un Database Webhook aux insertions dans la table `notifications`.

## Tests

```
flutter test
```

`test/quran_audio_downloads_test.dart` télécharge réellement une sourate et
nécessite une connexion.

## Déploiement

- **Android** : `flutter build appbundle --release`, puis envoi sur la Play
  Console. La signature utilise `android/key.properties`, non versionné.
- **iOS** : compilation et envoi sur TestFlight par Codemagic
  (`codemagic.yaml`).
- **Web** : `flutter build web --release`, puis déploiement sur Cloudflare
  Pages : `kaddug-app` pour le site public (kaddugserignesaam.com) et
  `kaaduk-admin` pour l'administration. Les règles de `web/_redirects`
  servent les liens audio partagés et le fichier de vérification des App
  Links.
