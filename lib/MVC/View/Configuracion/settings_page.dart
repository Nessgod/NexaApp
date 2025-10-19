import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nexa/Services/sync_service.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';

// ===================== CONFIGURACIÓN =====================
class SettingsPage extends StatefulWidget {
  final ThemeMode themeMode;
  final Function(bool) onThemeChanged;
  final bool notificationsEnabled;
  final Function(bool) onNotificationsChanged;

  const SettingsPage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.notificationsEnabled,
    required this.onNotificationsChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _notificationsEnabled;
  bool _boletaNotif = false;
  int _diasRecordatorioPago = 0;
  TimeOfDay? _horaCierrePlanificacion;

  bool _syncEnabled = false; // Estado del servicio foreground
  bool _isServiceRunning = false; // Estado actual de ejecución
  int _syncInterval = 30; // intervalo en segundos
  final TextEditingController _diasController = TextEditingController();
  final SyncService _syncService = SyncService();

  @override
  void initState() {
    super.initState();
    _notificationsEnabled = widget.notificationsEnabled;
    _loadPreferences();
    _loadSyncInterval();
  }

  Future<void> _loadSyncInterval() async {
    final prefs = await SharedPreferences.getInstance();
    _syncInterval = prefs.getInt('sync_interval_seconds') ?? 30;
    setState(() {});
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _diasRecordatorioPago = prefs.getInt('recordatorio_pago_dias') ?? 0;
      _boletaNotif = prefs.getBool('notificacion_boleta') ?? false;
      _syncEnabled = prefs.getBool('sync_auto_enabled') ?? true;
      _diasController.text = _diasRecordatorioPago.toString();
    });

    // Verificar si el servicio está corriendo actualmente
    _isServiceRunning = await FlutterForegroundTask.isRunningService;
    if (_syncEnabled && !_isServiceRunning) {
      await _syncService.start();
    }
    setState(() {});
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('recordatorio_pago_dias', _diasRecordatorioPago);
    await prefs.setBool('notificacion_boleta', _boletaNotif);
    await prefs.setBool('sync_auto_enabled', _syncEnabled);

    if (_horaCierrePlanificacion != null) {
      await prefs.setString(
        'hora_cierre_planificacion',
        '${_horaCierrePlanificacion!.hour}:${_horaCierrePlanificacion!.minute}',
      );
    }

    AppSnackBar.success(context, "Preferencias guardadas correctamente");
  }

  Future<void> _clearPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('recordatorio_pago_dias');
    await prefs.remove('hora_cierre_planificacion');
    await prefs.remove('notificacion_boleta');
    await prefs.remove('sync_auto_enabled');

    setState(() {
      _diasRecordatorioPago = 0;
      _diasController.text = '0';
      _horaCierrePlanificacion = null;
      _boletaNotif = false;
      _syncEnabled = false;
    });

    AppSnackBar.alert(context, "Preferencias limpiadas");
  }

  Future<void> _selectHoraCierre(BuildContext context) async {
    final horaSeleccionada = await showTimePicker(
      context: context,
      initialTime: _horaCierrePlanificacion ?? const TimeOfDay(hour: 18, minute: 0),
    );

    if (horaSeleccionada != null) {
      setState(() {
        _horaCierrePlanificacion = horaSeleccionada;
      });
    }
  }

  Future<void> _toggleSyncService(bool value) async {
    setState(() => _syncEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sync_auto_enabled', value);

    if (value) {
      await _syncService.restart(); // reactiva si fue detenido
      AppSnackBar.success(context, "Sincronización automática activada");
    } else {
      await _syncService.stop();
      AppSnackBar.alert(context, "Sincronización automática detenida");
    }

    _isServiceRunning = await FlutterForegroundTask.isRunningService;
    setState(() {});
  }

  @override
  void dispose() {
    _diasController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final syncService = _syncService;

    Widget sectionTitle(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        );

    final loading = _diasController.text.isEmpty && !_isServiceRunning && _horaCierrePlanificacion == null;
    if (loading) {
      return const _SettingsSkeleton();
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // =================== SINCRONIZACIÓN ===================
        sectionTitle('Sincronización'),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              children: [
                // Estado de conexión + última sync
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                    children: [
                      ValueListenableBuilder<bool>(
                        valueListenable: syncService.connectionNotifier,
                        builder: (_, isConnected, __) => Row(
                          children: [
                            Icon(isConnected ? Icons.wifi : Icons.wifi_off,
                                color: isConnected ? Colors.green : Colors.red),
                            const SizedBox(width: 6),
                            Text(isConnected ? 'Conectado' : 'Sin conexión'),
                          ],
                        ),
                      ),
                      const Spacer(),
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: syncService.lastSyncNotifier,
                        builder: (_, dt, __) {
                          final text = dt == null
                              ? 'Nunca'
                              : '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                          return Row(
                            children: [
                              const Icon(Icons.schedule, size: 18),
                              const SizedBox(width: 6),
                              Text('Última sync: $text'),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),

                SwitchListTile(
                  title: const Text('Sincronización automática'),
                  subtitle: Text(
                    _isServiceRunning
                        ? 'Servicio activo cada ${_syncInterval ~/ 60 > 0 ? '${_syncInterval ~/ 60} min' : '$_syncInterval seg'}'
                        : 'Servicio detenido',
                  ),
                  value: _syncEnabled,
                  onChanged: _toggleSyncService,
                  secondary: Icon(
                    _isServiceRunning ? Icons.sync : Icons.sync_disabled,
                    color: _isServiceRunning ? Colors.green : Colors.grey,
                  ),
                ),

                if (_syncEnabled)
                  Padding(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Intervalo de sincronización',
                            style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade400),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _syncInterval,
                              items: const [
                                DropdownMenuItem(value: 30, child: Text('Cada 30 segundos')),
                                DropdownMenuItem(value: 60, child: Text('Cada 1 minuto')),
                                DropdownMenuItem(value: 180, child: Text('Cada 3 minutos')),
                                DropdownMenuItem(value: 300, child: Text('Cada 5 minutos')),
                              ],
                              onChanged: (nuevoValor) async {
                                if (nuevoValor == null) return;
                                setState(() => _syncInterval = nuevoValor);
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setInt('sync_interval_seconds', nuevoValor);
                                await _syncService.restart();
                                AppSnackBar.alert(
                                  context,
                                  'Intervalo de sincronización: '
                                  '${nuevoValor ~/ 60 > 0 ? '${nuevoValor ~/ 60} min' : '$nuevoValor seg'}',
                                );
                              },
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.sync),
                            label: const Text('Forzar sincronización ahora'),
                            onPressed: () async {
                              try {
                                await syncService.forceRunOnce();
                                final now = DateTime.now();
                                AppSnackBar.success(
                                  context,
                                  'Sincronizado a las ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                                );
                              } catch (e) {
                                AppSnackBar.error(context, 'Error al sincronizar: $e');
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // =================== NOTIFICACIONES ===================
        sectionTitle('Notificaciones'),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Notificaciones'),
                  subtitle: const Text('Activar o desactivar notificaciones push'),
                  value: _notificationsEnabled,
                  onChanged: (value) {
                    setState(() {
                      _notificationsEnabled = value;
                    });
                    widget.onNotificationsChanged(value);
                    if (!value) _boletaNotif = false;
                  },
                  secondary: const Icon(Icons.notifications),
                ),

                if (_notificationsEnabled) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.payment),
                    title: const Text('Recordatorio de pago'),
                    subtitle: const Text('Define en cuántos días se enviará el recordatorio.'),
                    trailing: SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _diasController,
                        decoration: const InputDecoration(
                          hintText: 'Días',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (value) {
                          final dias = int.tryParse(value) ?? 0;
                          setState(() => _diasRecordatorioPago = dias);
                        },
                      ),
                    ),
                  ),

                  ListTile(
                    leading: const Icon(Icons.access_time),
                    title: const Text('Cierre de planificación'),
                    subtitle: Text(
                      _horaCierrePlanificacion == null
                          ? 'No configurado'
                          : 'Hora configurada: ${_horaCierrePlanificacion!.format(context)}',
                    ),
                    trailing: ElevatedButton(
                      onPressed: () => _selectHoraCierre(context),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Elegir hora'),
                    ),
                  ),

                  SwitchListTile(
                    title: const Text('Envío de notificación de boletas'),
                    subtitle: const Text('Activa o desactiva el envío de recordatorios automáticos.'),
                    value: _boletaNotif,
                    onChanged: (value) => setState(() => _boletaNotif = value),
                    secondary: const Icon(Icons.receipt_long),
                  ),

                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.save),
                          label: const Text('Guardar'),
                          onPressed: _savePreferences,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Limpiar'),
                          onPressed: _clearPreferences,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.4),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),

        // =================== ACERCA DE ===================
        sectionTitle('Acerca de'),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Versión de la app'),
            subtitle: Text('1.0.0'),
          ),
        ),
      ],
    );
  }
}

class _SettingsSkeleton extends StatelessWidget {
  const _SettingsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const ShimmerBox(height: 24, width: 160),
        const SizedBox(height: 8),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Column(
              children: [
                ShimmerBox(height: 16, width: 220),
                SizedBox(height: 12),
                ShimmerBox(height: 20, width: 140),
                SizedBox(height: 8),
                ShimmerBox(height: 28, radius: 8),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const ShimmerBox(height: 24, width: 160),
        const SizedBox(height: 8),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Column(
              children: [
                ShimmerBox(height: 20, width: 200),
                SizedBox(height: 12),
                ShimmerBox(height: 44, radius: 8),
                SizedBox(height: 10),
                ShimmerBox(height: 44, radius: 8),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const ShimmerBox(height: 24, width: 160),
        const SizedBox(height: 8),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: const ListTile(
            leading: ShimmerCircle(size: 40),
            title: ShimmerBox(height: 16, width: 160),
            subtitle: ShimmerBox(height: 12, width: 120),
          ),
        ),
      ],
    );
  }
}
