###############################################################
# 🔒 CONFIGURACIÓN PROGUARD PARA NEXA
# Evita que Flutter, Dio y ForegroundTask eliminen clases críticas
###############################################################

# Mantener todas las clases de Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.embedding.engine.FlutterJNI { *; }

# Mantener todas las clases del foreground task
-keep class com.pravera.flutter_foreground_task.** { *; }

# Mantener clases relacionadas con isolate y callbacks
-keep class your.package.name.SyncService { *; }
-keep class your.package.name.NexaTaskHandler { *; }
-keepclassmembers class your.package.name.** {
    @androidx.annotation.Keep <fields>;
    @androidx.annotation.Keep <methods>;
}
# ⚠️ Reemplaza "your.package.name" por tu nombre real de paquete
# Ejemplo: com.elevatech.nexa

# Mantener clases de plugins comunes
-keep class androidx.lifecycle.DefaultLifecycleObserver
-keep class androidx.lifecycle.ProcessLifecycleOwnerInitializer

# Mantener todas las clases de SharedPreferences y sus modelos
-keep class android.content.SharedPreferences { *; }
-keep class androidx.datastore.preferences.** { *; }

# Mantener modelos JSON y controladores MVC
-keep class nexa.MVC.Models.** { *; }
-keep class nexa.MVC.Controller.** { *; }

# Evitar optimizaciones peligrosas de reflexión (JSON, Dio)
-keepattributes Signature, InnerClasses, EnclosingMethod, RuntimeVisibleAnnotations, RuntimeVisibleParameterAnnotations
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-keepclassmembers class * {
    public <init>(org.json.JSONObject);
}

# Mantener clases de Dio y HTTP client
-keep class okhttp3.** { *; }
-dontwarn okhttp3.**
-keep class okio.** { *; }
-dontwarn okio.**
-keep class retrofit2.** { *; }
-dontwarn retrofit2.**
-keep class com.squareup.okhttp.** { *; }
-dontwarn com.squareup.okhttp.**

# Mantener anotaciones usadas por Dio, Retrofit y JSON
-keepattributes *Annotation*

# Mantener todo lo relacionado con platform channels (Flutter <-> Android)
-keep class io.flutter.plugin.common.** { *; }
-keep class io.flutter.plugin.platform.** { *; }

# Mantener clases usadas en el binding entre Android y Flutter
-keep class io.flutter.view.** { *; }
-keep class io.flutter.FlutterInjector { *; }

# Evitar remover clases necesarias para isolates o callbacks externos
-keepnames class ** { @dartx.* *; }

# Evita warnings de logging o duplicados
-dontwarn java.lang.invoke.*
-dontwarn org.codehaus.mojo.animal_sniffer.*
-dontwarn javax.annotation.**

# No obfuscar el nombre de las clases Flutter ni los entry points
-keepclassmembers class ** {
    @androidx.annotation.Keep <methods>;
    @androidx.annotation.Keep <fields>;
}

# Mantener clases de Google Play Core para evitar errores de R8
-keep class com.google.android.play.** { *; }
-keepclassmembers class com.google.android.play.** { *; }
-dontwarn com.google.android.play.**


