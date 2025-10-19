import 'package:flutter/material.dart';
import 'package:nexa/MVC/Controller/usuario_controller.dart';
import 'package:nexa/MVC/Models/usuario.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:nexa/Services/permission_helper.dart';
import 'package:nexa/Widgets/shimmer.dart';

class GestionUsuariosPage extends StatefulWidget {
  const GestionUsuariosPage({super.key});

  @override
  State<GestionUsuariosPage> createState() => _GestionUsuariosPageState();
}

class _GestionUsuariosPageState extends State<GestionUsuariosPage> {
  final UsuarioController _usuarioController = UsuarioController();
  List<Usuario> _usuarios = [];
  List<Usuario> _usuariosFiltrados = [];

  bool _mostrarOcultos = false;
  bool _mostrarInactivos = false;
  bool _ordenAsc = true;
  bool _loading = true;
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200;
  bool _online = true;
  bool _permisoVer = false;
  bool _permisoEditar = false;

  String _busqueda = '';
  int _paginaActual = 0;
  final int _tamanoPagina = 8;

  int? _miUsuarioId;

  @override
  void initState() {
    super.initState();
    _cargarPermisos();
    _cargarUsuarios();
  }

  Future<void> _cargarPermisos() async {
    try {
      final permisoGestionUsuarios = await PermissionHelper.instance.get(menuId: 1, nameContains: 'usuario');
      setState(() {
        _permisoVer = permisoGestionUsuarios.canView;
        _permisoEditar = permisoGestionUsuarios.canCreateEdit;
      });
    } catch (e) {
      debugPrint("❌ Error al cargar permisos: $e");
    }
  }

  Future<void> _cargarUsuarios() async {
    setState(() {
      _loading = true;
      _loadingStart = DateTime.now();
    });
    try {
      final session = SessionManager();
      _miUsuarioId = session.usuarioId;

      final conexion = await Connectivity().checkConnectivity();
      _online = conexion != ConnectivityResult.none;

      final usuariosLocales = await _usuarioController.usuarioDao.getUsuarios();
      setState(() {
        _usuarios = usuariosLocales;
        _aplicarFiltros();
      });
    } catch (e) {
      debugPrint("❌ Error al cargar usuarios locales: $e");
    } finally {
      final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
      final remain = _skeletonMinMs - elapsed;
      await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
      if (mounted) setState(() => _loading = false);
    }
  }

  void _aplicarFiltros() {
    List<Usuario> lista = List.from(_usuarios);

    if (!_mostrarOcultos) {
      lista = lista.where((u) => !(u.ausOcultar ?? false)).toList();
    }
    if (!_mostrarInactivos) {
      lista = lista.where((u) => u.ausHabilitado ?? false).toList();
    }
    if (_busqueda.isNotEmpty) {
      lista = lista
          .where((u) =>
              (u.ausNombre ?? '').toLowerCase().contains(_busqueda.toLowerCase()) ||
              (u.ausLogin ?? '').toLowerCase().contains(_busqueda.toLowerCase()))
          .toList();
    }

    lista.sort((a, b) => _ordenAsc
        ? (a.ausNombre ?? '').compareTo(b.ausNombre ?? '')
        : (b.ausNombre ?? '').compareTo(a.ausNombre ?? ''));

    if (_miUsuarioId != null) {
      final tuUsuario = lista.where((u) => u.ausId == _miUsuarioId.toString()).toList();
      lista.removeWhere((u) => u.ausId == _miUsuarioId.toString());
      lista.insertAll(0, tuUsuario);
    }

    setState(() {
      _usuariosFiltrados = lista;
      _paginaActual = 0;
    });
  }

  List<Usuario> get _paginaUsuarios {
    final inicio = _paginaActual * _tamanoPagina;
    final fin = inicio + _tamanoPagina;
    if (inicio >= _usuariosFiltrados.length) return [];
    return _usuariosFiltrados.sublist(
      inicio,
      fin > _usuariosFiltrados.length ? _usuariosFiltrados.length : fin,
    );
  }

  void _cambiarPagina(int delta) {
    final maxPag = (_usuariosFiltrados.length / _tamanoPagina).ceil();
    setState(() {
      _paginaActual = (_paginaActual + delta).clamp(0, maxPag - 1);
    });
  }

  void _nuevoUsuario() {
    Navigator.pushNamed(context, '/usuario_form', arguments: {'editar': false, 'id': 0})
        .then((_) => _cargarUsuarios());
  }

  void _editarUsuario(Usuario usuario) {
    Navigator.pushNamed(context, '/usuario_form', arguments: {'editar': true, 'id': usuario.id})
        .then((_) => _cargarUsuarios());
  }

  Future<void> _abrirMenuFiltros(Offset offset) async {
    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(offset.dx, offset.dy, offset.dx + 1, 0),
      items: [
        CheckedPopupMenuItem(
            value: 'ocultos',
            checked: _mostrarOcultos,
            child: const Text('Mostrar ocultos')),
        CheckedPopupMenuItem(
            value: 'inactivos',
            checked: _mostrarInactivos,
            child: const Text('Mostrar inactivos')),
        const PopupMenuDivider(),
        CheckedPopupMenuItem(
            value: 'orden', checked: _ordenAsc, child: const Text('Ordenar A-Z')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'limpiar', child: Text('Restablecer filtros')),
      ],
    );

    if (result == 'ocultos') _mostrarOcultos = !_mostrarOcultos;
    if (result == 'inactivos') _mostrarInactivos = !_mostrarInactivos;
    if (result == 'orden') _ordenAsc = !_ordenAsc;
    if (result == 'limpiar') {
      _mostrarOcultos = false;
      _mostrarInactivos = false;
      _ordenAsc = true;
      _busqueda = '';
    }
    _aplicarFiltros();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Gestión de Usuarios'),
        backgroundColor: colors.primary,
        elevation: 2,
        actions: [
          if (_permisoEditar)
            IconButton(
              icon: const Icon(Icons.person_add_alt_1_rounded),
              tooltip: 'Nuevo usuario',
              onPressed: _nuevoUsuario,
            ),
        ],
      ),
    body: _loading
      ? const _UsuariosSkeleton()
          : RefreshIndicator(
              onRefresh: _cargarUsuarios,
              child: Column(
                children: [
                  if (!_online)
                    Container(
                      width: double.infinity,
                      color: Color(0xFFD93B65),
                      padding: const EdgeInsets.all(8),
                      child: const Center(
                        child: Text('Sin conexión — Modo Offline',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),

                  // BUSCADOR
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                            child: TextField(
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: 'Buscar usuario...',
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                suffixIcon: _busqueda.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear),
                                        onPressed: () {
                                          setState(() => _busqueda = '');
                                          _aplicarFiltros();
                                        },
                                      )
                                    : null,
                              ),
                              onChanged: _permisoVer
                                  ? (valor) {
                                      setState(() => _busqueda = valor);
                                      _aplicarFiltros();
                                    }
                                  : null,
                              enabled: _permisoVer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.filter_alt_rounded),
                          tooltip: 'Filtros',
                          onPressed: _permisoVer
                              ? () {
                                  final box = context.findRenderObject() as RenderBox;
                                  final pos = box.localToGlobal(Offset.zero);
                                  _abrirMenuFiltros(pos);
                                }
                              : null,
                        ),
                      ],
                    ),
                  ),

                  // LISTADO DE USUARIOS
                  Expanded(
                    child: _usuariosFiltrados.isEmpty
                        ? const Center(
                            child: Text("No hay usuarios disponibles"),
                          )
                        : ScrollConfiguration(
                            behavior: const _SmoothScrollBehavior(),
                            child: ListView.builder(
                              physics: const BouncingScrollPhysics(),
                              itemCount: _paginaUsuarios.length,
                              itemBuilder: (context, i) {
                                final u = _paginaUsuarios[i];
                                final soyYo = u.ausId == _miUsuarioId?.toString();

                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.08),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: ListTile(
                                    onTap: () => _editarUsuario(u),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    leading: CircleAvatar(
                                      radius: 26,
                                      backgroundColor: soyYo
                                          ? colors.primary.withOpacity(0.15)
                                          : colors.secondary.withOpacity(0.15),
                                      child: Icon(
                                        soyYo ? Icons.person_pin : Icons.person_outline,
                                        color: soyYo ? colors.primary : colors.secondary,
                                        size: 28,
                                      ),
                                    ),
                                    title: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            soyYo ? 'Tú' : (u.ausNombre ?? 'Sin nombre'),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 17,
                                              color: soyYo ? colors.primary : colors.onSurface,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Chip(
                                          label: Text(
                                            u.ausHabilitado == true ? 'Activo' : 'Inactivo',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                          backgroundColor: u.ausHabilitado == true
                                              ? Colors.green.shade100
                                              : Colors.red.shade100,
                                          side: BorderSide.none,
                                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ],
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (u.ausTelefono?.isNotEmpty ?? false)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 0),
                                            child: Text(
                                              u.ausTelefono!,
                                              style: TextStyle(
                                                color: Colors.grey.shade700,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        if (soyYo)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 0),
                                            
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),

                  //  PAGINACIÓN
                  if (_usuariosFiltrados.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed:
                                _paginaActual > 0 ? () => _cambiarPagina(-1) : null,
                          ),
                          Text(
                            'Página ${_paginaActual + 1} de ${(_usuariosFiltrados.length / _tamanoPagina).ceil()}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: (_paginaActual + 1) * _tamanoPagina <
                                    _usuariosFiltrados.length
                                ? () => _cambiarPagina(1)
                                : null,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

// 🔹 Scroll fluido tipo iOS
class _SmoothScrollBehavior extends ScrollBehavior {
  const _SmoothScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

class _UsuariosSkeleton extends StatelessWidget {
  const _UsuariosSkeleton();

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
        children: [
          const ShimmerCircle(size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              ShimmerBox(height: 16, width: 160),
              SizedBox(height: 8),
              ShimmerBox(height: 12, width: 100),
            ]),
          ),
          const SizedBox(width: 12),
          const ShimmerBox(height: 28, width: 80, radius: 999),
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
