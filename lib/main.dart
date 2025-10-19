import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:nexa/MVC/Controller/sabana_datos_controller.dart';
import 'package:nexa/MVC/Models/menufuncion.dart';
import 'package:nexa/MVC/View/Configuracion/panel_control_page.dart';
import 'package:nexa/Services/notificadores/user_photo_notifier.dart.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/Services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nexa/MVC/View/Usuarios/gestion_usuarios_page.dart';
import 'package:nexa/MVC/View/Usuarios/usuario_form_page.dart';
import 'package:nexa/MVC/View/Equipos/gestion_equipo_page.dart';
import 'package:nexa/MVC/View/Equipos/equipo_form_page.dart';
import 'package:nexa/MVC/View/Rutas/gestion_ruta_page.dart';
import 'package:nexa/MVC/View/login_page.dart';
import 'package:nexa/MVC/View/Usuarios/profile_page.dart';
import 'package:nexa/MVC/View/Configuracion/settings_page.dart';
import 'package:nexa/MVC/View/Clientes/gestion_clientes_page.dart';
import 'package:nexa/MVC/View/Clientes/cliente_form_page.dart';
import 'package:nexa/SQLite/menufuncion_dao.dart';
import 'package:flutter/foundation.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa canal del ForegroundTask
  FlutterForegroundTask.initCommunicationPort();

  // Carga variables de entorno
  await dotenv.load(fileName: ".env");

  // Inicializa SharedPreferences
  final prefs = await SharedPreferences.getInstance();

  // Crea instancia del servicio
  final syncService = SyncService();

  // Inicia servicio de sincronización (Android: foreground, iOS: BackgroundFetch)
  await syncService.start();

  // Carga sesión si existe
  final token = prefs.getString('token');
  final usuarioId = prefs.getInt('usuario_id') ?? 0;

  if (usuarioId > 0) {
    final session = SessionManager();
    await session.loadSessionData();

    final fotoBase64 = prefs.getString('usuario_foto');
    if (fotoBase64 != null && fotoBase64.isNotEmpty) {
      userPhotoNotifier.value = base64Decode(fotoBase64);
    }
  }

  final isLogged = token != null && token.isNotEmpty && usuarioId > 0;

  // Lanza la app
  runApp(MyApp(isLogged: isLogged, syncService: syncService));
}


class MyApp extends StatefulWidget {
  final bool isLogged;
  final SyncService syncService;

  const MyApp({super.key, required this.isLogged, required this.syncService});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool('darkMode') ?? false;
    final notifications = prefs.getBool('notifications') ?? true;

    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
      _notificationsEnabled = notifications;
    });
  }

  void _updateTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('darkMode', isDark);

    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  void _updateNotifications(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications', enabled);

    setState(() {
      _notificationsEnabled = enabled;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.syncService.connectionNotifier,
      builder: (context, isConnected, child) {
        return MaterialApp(
          title: 'Nexa App',
          debugShowCheckedModeBanner: false,
          themeMode: _themeMode,
          // === LOCALIZACIÓN EN ESPAÑOL (CHILE) ===
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('es', 'CL'), // Español (Chile)
          ],
          locale: const Locale('es', 'CL'),
          // =========================================

          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0a2463),
              brightness: Brightness.light,
            ).copyWith(
              primary: const Color(0xFF0a2463),
              secondary: const Color(0xFF0077B6),
              tertiary: const Color(0xFF00B4D8),
              background: const Color(0xFFF9FAFF),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF0a2463),
              foregroundColor: Colors.white,
              centerTitle: true,
            ),
          ),

          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0a2463),
              brightness: Brightness.dark,
            ).copyWith(
              primary: const Color(0xFF0077B6),
              secondary: const Color(0xFF00B4D8),
              background: const Color(0xFF000814),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF001845),
              foregroundColor: Colors.white,
              centerTitle: true,
            ),
          ),

          // ======== RUTAS Y NAVEGACIÓN ========
          initialRoute: widget.isLogged ? '/' : '/login',
          routes: {
            '/login': (context) => const LoginPage(),
            '/': (context) => HomePage(
                  themeMode: _themeMode,
                  onThemeChanged: _updateTheme,
                  notificationsEnabled: _notificationsEnabled,
                  onNotificationsChanged: _updateNotifications,
                  syncService: widget.syncService, // Pasar el SyncService
                ),
            '/profile': (context) => const ProfilePage(),
            '/settings': (context) => SettingsPage(
                  themeMode: _themeMode,
                  onThemeChanged: _updateTheme,
                  notificationsEnabled: _notificationsEnabled,
                  onNotificationsChanged: _updateNotifications,
                ),
            '/usuarios': (context) => const GestionUsuariosPage(),
            '/usuario_form': (context) => const UsuarioFormPage(),
            '/clientes': (context) => const GestionClientesPage(),
            '/cliente_form': (context) => const ClienteFormPage(),
            '/equipos': (context) => const GestionEquipoPage(),
            '/equipo_form': (context) => const EquipoFormPage(),
            '/ruta': (context) => const GestionRutasPage(),
            '/permisos': (context) => const PanelControlPage(),
          },
        );
      },
    );
  }
}
// ===================== HOME PAGE =====================
class HomePage extends StatefulWidget {
  final ThemeMode themeMode;
  final Function(bool) onThemeChanged;
  final bool notificationsEnabled;
  final Function(bool) onNotificationsChanged;
  final SyncService syncService; 

  const HomePage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.notificationsEnabled,
    required this.onNotificationsChanged,
    required this.syncService, 
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Map<String, dynamic>> _menusUsuario = [];
  late SessionManager session;
  bool _syncSuccessAnimation = false;

  @override
  void initState() {
    super.initState();
    session = SessionManager();
    _loadMenus();
    // Animar tarjeta de sincronización cuando cambie la última sync
    widget.syncService.lastSyncNotifier.addListener(() {
      final dt = widget.syncService.lastSyncNotifier.value;
      if (dt != null && mounted) {
        setState(() => _syncSuccessAnimation = true);
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) setState(() => _syncSuccessAnimation = false);
        });
      }
    });
  }

  /// Carga los menús desde la base local (SQLite)
  Future<void> _loadMenus() async {
    try {
      final sabanaController = SabanaDatosController();
      final datosLocales = await sabanaController.getSabanaDatosLocal();

      final menusLocales = datosLocales.datoBaseMenu ?? [];

      if (menusLocales.isEmpty) {
        setState(() {
          _menusUsuario = [];
        });
        return;
      }

      // Obtener el perfil del usuario desde la sesión
      final perfiles = session.perfilIdUsuario.split(',').map((e) => int.tryParse(e.trim()) ?? 0).toList();
      if (perfiles.isEmpty || perfiles.contains(0)) {
        setState(() {
          _menusUsuario = [];
        });
        return;
      }

      // Obtener permisos de los perfiles
      final menuFuncionDao = MenuFuncionDao();
      final permisos = <MenuFuncion>[];
      for (final perfilId in perfiles) {
        permisos.addAll(await menuFuncionDao.getPermisosPorPerfil(perfilId));
      }

      // Filtrar menús según los permisos
      final permisosMap = {for (var permiso in permisos) permiso.menuNombre: permiso};
      setState(() {
        _menusUsuario = menusLocales.where((menu) {
          final permiso = permisosMap[menu.menuNombre];
          if (permiso == null || !(permiso.ver ?? false)) {
            return false;
          }
          return true;
        }).map((menu) {
          final menuId = int.tryParse(menu.menuId?.toString() ?? '') ?? 0; 
          final icono = _getMenuIconById(menuId); 
          final ruta = _getMenuRouteById(menuId); 
          return {
            'nombre': menu.menuNombre,
            'ruta': ruta,
            'icono': icono,
          };
        }).toList();

  // La hora se actualiza desde lastSyncNotifier del SyncService
      });
    } catch (e) {
      AppSnackBar.error(context, 'Error al cargar menús: $e');
    }
  }

  /// Define ícono según el ID del menú
  IconData _getMenuIconById(int menuId) {
    switch (menuId) {
      case 1:
        return Icons.supervised_user_circle; // Usuario
      case 2:
        return Icons.people_alt; // Cliente
      case 3:
        return Icons.build_circle; // Equipo
      case 4:
        return Icons.map_rounded; // Ruta
      case 5:
        return Icons.engineering; // Mantenimiento
      case 6:
        return Icons.inventory_2; // Inventario
      case 7:
        return Icons.insert_chart_outlined; // Reporte
      default:
        return Icons.menu; // Default
    }
  }

  /// Define ruta según el ID del menú
  String _getMenuRouteById(int menuId) {
    switch (menuId) {
      case 1:
        return '/usuarios';
      case 2:
        return '/clientes';
      case 3:
        return '/equipos';
      case 4:
        return '/ruta';
      case 5:
        return '/mantenimiento';
      case 6:
        return '/inventario';
      case 7:
        return '/reportes';
      default:
        return '/';
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final secondary = Theme.of(context).colorScheme.secondary;
    final session = SessionManager();

    return Scaffold(
      appBar: AppBar(
        title: Text(session.nombreCliente),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none),
            tooltip: 'Notificaciones',
            onPressed: () {
              AppSnackBar.alert(context, "No tienes notificaciones nuevas");
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Imagen de perfil
                  ValueListenableBuilder<Uint8List?>(
                    valueListenable: userPhotoNotifier,
                    builder: (context, foto, _) {
                      return CircleAvatar(
                        radius: 35,
                        backgroundImage: foto != null
                            ? MemoryImage(foto)
                            : const AssetImage('lib/assets/imagen/NexaPerfil.png') as ImageProvider,
                      );
                    },
                  ),

                  const SizedBox(width: 16), // Espacio entre imagen y texto

                  // Nombre y correo
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          session.nombreUsuario,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.correoUsuario,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Menús dinámicos
            ..._menusUsuario.map((menu) => ListTile(
                  leading: Icon(
                   menu["icono"] is IconData ? menu["icono"] : Icons.menu, // Verificar si el ícono es válido
                  ),
                  title: Text(menu["nombre"] ?? ''),
                  onTap: () {
                    if (menu["ruta"] != null) {
                      Navigator.pushNamed(context, menu["ruta"]);
                    }
                  },
                )),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Perfil'),
              onTap: () {
                Navigator.pushNamed(context, '/profile');
              },
            ),
            if (session.perfilIdUsuario.split(',').map((e) => e.trim()).contains('2'))
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Configuración'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/permisos');
                },
              ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Cerrar sesión'),
              onTap: () async {
                final session = SessionManager();
                final syncService = SyncService();

                await syncService.runOnce();
                syncService.stop();
                await session.clearSession();
                // Redirigir al login (asegura desmontaje del árbol actual)
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
                }
              },
            ),

          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
        children: [
          // --- FILA CON 3 TARJETAS ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // --- TARJETA 1: Última sincronización ---
            Expanded(
              child: GestureDetector(
                onTap: () async {
                  final syncService = SyncService();
                  try {
                    await syncService.runOnce();

                    // Muestra mensaje de éxito
                    AppSnackBar.success(context, "Sincronización exitosa");
                  } catch (e) {
                    AppSnackBar.error(context, "Hubo un problema, intente nuevamente");
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: _syncSuccessAnimation ? Colors.green.withOpacity(0.15) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedRotation(
                        turns: _syncSuccessAnimation ? 3.0 : 0.0, // 3 giros completos
                        duration: const Duration(milliseconds: 800), // velocidad de giro
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.sync_rounded,
                          size: 30,
                          color: _syncSuccessAnimation ? Colors.green : primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: widget.syncService.lastSyncNotifier,
                        builder: (context, dt, _) {
                          final text = dt == null
                              ? '--:--'
                              : '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                          return Text(
                            text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

              // --- TARJETA 2: Estado de conexión ---
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ValueListenableBuilder<bool>(
                    valueListenable: widget.syncService.connectionNotifier,
                    builder: (context, isConnected, child) {
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isConnected ? Icons.wifi : Icons.wifi_off,
                            size: 28,
                            color: isConnected ? Colors.green : Colors.red,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isConnected ? 'Conectado' : 'Desconectado',
                            style: TextStyle(
                              fontSize: 12,
                              color: isConnected ? Colors.green : Colors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              // --- TARJETA 3: Configuración rápida (solo para admin perfil 2) ---
              if (session.perfilIdUsuario.split(',').map((e) => e.trim()).contains('2'))
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const PanelControlPage()),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.admin_panel_settings, size: 28, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(height: 6),
                          const Text(
                            'Control',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),


            const SizedBox(height: 10),

            // Mascota + bienvenida
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              elevation: 4,
              color: Colors.white,
              shadowColor: Colors.black.withOpacity(0.1),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'lib/assets/imagen/NexaSaludandoV1.png',
                      height: 200,
                      width: 140,
                      fit: BoxFit.contain,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                     Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bienvenido',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              session.nombreUsuario,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '- Nexa, tecnología que impulsa tu gestión',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // Accesos rápidos
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Accesos rápidos',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
              ),
            ),
            const SizedBox(height: 16),

            // 🔹 Menús visuales (online/offline)
            if (_menusUsuario.isEmpty)
              const _HomeMenusSkeleton()
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 18,
                  crossAxisSpacing: 18,
                  childAspectRatio: 1.05,
                ),
                itemCount: _menusUsuario.length,
                itemBuilder: (context, index) {
                  final menu = _menusUsuario[index];
                  return GestureDetector(
                    onTap: () {
                      if (menu["ruta"] != null) {
                        Navigator.pushNamed(context, menu["ruta"]);
                      }
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 4,
                      shadowColor: Colors.black.withOpacity(0.08),
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              height: 60,
                              width: 60,
                              decoration: BoxDecoration(
                                color: primary.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                menu["icono"] is IconData ? menu["icono"] : Icons.menu, // Verificar si el ícono es válido
                                size: 32,
                                color: primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              menu["nombre"],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeMenusSkeleton extends StatelessWidget {
  const _HomeMenusSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 18,
        crossAxisSpacing: 18,
        childAspectRatio: 1.05,
      ),
      itemCount: 6,
      itemBuilder: (_, __) => Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 4,
        shadowColor: Colors.black.withOpacity(0.08),
        color: Colors.white,
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ShimmerCircle(size: 60),
              SizedBox(height: 12),
              ShimmerBox(height: 16, width: 120),
            ],
          ),
        ),
      ),
    );
  }
}
