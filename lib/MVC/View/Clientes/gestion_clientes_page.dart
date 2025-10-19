import 'package:flutter/material.dart';
import 'package:nexa/MVC/Controller/cliente_controller.dart';
import 'package:nexa/MVC/Models/cliente.dart';
import 'package:nexa/MVC/View/Clientes/cliente_form_page.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/Services/permission_helper.dart';
import 'package:nexa/Widgets/shimmer.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';

class GestionClientesPage extends StatefulWidget {
  const GestionClientesPage({super.key});

  @override
  State<GestionClientesPage> createState() => _GestionClientesPageState();
}

class _GestionClientesPageState extends State<GestionClientesPage> {
  final _controller = ClienteController();
  final _busquedaCtrl = TextEditingController();
  final session = SessionManager();

  List<Cliente> _clientes = [];
  bool _loading = true;
  bool _canCreateEdit = false;
  bool _canView = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await session.loadSessionData();
      // Permisos centralizados
      final perms = await PermissionHelper.instance.forClientes();
      _canView = perms.canView;
      _canCreateEdit = perms.canCreateEdit;
      await _load();
    } catch (e) {
      AppSnackBar.error(context, 'Error: $e');
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _controller.listarClientes(filtro: _busquedaCtrl.text);
      setState(() => _clientes = list);
    } catch (e) {
      AppSnackBar.error(context, 'No se pudieron cargar clientes: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('Gestión de clientes')),
      floatingActionButton: _canCreateEdit
          ? FloatingActionButton(
              onPressed: () async {
                final ok = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ClienteFormPage()),
                );
                if (ok == true) _load();
              },
              child: const Icon(Icons.add),
            )
          : null,
      body: !_canView
          ? const Center(child: Text('No tienes permisos para ver esta vista'))
          : Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(
              controller: _busquedaCtrl,
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o dirección...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _busquedaCtrl.clear();
                    _load();
                  },
                ),
              ),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const _ClientesSkeleton()
                  : _clientes.isEmpty
                      ? const Center(child: Text('Sin clientes'))
                      : ListView.builder(
                          itemCount: _clientes.length,
                          itemBuilder: (_, i) {
                            final c = _clientes[i];
                            return Card(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: primary.withOpacity(0.1),
                                  child: const Icon(Icons.business, color: Colors.black54),
                                ),
                                title: Text(c.aclNombre ?? '—'),
                                subtitle: Text(c.direccionCompleta),
                                trailing: _canCreateEdit
                                    ? IconButton(
                                        icon: const Icon(Icons.edit),
                                        onPressed: () async {
                                          final ok = await Navigator.push(
                                            context,
                                            MaterialPageRoute(builder: (_) => ClienteFormPage(cliente: c)),
                                          );
                                          if (ok == true) _load();
                                        },
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
            )
          ],
        ),
      ),
    );
  }
}

class _ClientesSkeleton extends StatelessWidget {
  const _ClientesSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemBuilder: (_, __) => const ListTile(
        leading: ShimmerCircle(size: 40),
        title: ShimmerBox(height: 16, width: 180),
        subtitle: Padding(
          padding: EdgeInsets.only(top: 6.0),
          child: ShimmerBox(height: 12, width: 220),
        ),
      ),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemCount: 8,
    );
  }
}