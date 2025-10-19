import 'package:flutter/material.dart';
import 'permissions_page.dart';
import 'settings_page.dart';
import 'package:nexa/Services/session_manager.dart';

class PanelControlPage extends StatefulWidget {
  const PanelControlPage({Key? key}) : super(key: key);

  @override
  State<PanelControlPage> createState() => _PanelControlPageState();
}

class _PanelControlPageState extends State<PanelControlPage> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final session = SessionManager();
    final perfiles = (session.perfilIdUsuario).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final bool canSeePermisos = perfiles.contains('2');
    final int tabCount = canSeePermisos ? 2 : 1;

    return DefaultTabController(
      length: tabCount,
      child: Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          elevation: 4,
          shadowColor: Colors.black26,
          backgroundColor: const Color(0xFF0A2463), // Azul Nexa
          title: Row(
            children: [
              const Icon(Icons.settings, color: Colors.white),
              const SizedBox(width: 8),
              const Text(
                'Panel de Control',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          bottom: TabBar(
            indicatorColor: const Color(0xFFD93B65),
            labelColor: Colors.white,
            unselectedLabelColor: const Color(0xFFB0C4DE),
            tabs: [
              if (canSeePermisos)
                const Tab(
                  icon: Icon(Icons.security),
                  text: 'Permisos',
                ),
              const Tab(
                icon: Icon(Icons.tune),
                text: 'Configuración',
              ),
            ],
          ),
        ),
        body: TabBarView(
          physics: const BouncingScrollPhysics(),
          children: [
            if (canSeePermisos) const PermissionsPage(),
            const SettingsPage(
              themeMode: ThemeMode.light,
              onThemeChanged: _dummyThemeChangeHandler,
              notificationsEnabled: true,
              onNotificationsChanged: _dummyNotificationChangeHandler,
            ),
          ],
        ),
      ),
    );
  }

  static void _dummyThemeChangeHandler(bool isDark) {}
  static void _dummyNotificationChangeHandler(bool enabled) {}
}
