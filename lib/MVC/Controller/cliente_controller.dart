import 'package:nexa/MVC/Models/cliente.dart';
import 'package:nexa/SQLite/cliente_dao.dart';
import 'package:nexa/Services/permission_helper.dart';

class ClienteController {
  final dao = ClienteDao();

  Future<List<Cliente>> listarClientes({String? filtro}) async {
    return await dao.getClientes(filtro: filtro);
  }

  Future<void> guardarCliente(Cliente c) async {
    // Permisos: crear/editar según perfiles del usuario
    final puedeEditar = await _puedeCrearEditar();
    if (!puedeEditar) {
      throw Exception('No tienes permisos para crear/editar clientes');
    }

    // Validaciones mínimas
    if ((c.aclNombre ?? '').trim().isEmpty) {
      throw Exception('El nombre es requerido');
    }

    // Marcar como local (no enviado)
    c.enviado = 0;
    c.actualizado = (c.id != null) ? 1 : 0;

    if (c.id == null) {
      await dao.insertCliente(c);
    } else {
      await dao.updateCliente(c);
    }
  }

  Future<bool> _puedeCrearEditar() async {
    final perms = await PermissionHelper.instance.forClientes();
    return perms.canCreateEdit;
  }
}