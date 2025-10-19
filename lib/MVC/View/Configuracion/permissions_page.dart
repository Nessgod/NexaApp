import 'package:flutter/material.dart';
import 'package:nexa/SQLite/menufuncion_dao.dart';
import 'package:nexa/MVC/Models/menufuncion.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';
import 'package:nexa/Services/permission_helper.dart';

class PermissionsPage extends StatefulWidget {
  const PermissionsPage({Key? key}) : super(key: key);

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  final MenuFuncionDao _menuFuncionDao = MenuFuncionDao();
  Map<String, List<MenuFuncion>> _groupedMenuFunciones = {};
  bool _loading = true;
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200;
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      _loadingStart = DateTime.now();
      print('Cargando datos desde SQLite...');
      final menuFunciones = await _menuFuncionDao.getMenuFunciones();
      print('Datos obtenidos: ${menuFunciones.length} registros');

      setState(() {
        _groupedMenuFunciones = {};
        for (var menuFuncion in menuFunciones) {
          final perfilId = menuFuncion.idPerfil;
          if (perfilId != null) {
            menuFuncion.ver = menuFuncion.ver ?? false;
            menuFuncion.crearEditar = menuFuncion.crearEditar ?? false;

            _groupedMenuFunciones.putIfAbsent(perfilId.toString(), () => []).add(menuFuncion);
          }
        }
      });
      final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
      final remain = _skeletonMinMs - elapsed;
      await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      print('Error al cargar datos: $e');
      final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
      final remain = _skeletonMinMs - elapsed;
      await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updatePermission(MenuFuncion menuFuncion, String type, bool value) async {
    try {
      if (menuFuncion.id != null) {
        // Actualizar SQLite con enviado = 0 y actualizado = 1
        await _menuFuncionDao.updateMenuFuncionPermisoAsignado(
          menuFuncion.id!,
          ver: type == 'view' ? value : menuFuncion.ver,
          crearEditar: type == 'edit' ? value : menuFuncion.crearEditar,
        );
        print('SQLite actualizado: permiso marcado como enviado=0 y actualizado=1.');

        // Actualizar el estado local
        setState(() {
          if (type == 'view') {
            menuFuncion.ver = value;
          } else if (type == 'edit') {
            menuFuncion.crearEditar = value;
          }
        });

        // Refrescar cache de permisos para que el resto de vistas lo reflejen
        await PermissionHelper.instance.refresh();

        // Mostrar Snackbar de éxito
        AppSnackBar.success(context, 'Permiso actualizado correctamente.');
      }
    } catch (e) {
      print('Error al actualizar permiso: $e');

      // Mostrar Snackbar de error
      AppSnackBar.error(context, 'Error al actualizar el permiso.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

  return _loading
    ? const _PermisosSkeleton()
        : RefreshIndicator(
            onRefresh: _loadData,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // --- Barra de búsqueda ---
                  TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Buscar menú...',
                      filled: true,
                      fillColor: colors.surfaceVariant.withOpacity(0.3),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (value) {
                      setState(() => _busqueda = value.toLowerCase());
                    },
                  ),
                  const SizedBox(height: 12),

                  // --- Listado de perfiles ---
                  ..._groupedMenuFunciones.entries.map((entry) {
                    final menuFunciones = entry.value;
                    final perfilNombre =
                        menuFunciones.first.perfilNombre ?? 'Perfil';
                    final filtrados = menuFunciones.where((m) {
                      final nombre = m.menuNombre?.toLowerCase() ?? '';
                      return nombre.contains(_busqueda);
                    }).toList();

                    final totalActivos = filtrados
                        .where((m) => (m.ver ?? false) || (m.crearEditar ?? false))
                        .length;

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor: colors.primary.withOpacity(0.15),
                          child: Icon(Icons.group,
                              color: colors.primary, size: 22),
                        ),
                        title: Text(
                          perfilNombre,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Text(
                          '$totalActivos permisos activos',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                        children: filtrados.isEmpty
                            ? [
                                const Padding(
                                  padding: EdgeInsets.all(12.0),
                                  child: Text('Sin resultados'),
                                )
                              ]
                            : filtrados.map((menuFuncion) {
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeInOut,
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          menuFuncion.menuNombre ??
                                              'Menú desconocido',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Row(
                                        children: [
                                          Column(
                                            children: [
                                              const Text('Ver',
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.black54)),
                                              Switch(
                                                value:
                                                    menuFuncion.ver ?? false,
                                                activeColor: colors.primary,
                                                onChanged: (value) {
                                                  _updatePermission(
                                                      menuFuncion,
                                                      'view',
                                                      value);
                                                },
                                              ),
                                            ],
                                          ),
                                          const SizedBox(width: 8),
                                          Column(
                                            children: [
                                              const Text('Editar',
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.black54)),
                                              Switch(
                                                value: menuFuncion
                                                        .crearEditar ??
                                                    false,
                                                activeColor:
                                                    Color(0xFFD93B65),
                                                onChanged: (value) {
                                                  _updatePermission(
                                                      menuFuncion,
                                                      'edit',
                                                      value);
                                                },
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
  }
}

class _PermisosSkeleton extends StatelessWidget {
  const _PermisosSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const ShimmerBox(height: 48, radius: 12),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: 6,
              itemBuilder: (_, __) => Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Row(
                  children: const [
                    ShimmerCircle(size: 44),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShimmerBox(height: 16, width: 160),
                          SizedBox(height: 8),
                          ShimmerBox(height: 12, width: 120),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
