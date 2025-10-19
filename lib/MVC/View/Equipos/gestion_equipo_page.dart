import 'package:flutter/material.dart';
import 'package:nexa/MVC/Controller/equipo_controller.dart';
import 'package:nexa/MVC/Models/equipo.dart';
import 'package:nexa/MVC/Models/usuario.dart';
import 'package:nexa/Services/permission_helper.dart';
import 'package:nexa/SQLite/usuario_dao.dart';
import 'package:nexa/SQLite/equipo_dao.dart';
import 'package:nexa/Widgets/assign_users_sheet.dart';
import 'package:nexa/Widgets/user_profile_viewer.dart';
import 'package:nexa/Widgets/shimmer.dart';

class GestionEquipoPage extends StatefulWidget {
  const GestionEquipoPage({super.key});

  @override
  State<GestionEquipoPage> createState() => _GestionEquipoPageState();
}

class _GestionEquipoPageState extends State<GestionEquipoPage> {
  final EquipoController _equipoController = EquipoController();
  // Permisos centralizados
  final UsuarioDao _usuarioDao = UsuarioDao();
  final EquipoUsuarioDao _equipoUsuarioDao = EquipoUsuarioDao();
  List<Equipo> _equipos = [];
  List<Equipo> _filtrados = [];
  String _busqueda = '';
  bool _permisoVer = false;
  bool _permisoEditar = false;
  bool _loading = true;
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200;
  int _pagina = 0;
  final int _tamanoPagina = 8;
  final Set<int> _expandedEquipos = <int>{};

  // Paleta de colores para íconos de equipos (rotará de forma estable por equipo)
  final List<MaterialColor> _iconPalettes = const <MaterialColor>[
    Colors.blue,
    Colors.teal,
    Colors.deepOrange,
    Colors.purple,
    Colors.indigo,
    Colors.green,
    Colors.pink,
    Colors.cyan,
    Colors.amber,
    Colors.red,
  ];

  int _colorIndexForEquipo(Equipo e) {
    // Índice estable basado en id + nombre para que conserve color entre páginas/refrescos
    final int baseId = (e.id ?? 0);
    final int hash = (baseId * 31) ^ ((e.aeqNombre ?? '').hashCode);
    final int idx = (hash.abs()) % _iconPalettes.length;
    return idx;
  }

  @override
  void initState() {
    super.initState();
    _cargarPermisos();
    _cargar();
  }

  Future<void> _cargarPermisos() async {
    try {
      final permiso = await PermissionHelper.instance.forEquipos();
      setState(() {
        _permisoVer = permiso.canView;
        _permisoEditar = permiso.canCreateEdit;
      });
    } catch (e) {
      debugPrint('Error permisos: $e');
    }
  }

  Future<void> _cargar() async {
    setState(() {
      _loading = true;
      _loadingStart = DateTime.now();
    });
    try {
      final lista = await _equipoController.getEquiposLocal();
      setState(() {
        _equipos = lista;
        _aplicar();
      });
    } catch (e) {
      debugPrint('Error cargar equipos: $e');
    } finally {
      final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
      final remain = _skeletonMinMs - elapsed;
      await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
      if (mounted) setState(() => _loading = false);
    }
  }

  void _aplicar() {
    List<Equipo> l = List.from(_equipos);
    if (_busqueda.isNotEmpty) {
      l = l.where((e) => (e.aeqNombre ?? '').toLowerCase().contains(_busqueda.toLowerCase())).toList();
    }
    l.sort((a, b) => (a.aeqNombre ?? '').compareTo(b.aeqNombre ?? ''));
    setState(() {
      _filtrados = l;
      _pagina = 0;
    });
  }

  List<Equipo> get _paginaEquipos {
    final ini = _pagina * _tamanoPagina;
    final fin = ini + _tamanoPagina;
    if (ini >= _filtrados.length) return [];
    return _filtrados.sublist(ini, fin > _filtrados.length ? _filtrados.length : fin);
  }

  void _cambiarPagina(int d) {
    final maxPag = (_filtrados.length / _tamanoPagina).ceil();
    setState(() => _pagina = (_pagina + d).clamp(0, maxPag - 1));
  }

  void _nuevoEquipo() {
    Navigator.pushNamed(context, '/equipo_form', arguments: {'editar': false, 'id': 0}).then((_) => _cargar());
  }

  void _editarEquipo(Equipo e) {
    Navigator.pushNamed(context, '/equipo_form', arguments: {'editar': true, 'id': e.id}).then((_) => _cargar());
  }

  Future<void> _verUsuariosAsignados(Equipo e) async {
    final usuarios = await _usuarioDao.getUsuarios();
    final asignados = await _equipoUsuarioDao.getUsuarioIdsByEquipo(e.id ?? 0);
    if (!mounted) return;
    await showAssignUsersSheet(
      context: context,
      usuarios: usuarios,
      assignedLocalIds: asignados,
      title: 'Usuarios del equipo "${e.aeqNombre ?? ''}"',
      onAssign: (u) async {
        final uid = u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
        if ((e.id ?? 0) == 0 || uid == 0) return;
        await _equipoUsuarioDao.insertEquipoUsuarioIfNotExists(e.id!, uid);
        if (mounted) setState(() {});
      },
      onUnassign: (u) async {
        final uid = u.id ?? int.tryParse(u.ausId ?? '') ?? 0;
        if ((e.id ?? 0) == 0 || uid == 0) return;
        await _equipoUsuarioDao.deleteRelacion(e.id!, uid);
        if (mounted) setState(() {});
      },
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Gestión de Equipos'),
        backgroundColor: colors.primary,
        elevation: 2,
        actions: [
          if (_permisoEditar)
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Nuevo equipo',
              onPressed: _nuevoEquipo,
            ),
        ],
      ),
    body: _loading
      ? const _EquiposSkeleton()
          : RefreshIndicator(
              onRefresh: _cargar,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: 'Buscar equipo...',
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              suffixIcon: _busqueda.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        setState(() => _busqueda = '');
                                        _aplicar();
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: _permisoVer
                                ? (v) {
                                    setState(() => _busqueda = v);
                                    _aplicar();
                                  }
                                : null,
                            enabled: _permisoVer,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: _filtrados.isEmpty
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 8),
                              const Text('No hay equipos disponibles'),
                              const SizedBox(height: 8),
                              if (_permisoEditar)
                                TextButton.icon(onPressed: _nuevoEquipo, icon: const Icon(Icons.add), label: const Text('Crear primer equipo')),
                            ],
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: _paginaEquipos.length,
                            itemBuilder: (_, i) {
                              final e = _paginaEquipos[i];
                              final isExpanded = _expandedEquipos.contains(e.id ?? -1);
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 6, offset: const Offset(0, 2)),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    ListTile(
                                      onTap: _permisoVer ? () => _editarEquipo(e) : null,
                                      leading: Builder(builder: (_) {
                                        final idx = _colorIndexForEquipo(e);
                                        final palette = _iconPalettes[idx];
                                        return CircleAvatar(
                                          backgroundColor: palette.shade50,
                                          child: Icon(
                                            Icons.route_outlined,
                                            color: palette.shade700,
                                          ),
                                        );
                                      }),
                                      title: Text(e.aeqNombre ?? 'Sin nombre', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: null,
                                      trailing: Wrap(
                                        spacing: 6,
                                        children: [
                                          if (_permisoEditar)
                                            IconButton(
                                              tooltip: 'Gestionar usuarios (+)',
                                              onPressed: () => _verUsuariosAsignados(e),
                                              icon: const Icon(Icons.person_add_alt_1_outlined),
                                            ),
                                          IconButton(
                                            tooltip: isExpanded ? 'Ocultar top 5 usuarios' : 'Ver top 5 usuarios',
                                            onPressed: () {
                                              final id = e.id ?? -1;
                                              if (id == -1) return;
                                              setState(() {
                                                if (isExpanded) {
                                                  _expandedEquipos.remove(id);
                                                } else {
                                                  _expandedEquipos.add(id);
                                                }
                                              });
                                            },
                                            icon: Icon(isExpanded ? Icons.expand_less : Icons.expand_more),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AnimatedCrossFade(
                                      crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                                      duration: const Duration(milliseconds: 200),
                                      firstChild: const SizedBox.shrink(),
                                      secondChild: _TopUsuariosEquipo(equipo: e, dao: _equipoUsuarioDao),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),

                  if (_filtrados.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(icon: const Icon(Icons.chevron_left), onPressed: _pagina > 0 ? () => _cambiarPagina(-1) : null),
                          Text('Página ${_pagina + 1} de ${(_filtrados.length / _tamanoPagina).ceil()}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          IconButton(icon: const Icon(Icons.chevron_right), onPressed: (_pagina + 1) * _tamanoPagina < _filtrados.length ? () => _cambiarPagina(1) : null),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _EquiposSkeleton extends StatelessWidget {
  const _EquiposSkeleton();

  Widget _tile() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: const [
          ShimmerCircle(size: 48),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ShimmerBox(height: 16, width: 180),
              SizedBox(height: 8),
              ShimmerBox(height: 12, width: 120),
            ]),
          ),
          SizedBox(width: 12),
          ShimmerBox(height: 28, width: 28, radius: 8),
          SizedBox(width: 8),
          ShimmerBox(height: 28, width: 28, radius: 8),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 8,
      itemBuilder: (_, __) => _tile(),
    );
  }
}

class _TopUsuariosEquipo extends StatelessWidget {
  final Equipo equipo;
  final EquipoUsuarioDao dao;

  const _TopUsuariosEquipo({required this.equipo, required this.dao});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<List<Usuario>>(
      future: dao.getUsuariosActivosDeEquipo(equipo.id ?? 0),
      builder: (context, snapshot) {
        final users = (snapshot.data ?? const <Usuario>[]).take(5).toList();
        if (users.isEmpty) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.people_outline, color: colors.secondary, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Sin usuarios asignados', style: TextStyle(fontSize: 13))),
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            children: [
              for (final u in users)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      // Ícono minimalista y corporativo para usuario
                      const Icon(Icons.account_circle_outlined, size: 18, color: Colors.blueGrey),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          u.ausNombre ?? 'Sin nombre',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blueGrey.shade50,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          (u.perfiles ?? '').isEmpty ? '—' : (u.perfiles ?? ''),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Ver perfil',
                        icon: const Icon(Icons.visibility_outlined, size: 20),
                        onPressed: () => showUserProfileViewer(context: context, usuario: u),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
