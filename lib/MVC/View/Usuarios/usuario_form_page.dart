import 'package:flutter/material.dart';
import 'package:nexa/Widgets/shimmer.dart';
import 'package:nexa/MVC/Controller/usuario_controller.dart';
import 'package:nexa/MVC/Models/usuario.dart';
import 'package:nexa/MVC/Models/respuesta.dart';
import 'package:nexa/SQLite/perfiles_dao.dart';
import 'package:nexa/MVC/Models/perfiles.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Services/permission_helper.dart';

class UsuarioFormPage extends StatefulWidget {
  const UsuarioFormPage({super.key});

  @override
  State<UsuarioFormPage> createState() => _UsuarioFormPageState();
}

class _UsuarioFormPageState extends State<UsuarioFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _controller = UsuarioController();
  final _perfilesDao = PerfilesDao();

  final _nombreCtrl = TextEditingController();
  final _loginCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();

  bool _habilitado = true;
  bool _ocultar = false;
  bool _verPassword = false;
  Usuario? _usuario;
  bool _inicializado = false;
  bool _isLoading = true; // Skeleton loading UI
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200; // mantener shimmer visible ~1.2s

  List<Perfiles> _perfilesDisponibles = [];
  List<String> _perfilesSeleccionados = [];

  bool _permisoEditar = true; // Por defecto, se asume que se puede editar

  @override
  void initState() {
    super.initState();
    _cargarPerfilesLocales();
    _verificarPermisos();
  }

  Future<void> _cargarPerfilesLocales() async {
    final perfiles = await _perfilesDao.getPerfiles();
    setState(() => _perfilesDisponibles = perfiles);
  }

  Future<void> _verificarPermisos() async {
    try {
      final permisoMenu = await PermissionHelper.instance.get(menuId: 1, nameContains: 'usuario');
      setState(() {
        _permisoEditar = permisoMenu.canCreateEdit;
      });
    } catch (e) {
      debugPrint("Error al verificar permisos: $e");
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _loginCtrl.dispose();
    _passwordCtrl.dispose();
    _correoCtrl.dispose();
    _telefonoCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inicializado) return;
    _loadingStart = DateTime.now();

    final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    if (args != null) {
      final editar = args['editar'] as bool? ?? false;
      final id = args['id'] as int? ?? 0;

      if (editar) {
        // Cargar datos del usuario existente desde la base de datos
        _cargarUsuarioExistente(id);
      } else {
        // Crear un nuevo usuario
        _usuario = Usuario(id: 0);
        final elapsed = DateTime.now().difference(_loadingStart!).inMilliseconds;
        final remain = _skeletonMinMs - elapsed;
        Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0), () {
          if (mounted) setState(() => _isLoading = false);
        });
      }
    }

    _inicializado = true;
  }

  Future<void> _cargarUsuarioExistente(int id) async {
    try {
      final usuario = await _controller.usuarioDao.getUsuarioById(id);
      if (usuario != null) {
        setState(() {
          _usuario = usuario;
          _nombreCtrl.text = usuario.ausNombre ?? '';
          _loginCtrl.text = usuario.ausLogin ?? '';
          _passwordCtrl.text = usuario.ausPassword ?? '';
          _correoCtrl.text = usuario.ausCorreo ?? '';
          _telefonoCtrl.text = usuario.ausTelefono ?? '';
          _habilitado = usuario.ausHabilitado ?? true;
          _ocultar = usuario.ausOcultar ?? false;
          if (usuario.idPerfiles != null && usuario.idPerfiles!.isNotEmpty) {
            _perfilesSeleccionados = usuario.idPerfiles!.split(',').map((e) => e.trim()).toList();
          }
        });
        final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
        final remain = _skeletonMinMs - elapsed;
        await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error al cargar el usuario existente: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final nuevoUsuario = Usuario(
      id: _usuario?.id,
      ausId: _usuario?.ausId,
      ausNexaCliente: SessionManager().clienteId.toString(),
      ausNombre: _nombreCtrl.text.trim(),
      ausLogin: _loginCtrl.text.trim(),
      ausPassword: _passwordCtrl.text.trim(),
      ausCorreo: _correoCtrl.text.trim(),
      ausTelefono: _telefonoCtrl.text.trim(),
      ausHabilitado: _habilitado,
      ausOcultar: _ocultar,
      idPerfiles: _perfilesSeleccionados.join(','),
      enviado: 0,
    );

    Respuesta respuesta;

    if (_usuario?.id == 0) {
      respuesta = await _controller.insertClienteUsuario(nuevoUsuario);
    } else {
      respuesta = await _controller.updateClienteUsuario(nuevoUsuario);
    }

    if (!mounted) return;
    final msg = respuesta.detalle ?? "Operación completada";
    if (respuesta.error ?? false) {
      AppSnackBar.error(context, msg);
    } else {
      AppSnackBar.success(context, msg);
    }

    Navigator.pop(context);
  }

  void _mostrarSelectorPerfiles() {
    List<String> seleccionTemp = List.from(_perfilesSeleccionados);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF9FAFF),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                top: 24,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "Seleccionar Perfiles",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0A2463),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _perfilesDisponibles.map((perfil) {
                      final id = perfil.perfilId?.toString() ?? '';
                      final seleccionado = seleccionTemp.contains(id);
                      return FilterChip(
                        label: Text(
                          perfil.perfilNombre ?? 'Sin nombre',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        selected: seleccionado,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              seleccionTemp.add(id);
                            } else {
                              seleccionTemp.remove(id);
                            }
                          });
                        },
                        selectedColor:
                        const Color.fromARGB(255, 118, 218, 246).withOpacity(0.2),
                        checkmarkColor: const Color.fromARGB(255, 0, 0, 0),
                        backgroundColor: Colors.white,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text("Confirmar selección"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2463),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      setState(() =>
                          _perfilesSeleccionados = List.from(seleccionTemp));
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isEdit = _usuario?.ausId != null;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(isEdit ? "Editar Usuario" : "Nuevo Usuario"),
        backgroundColor: colors.primary,
        elevation: 2,
      ),
      body: _isLoading
          ? const _UsuarioFormSkeleton()
          : SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(Icons.badge_outlined, "Datos del Usuario"),
              _campo("Nombre completo", _nombreCtrl, Icons.person, true, enabled: _permisoEditar),
              _campo("Usuario (Login)", _loginCtrl, Icons.account_circle, true, enabled: _permisoEditar),
              _campoPassword(enabled: _permisoEditar),
              _campo("Correo electrónico", _correoCtrl, Icons.email_outlined, false, enabled: _permisoEditar),
              _campo("Teléfono", _telefonoCtrl, Icons.phone, false, enabled: _permisoEditar),

              const SizedBox(height: 16),
              _sectionTitle(Icons.security_outlined, "Perfiles Asignados"),
              _bloquePerfiles(enabled: _permisoEditar),

              const SizedBox(height: 16),
              _sectionTitle(Icons.tune, "Configuración"),
              _bloqueConfiguracion(colors, enabled: _permisoEditar),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _isLoading ? null : (_permisoEditar ? _botonGuardar(colors) : null),
    );
  }

  Widget _bloquePerfiles({bool enabled = true}) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Perfiles",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFF0A2463),
                  ),
                ),
                if (enabled)
                  IconButton(
                    icon: const Icon(Icons.edit, color: Color.fromARGB(255, 34, 39, 144)),
                    tooltip: "Editar perfiles",
                    onPressed: _mostrarSelectorPerfiles,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_perfilesSeleccionados.isEmpty)
              const Text(
                "No se han seleccionado perfiles.",
                style: TextStyle(color: Colors.black54, fontSize: 13),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _perfilesSeleccionados.map((id) {
                  final perfil = _perfilesDisponibles.firstWhere(
                    (p) => p.perfilId.toString() == id,
                    orElse: () => Perfiles(perfilId: id, perfilNombre: 'Desconocido'),
                  );

                  return Chip(
                    label: Text(
                      perfil.perfilNombre ?? 'Desconocido',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color.fromARGB(255, 0, 0, 0),
                      ),
                    ),
                    backgroundColor: const Color.fromARGB(255, 118, 218, 246).withOpacity(0.2),
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bloqueConfiguracion(ColorScheme colors, {bool enabled = true}) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          SwitchListTile(
            title: const Text("Habilitado"),
            value: _habilitado,
            activeColor: colors.primary,
            onChanged: enabled ? (v) => setState(() => _habilitado = v) : null,
          ),
          SwitchListTile(
            title: const Text("Ocultar usuario"),
            value: _ocultar,
            activeColor: colors.primary,
            onChanged: enabled ? (v) => setState(() => _ocultar = v) : null,
          ),
        ],
      ),
    );
  }

  Widget _botonGuardar(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        icon: const Icon(Icons.save_rounded),
        label: const Text("Guardar", style: TextStyle(fontSize: 16)),
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: _guardar,
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF0A2463)),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Color(0xFF0A2463),
            ),
          ),
        ],
      ),
    );
  }

  Widget _campo(String label, TextEditingController ctrl, IconData icon, bool obligatorio, {bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: ctrl,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color.fromARGB(255, 34, 39, 144)),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: obligatorio ? (v) => v!.isEmpty ? "Campo obligatorio" : null : null,
      ),
    );
  }

  Widget _campoPassword({bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: _passwordCtrl,
        obscureText: !_verPassword,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: "Contraseña",
          prefixIcon: const Icon(Icons.lock_outline, color: const Color.fromARGB(255, 34, 39, 144)),
          suffixIcon: enabled
              ? IconButton(
                  icon: Icon(
                    _verPassword ? Icons.visibility : Icons.visibility_off,
                    color: const Color.fromARGB(255, 34, 39, 144),
                  ),
                  onPressed: () => setState(() => _verPassword = !_verPassword),
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: (v) => v == null || v.isEmpty ? "Campo obligatorio" : null,
      ),
    );
  }
}

class _UsuarioFormSkeleton extends StatelessWidget {
  const _UsuarioFormSkeleton();

  Widget _bar({double height = 16, double width = double.infinity, double radius = 8}) {
    return ShimmerBox(height: height, width: width, radius: radius);
  }

  Widget _fieldSkeleton() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bar(width: 140, height: 14),
          const SizedBox(height: 10),
          ShimmerBox(height: 50, radius: 12),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.badge_outlined, color: Color(0xFF0A2463)),
            const SizedBox(width: 8),
            _bar(width: 160, height: 18),
          ]),
          const SizedBox(height: 12),
          _fieldSkeleton(),
          _fieldSkeleton(),
          _fieldSkeleton(),
          _fieldSkeleton(),
          _fieldSkeleton(),
          const SizedBox(height: 16),
          Row(children: [
            const Icon(Icons.security_outlined, color: Color(0xFF0A2463)),
            const SizedBox(width: 8),
            _bar(width: 180, height: 18),
          ]),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(4, (i) => _bar(width: 80 + (i * 10), height: 26, radius: 999)),
          ),
          const SizedBox(height: 16),
          Row(children: [
            const Icon(Icons.tune, color: Color(0xFF0A2463)),
            const SizedBox(width: 8),
            _bar(width: 140, height: 18),
          ]),
          const SizedBox(height: 12),
          ShimmerBox(height: 96, radius: 12),
          const SizedBox(height: 40),
          Align(
            alignment: Alignment.centerRight,
            child: ShimmerBox(height: 44, width: 140, radius: 12),
          ),
        ],
      ),
    );
  }
}

// ShimmerBox and ShimmerCircle are provided by Widgets/shimmer.dart
