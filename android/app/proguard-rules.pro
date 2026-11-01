# En version release, R8 retire du code du plugin shared_preferences (utilisé par Supabase pour
# restaurer la session) : « NoSuchMethodError … SharedPreferencesApiRegistrar.getAll » au démarrage,
# et l'appli reste bloquée sur l'écran de lancement.
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keep class kotlin.coroutines.Continuation { *; }
