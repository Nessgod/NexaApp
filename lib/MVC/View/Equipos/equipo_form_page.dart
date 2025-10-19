import 'package:flutter/material.dart';
import 'package:nexa/MVC/Controller/equipo_controller.dart';
import 'package:nexa/MVC/Models/equipo.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/SQLite/usuario_dao.dart';
import 'package:nexa/SQLite/equipo_dao.dart';
import 'package:nexa/Services/permission_helper.dart';
import 'package:nexa/MVC/Models/usuario.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/assign_users_sheet.dart';
import 'package:nexa/Widgets/user_profile_viewer.dart';
import 'package:nexa/Widgets/shimmer.dart';

class EquipoFormPage extends StatefulWidget {
  const EquipoFormPage({super.key});

  @override
  State<EquipoFormPage> createState() => _EquipoFormPageState();
}

class _EquipoFormPageState extends State<EquipoFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _controller = EquipoController();
  final _usuarioDao = UsuarioDao();
  final _equipoUsuarioDao = EquipoUsuarioDao();
  bool _editar = false;
  int? _idLocal;
  bool _permisoEditar = false;
  bool _loadingAsignaciones = false;
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200;
  List<Usuario> _usuarios = [];
  Set<int> _asignados = {};
  int? _sessionUserId; // ID de usuario de sesión (preferentemente ID de servidor)
  int? _aeqIdServer; // ID de servidor del equipo (para enviar como aep_id)
  // Search string manejado dentro del sheet de agregar usuarios.
  String _filtroPerfil = 'Todos'; // Todos | Jefes | Ruteros | Otros

  // Búsqueda se maneja en el sheet de agregar; los asignados se listan agrupados sin filtro aquí.

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    // Cargar usuario de la sesión
    final dynamic sid = SessionManager().usuarioId;
    if (sid is int) {
      _sessionUserId = sid;
    } else if (sid is String) {
      _sessionUserId = int.tryParse(sid);
    }
    if (args != null) {
      _editar = args['editar'] == true;
      _idLocal = args['id'] as int?;
      _cargarPermisos();
      if (_editar && _idLocal != null && _idLocal! > 0) {
        _cargarEquipo(_idLocal!);
        _cargarAsignaciones();
      } else {
        _cargarPermisos();
      }
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarPermisos() async {
    try {
      final permiso = await PermissionHelper.instance.forEquipos();
      setState(() {
        _permisoEditar = permiso.canCreateEdit;
      });
    } catch (_) {}
  }

  Future<void> _cargarEquipo(int id) async {
    final eq = await _controller.getEquipoByLocalId(id);
    if (eq != null) {
      setState(() {
        _nombreCtrl.text = eq.aeqNombre ?? '';
        _aeqIdServer = eq.aeqId; // preservar id de servidor para updates
      });
    }
  }

  Future<void> _cargarAsignaciones() async {
    if (_idLocal == null || _idLocal == 0) return;
    setState(() {
      _loadingAsignaciones = true;
      _loadingStart = DateTime.now();
    });
    try {
      final usuarios = await _usuarioDao.getUsuarios();
      final asignados = await _equipoUsuarioDao.getUsuarioIdsByEquipo(_idLocal!);
      setState(() {
        _usuarios = usuarios;
        _asignados = asignados;
      });
    } finally {
      final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
      final remain = _skeletonMinMs - elapsed;
      await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
      if (mounted) setState(() => _loadingAsignaciones = false);
    }
  }

  bool _hasPerfil(Usuario u, String perfilId) {
    final ids = (u.idPerfiles ?? '').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return ids.contains(perfilId);
  }

  bool _esJefe(Usuario u) => _hasPerfil(u, '2') || _hasPerfil(u, '4');
  bool _esRutero(Usuario u) => _hasPerfil(u, '5');
  bool _esOtro(Usuario u) => !_esJefe(u) && !_esRutero(u);

  // Estilo del ícono por perfil (color + icono), para que conjuguen con el rol
  MaterialColor _paletteForUsuario(Usuario u) {
    if (_esJefe(u)) return Colors.orange;
    if (_esRutero(u)) return Colors.blue;
    return Colors.grey;
  }

  IconData _iconForUsuario(Usuario u) {
    if (_esJefe(u)) return Icons.manage_accounts_outlined;
    if (_esRutero(u)) return Icons.directions_run_outlined;
    return Icons.person_outline;
  }

  bool _isUsuarioSesion(Usuario u) {
    final sid = _sessionUserId;
    if (sid == null) return false;
    final localId = u.id;
    final serverId = int.tryParse(u.ausId ?? '');
    return localId == sid || serverId == sid;
  }

  List<Usuario> get _usuariosAsignados {
    return _usuarios.where((u) {
      final uid = u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
      return _asignados.contains(uid);
    }).toList();
  }

  // Lista de no asignados ya no se usa aquí; solo visualización de asignados.

  // Asignaciones se gestionan en Gestión de Equipos; aquí solo visualización.
  Future<void> _abrirGestionUsuariosSheet() async {
    if (_idLocal == null || _idLocal == 0) return;
    final equipoId = _idLocal!;
    final usuarios = await _usuarioDao.getUsuarios();
    final asignadosSet = await _equipoUsuarioDao.getUsuarioIdsByEquipo(equipoId);
    if (!mounted) return;
    await showAssignUsersSheet(
      context: context,
      usuarios: usuarios,
      assignedLocalIds: asignadosSet,
      onAssign: (u) async {
        final uid = u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
        if (uid == 0) return;
        await _equipoUsuarioDao.insertEquipoUsuarioIfNotExists(equipoId, uid);
        await _cargarAsignaciones();
        if (mounted) setState(() {});
      },
      onUnassign: (u) async {
        final uid = u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
        if (uid == 0) return;
        await _equipoUsuarioDao.deleteRelacion(equipoId, uid);
        await _cargarAsignaciones();
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final nombre = _nombreCtrl.text.trim();
    final cliente = SessionManager().clienteId;
    final usuarioSesionId = SessionManager().usuarioId;

    // Si estamos editando, aseguramos preservar el aeq_id ya existente
    int? aeqIdToKeep = _aeqIdServer;
    if (_editar && (_aeqIdServer == null)) {
      final existing = _idLocal != null ? await _controller.getEquipoByLocalId(_idLocal!) : null;
      aeqIdToKeep = existing?.aeqId ?? aeqIdToKeep;
    }

    final equipo = Equipo(
      id: _idLocal,
      aeqId: aeqIdToKeep,
      aeqNombre: nombre,
      aeqClienteNexa: cliente,
      aeqFechaLocal: DateTime.now().toIso8601String(),
      aeqUsuario: usuarioSesionId,
      enviado: 0,
      actualizado: _editar ? 1 : 0,
    );

    if (_editar) {
      await _controller.updateEquipoLocal(equipo);
    } else {
      await _controller.insertEquipoLocal(equipo);
      // Después de insertar, el DAO asigna id local
      _idLocal = equipo.id;
      _editar = true;
      _aeqIdServer = equipo.aeqId; // por si el insert ya lo trae seteado
    }

    if (!mounted) return;
    AppSnackBar.success(context, 'Equipo guardado');
    await _cargarAsignaciones();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editar ? 'Editar equipo' : 'Nuevo equipo'),
        backgroundColor: colors.primary,
        actions: [

        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sección: Datos del equipo
              Card(
                color: Colors.white,
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Datos del equipo',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _nombreCtrl,
                        enabled: _permisoEditar,
                        decoration: InputDecoration(
                          labelText: 'Nombre',
                          hintText: 'Ej. Equipo Ruteros Norte',
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          prefixIcon: const Icon(Icons.badge_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatorio' : null,
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _permisoEditar
                            ? FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _guardar,
                                icon: const Icon(Icons.save_rounded, size: 18),
                                label: const Text('Guardar'),
                              )
                            : const ShimmerBox(height: 40, width: 120, radius: 12),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              if (_editar && _idLocal != null && _idLocal! > 0) ...[
                // Sección: Usuarios del equipo (solo asignados)
                Expanded(
                  child: Card(
                    color: Colors.white,
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.groups_2_outlined, size: 20),
                              const SizedBox(width: 6),
                              Text(
                                'Integrantes',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const Spacer(),
                              // Filtro por perfil y acción de gestión
                              DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _filtroPerfil,
                                  items: const [
                                    DropdownMenuItem(value: 'Todos', child: Text('Todos')),
                                    DropdownMenuItem(value: 'Jefes', child: Text('Jefes')),
                                    DropdownMenuItem(value: 'Ruteros', child: Text('Ruteros')),
                                    DropdownMenuItem(value: 'Otros', child: Text('Otros')),
                                  ],
                                  onChanged: (v) => setState(() => _filtroPerfil = v ?? 'Todos'),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Gestionar usuarios (+)',
                                icon: const Icon(Icons.person_add_alt_1_outlined),
                                onPressed: _permisoEditar ? _abrirGestionUsuariosSheet : null,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: _loadingAsignaciones
                                ? ListView.builder(
                                    itemCount: 6,
                                    itemBuilder: (_, __) => ListTile(
                                      leading: const ShimmerCircle(size: 40),
                                      title: const ShimmerBox(height: 14, width: 180),
                                      subtitle: const Padding(
                                        padding: EdgeInsets.only(top: 6),
                                        child: ShimmerBox(height: 12, width: 120),
                                      ),
                                      trailing: Wrap(spacing: 8, children: const [
                                        ShimmerBox(height: 28, width: 28, radius: 8),
                                        ShimmerBox(height: 28, width: 28, radius: 8),
                                      ]),
                                    ),
                                  )
                                : Builder(
                                    builder: (_) {
                                      final asignados = _usuariosAsignados;
                                      final jefes = asignados.where((u) => _esJefe(u)).toList();
                                      final ruteros = asignados.where((u) => _esRutero(u)).toList();
                                      final otros = asignados.where((u) => _esOtro(u)).toList();

                                      int cmp(Usuario a, Usuario b) {
                                        final am = _isUsuarioSesion(a);
                                        final bm = _isUsuarioSesion(b);
                                        if (am != bm) return am ? -1 : 1; // yo primero
                                        return (a.ausNombre ?? '').compareTo(b.ausNombre ?? '');
                                      }
                                      jefes.sort(cmp);
                                      ruteros.sort(cmp);
                                      otros.sort(cmp);

                                      List<Widget> buildSection(String titulo, IconData icon, List<Usuario> lista) {
                                        return [
                                          ListTile(
                                            leading: Icon(icon),
                                            title: Text('$titulo (${lista.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                          ),
                                          if (lista.isEmpty)
                                            const Padding(
                                              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                              child: Text('Sin asignaciones'),
                                            )
                                          else
                                            ...lista.map((u) {
                                              return ListTile(
                                                leading: CircleAvatar(
                                                  backgroundColor: _paletteForUsuario(u).shade50,
                                                  child: Icon(
                                                    _iconForUsuario(u),
                                                    color: _paletteForUsuario(u).shade700,
                                                  ),
                                                ),
                                                title: Text('${u.ausNombre ?? 'Usuario'}${_isUsuarioSesion(u) ? ' (yo)' : ''}'),
                                                subtitle: Text(u.perfiles ?? ''),
                                                trailing: Wrap(
                                                  spacing: 2,
                                                  children: [
                                                    IconButton(
                                                      tooltip: 'Ver perfil',
                                                      icon: const Icon(Icons.visibility_outlined),
                                                      visualDensity: VisualDensity.compact,
                                                      padding: EdgeInsets.zero,
                                                      constraints: const BoxConstraints(),
                                                      iconSize: 20,
                                                      onPressed: () => showUserProfileViewer(context: context, usuario: u),
                                                    ),
                                                    if (_permisoEditar)
                                                      IconButton(
                                                        tooltip: 'Desasignar',
                                                        icon: const Icon(Icons.remove_circle_outline),
                                                        visualDensity: VisualDensity.compact,
                                                        padding: EdgeInsets.zero,
                                                        constraints: const BoxConstraints(),
                                                        iconSize: 20,
                                                        onPressed: () async {
                                                          final uid = u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
                                                          if (_idLocal == null || uid == 0) return;
                                                          await _equipoUsuarioDao.deleteRelacion(_idLocal!, uid);
                                                          await _cargarAsignaciones();
                                                        },
                                                      ),
                                                  ],
                                                ),
                                              );
                                            }),
                                        ];
                                      }

                                      List<Widget> children;
                                      switch (_filtroPerfil) {
                                        case 'Jefes':
                                          children = buildSection('Jefes de Rutas', Icons.manage_accounts_outlined, jefes);
                                          break;
                                        case 'Ruteros':
                                          children = buildSection('Ruteros', Icons.directions_run_outlined, ruteros);
                                          break;
                                        case 'Otros':
                                          children = buildSection('Otros perfiles', Icons.group_outlined, otros);
                                          break;
                                        default:
                                          children = [
                                            ...buildSection('Jefes de Rutas', Icons.manage_accounts_outlined, jefes),
                                            const Divider(),
                                            ...buildSection('Ruteros', Icons.directions_run_outlined, ruteros),
                                            const Divider(),
                                            ...buildSection('Otros perfiles', Icons.group_outlined, otros),
                                          ];
                                      }

                                      return ListView(children: children);
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
