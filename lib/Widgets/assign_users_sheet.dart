import 'package:flutter/material.dart';
import 'package:nexa/MVC/Models/usuario.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/Widgets/user_profile_viewer.dart';

/// Muestra un bottom sheet con dos pestañas: Asignados y Disponibles.
/// Gestiona el estado interno (búsqueda, listas) y delega las acciones
/// de asignar/desasignar a callbacks provistos por el llamador.
Future<void> showAssignUsersSheet({
  required BuildContext context,
  required List<Usuario> usuarios,
  required Set<int> assignedLocalIds,
  String title = 'Gestionar usuarios del equipo',
  required Future<void> Function(Usuario u) onAssign,
  required Future<void> Function(Usuario u) onUnassign,
}) async {
  // Obtener id de usuario de sesión (int). Puede ser id local o aus_id
  final dynamic sidDyn = SessionManager().usuarioId;
  final int sessionUserId = sidDyn is int ? sidDyn : int.tryParse('$sidDyn') ?? 0;

  int _userKey(Usuario u) {
    // Preferir id local; si no hay, usar ausId (servidor)
    return u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
  }

  bool _isSession(Usuario u) {
    final uid = _userKey(u);
    return uid != 0 && uid == sessionUserId;
  }

  List<Usuario> baseAsignados = usuarios.where((u) => assignedLocalIds.contains(_userKey(u))).toList();
  List<Usuario> baseDisponibles = usuarios.where((u) => !assignedLocalIds.contains(_userKey(u))).toList();

  // Orden: primero el usuario de sesión, luego alfabético por nombre
  int cmp(Usuario a, Usuario b) {
    final am = _isSession(a);
    final bm = _isSession(b);
    if (am != bm) return am ? -1 : 1;
    return (a.ausNombre ?? '').compareTo(b.ausNombre ?? '');
  }
  baseAsignados.sort(cmp);
  baseDisponibles.sort(cmp);

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) {
      return DefaultTabController(
        length: 2,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (ctx, controller) {
            String queryAsignados = '';
            String queryDisponibles = '';
            List<Usuario> listaAsignados = List<Usuario>.from(baseAsignados);
            List<Usuario> listaDisponibles = List<Usuario>.from(baseDisponibles);

            List<Usuario> _filtrar(List<Usuario> base, String q) {
              if (q.trim().isEmpty) return base;
              final s = q.toLowerCase();
              return base.where((u) =>
                (u.ausNombre ?? '').toLowerCase().contains(s) ||
                (u.ausLogin ?? '').toLowerCase().contains(s) ||
                (u.perfiles ?? '').toLowerCase().contains(s)
              ).toList();
            }

            return StatefulBuilder(
              builder: (context, setSheetState) {
                final asignadosFiltrados = _filtrar(List<Usuario>.from(listaAsignados)..sort(cmp), queryAsignados);
                final disponiblesFiltrados = _filtrar(List<Usuario>.from(listaDisponibles)..sort(cmp), queryDisponibles);

                Future<void> _doAssign(Usuario u) async {
                  await onAssign(u);
                  final uid = _userKey(u);
                  setSheetState(() {
                    listaDisponibles.removeWhere((x) => _userKey(x) == uid);
                    if (!listaAsignados.any((x) => _userKey(x) == uid)) {
                      listaAsignados.add(u);
                    }
                  });
                }

                Future<void> _doUnassign(Usuario u) async {
                  await onUnassign(u);
                  final uid = _userKey(u);
                  setSheetState(() {
                    listaAsignados.removeWhere((x) => _userKey(x) == uid);
                    if (!listaDisponibles.any((x) => _userKey(x) == uid)) {
                      listaDisponibles.add(u);
                    }
                  });
                }

                return Column(
                  children: [
                    const SizedBox(height: 8),
                    Container(height: 4, width: 40, decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2))),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: Row(
                        children: [
                          const SizedBox(width: 48), // reserva para centrar el título
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Cerrar',
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const TabBar(
                      tabs: [
                        Tab(icon: Icon(Icons.verified_user_outlined), text: 'Asignados'),
                        Tab(icon: Icon(Icons.person_add_alt_1_outlined), text: 'Disponibles'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          // Asignados
                          Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: TextField(
                                  decoration: InputDecoration(
                                    hintText: 'Buscar asignados...',
                                    prefixIcon: const Icon(Icons.search),
                                    filled: true,
                                    fillColor: Colors.grey.shade100,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  ),
                                  onChanged: (v) => setSheetState(() => queryAsignados = v),
                                ),
                              ),
                              Expanded(
                                child: asignadosFiltrados.isEmpty
                                    ? const Center(child: Text('Sin asignaciones'))
                                    : ListView.builder(
                                        controller: controller,
                                        itemCount: asignadosFiltrados.length,
                                        itemBuilder: (_, i) {
                                          final u = asignadosFiltrados[i];
                                          final isMe = _isSession(u);
                                          return ListTile(
                                            leading: const Icon(Icons.person_outline),
                                            title: Text('${u.ausNombre ?? 'Usuario'}${isMe ? ' (tú)' : ''}'),
                                            subtitle: Text(u.perfiles ?? ''),
                                            trailing: Wrap(
                                              spacing: 6,
                                              children: [
                                                IconButton(
                                                  tooltip: 'Ver perfil',
                                                  icon: const Icon(Icons.visibility_outlined),
                                                  onPressed: () => showUserProfileViewer(context: context, usuario: u),
                                                ),
                                                IconButton(
                                                  tooltip: 'Desasignar',
                                                  icon: const Icon(Icons.remove_circle_outline),
                                                  onPressed: () => _doUnassign(u),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                          // Disponibles
                          Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: TextField(
                                  decoration: InputDecoration(
                                    hintText: 'Buscar disponibles...',
                                    prefixIcon: const Icon(Icons.search),
                                    filled: true,
                                    fillColor: Colors.grey.shade100,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  ),
                                  onChanged: (v) => setSheetState(() => queryDisponibles = v),
                                ),
                              ),
                              Expanded(
                                child: disponiblesFiltrados.isEmpty
                                    ? const Center(child: Text('No hay usuarios disponibles'))
                                    : ListView.builder(
                                        controller: controller,
                                        itemCount: disponiblesFiltrados.length,
                                        itemBuilder: (_, i) {
                                          final u = disponiblesFiltrados[i];
                                          final isMe = _isSession(u);
                                          return ListTile(
                                            leading: const Icon(Icons.person_add_alt_1_outlined),
                                            title: Text('${u.ausNombre ?? 'Usuario'}${isMe ? ' (tú)' : ''}'),
                                            subtitle: Text(u.perfiles ?? ''),
                                            trailing: Wrap(
                                              spacing: 6,
                                              children: [
                                                IconButton(
                                                  tooltip: 'Ver perfil',
                                                  icon: const Icon(Icons.visibility_outlined),
                                                  onPressed: () => showUserProfileViewer(context: context, usuario: u),
                                                ),
                                                IconButton(
                                                  tooltip: 'Asignar',
                                                  icon: const Icon(Icons.add_circle_outline),
                                                  onPressed: () => _doAssign(u),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      );
    },
  );
}
