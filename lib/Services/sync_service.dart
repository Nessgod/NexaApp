import 'dart:async';
import 'dart:io';
import 'package:background_fetch/background_fetch.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:nexa/MVC/Controller/permission_controller.dart';
import 'package:nexa/MVC/Controller/usuario_controller.dart';
import 'package:nexa/MVC/Controller/equipo_controller.dart';
import 'package:nexa/MVC/Controller/equipo_usuario_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final ValueNotifier<bool> connectionNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<DateTime?> lastSyncNotifier = ValueNotifier<DateTime?>(null);
  Timer? _iosTimer;

  /// Inicializa según la plataforma
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final syncInterval = prefs.getInt('sync_interval_seconds') ?? 30;
    // Cargar última sincronización persistida
    final lastSyncIso = prefs.getString('last_sync_at');
    if (lastSyncIso != null && lastSyncIso.isNotEmpty) {
      try {
        lastSyncNotifier.value = DateTime.parse(lastSyncIso).toLocal();
      } catch (_) {}
    }

    if (Platform.isAndroid) {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'nexa_sync_channel',
          channelName: 'Nexa Sincronización',
          channelDescription:
              'Mantiene la app sincronizada cada $syncInterval segundos.',
          channelImportance: NotificationChannelImportance.LOW,
          priority: NotificationPriority.LOW,
        ),
        iosNotificationOptions: const IOSNotificationOptions(
          showNotification: true,
          playSound: false,
        ),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(syncInterval * 1000),
          autoRunOnBoot: true,
          autoRunOnMyPackageReplaced: true,
          allowWakeLock: true,
          allowWifiLock: true,
        ),
      );
    }
  }

  /// Solicita permisos según la plataforma
  Future<void> requestPermissions() async {
    if (Platform.isAndroid) {
      final notificationPermission =
          await FlutterForegroundTask.checkNotificationPermission();
      if (notificationPermission != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }

      if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
    }
  }

  /// Inicia la sincronización (Foreground en Android / BackgroundFetch en iOS)
  Future<void> start() async {
    await requestPermissions();
    await initialize();

    // Estado inicial de conectividad
    try {
      final initial = await Connectivity().checkConnectivity();
      connectionNotifier.value = initial.isNotEmpty && !initial.contains(ConnectivityResult.none);
    } catch (_) {}

    // Escucha cambios (compatibilidad v6/v7 de connectivity_plus)
    Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final hasNetwork = results.isNotEmpty && !results.contains(ConnectivityResult.none);
      connectionNotifier.value = hasNetwork;
    });

    if (Platform.isAndroid) {
      await FlutterForegroundTask.startService(
        serviceId: 1001,
        notificationTitle: 'Nexa sincronizando',
        notificationText: 'Monitoreando datos periódicamente',
        notificationButtons: const [
          NotificationButton(id: 'detener', text: 'Detener'),
        ],
        notificationInitialRoute: '/',
        callback: startSyncCallback,
      );
    } else if (Platform.isIOS) {
      // En iOS usa BackgroundFetch con intervalo configurable (mínimo 15 min)
      final prefs = await SharedPreferences.getInstance();
      final seconds = prefs.getInt('sync_interval_seconds') ?? 30;
      final minutes = (seconds / 60).ceil();
      final minFetchInterval = minutes < 15 ? 15 : minutes;

      await BackgroundFetch.configure(
        BackgroundFetchConfig(
          minimumFetchInterval: minFetchInterval,
          stopOnTerminate: false,
          enableHeadless: true,
          startOnBoot: true,
          requiredNetworkType: NetworkType.ANY,
        ),
        (String taskId) async {
          await _performSyncIfEnabled();
          BackgroundFetch.finish(taskId);
        },
        (String taskId) async {
          BackgroundFetch.finish(taskId);
        },
      );
    }
  }

  /// Detiene la sincronización
  Future<void> stop() async {
    if (Platform.isAndroid) {
      await FlutterForegroundTask.stopService();
    } else if (Platform.isIOS) {
      _iosTimer?.cancel();
      _iosTimer = null;
      try {
        await BackgroundFetch.stop();
      } catch (_) {}
    }
  }

  /// Reinicia el servicio
  Future<void> restart() async {
    await stop();
    await start();
  }

  /// Ejecución manual inmediata
  Future<void> runOnce() async {
    await _performSyncIfEnabled();
  }

  /// Ejecución manual inmediata (ignora ajustes de auto-sync)
  Future<void> forceRunOnce() async {
    await _performSync();
  }

  /// Verifica si está habilitada la sincronización antes de ejecutar
  static Future<void> _performSyncIfEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final autoSyncEnabled = prefs.getBool('sync_auto_enabled') ?? true;

      if (!autoSyncEnabled) {
        debugPrint('Sincronización automática deshabilitada.');
        return;
      }

      await _performSync();
    } catch (e, stackTrace) {
      debugPrint('Error al verificar sincronización: $e');
      debugPrint(stackTrace.toString());
    }
  }

  /// Lógica principal de sincronización
  static Future<void> _performSync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usuarioId = prefs.getInt('usuario_id') ?? 0;
      if (usuarioId == 0) return;

    final usuarioCtrl = UsuarioController();
    final permisoCtrl = PermissionController();
    final equipoCtrl = EquipoController();
    final equipoUsuarioCtrl = EquipoUsuarioController();

    await usuarioCtrl.syncUsuariosPendientes();
    await permisoCtrl.syncMenuFuncionPendientes();
    await equipoCtrl.syncEquiposPendientes();
    await equipoUsuarioCtrl.syncRelacionesPendientes();

    await equipoUsuarioCtrl.syncElementosEliminados();

      final now = DateTime.now();
      // Persistir y notificar última sincronización
      await prefs.setString('last_sync_at', now.toIso8601String());
      try {
        SyncService._instance.lastSyncNotifier.value = now.toLocal();
      } catch (_) {}
      debugPrint('Sincronización ejecutada ${now.hour}:${now.minute}');
    } catch (e) {
      debugPrint('Error en sincronización: $e');
    }
  }
}

/// Callback global requerido (Android)
@pragma('vm:entry-point')
void startSyncCallback() {
  FlutterForegroundTask.setTaskHandler(NexaTaskHandler());
}

/// TaskHandler personalizado (solo Android)
class NexaTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) async {
    await SyncService._performSyncIfEnabled();

    final localTime = timestamp.toLocal();
    final hora = localTime.hour.toString().padLeft(2, '0');
    final minuto = localTime.minute.toString().padLeft(2, '0');

    FlutterForegroundTask.updateService(
      notificationTitle: 'Nexa sincronizando...',
      notificationText: 'Última actualización: $hora:$minuto',
    );
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onNotificationButtonPressed(String id) async {
    if (id == 'detener') {
      await FlutterForegroundTask.stopService();
    }
  }

  @override
  void onNotificationPressed() {
    FlutterForegroundTask.launchApp();
  }

  @override
  void onNotificationDismissed() {}
}
