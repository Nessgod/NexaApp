import 'package:nexa/MVC/Models/cliente.dart';
import 'database_helper.dart';

class ClienteDao {
  final dbHelper = DatabaseHelper();

  Future<int> insertCliente(Cliente c) async {
    final db = await dbHelper.database;
    return await db.insert('Cliente', c.toJson());
  }

  Future<int> updateCliente(Cliente c) async {
    final db = await dbHelper.database;
    if (c.id == null) return 0;
    return await db.update('Cliente', c.toJson(), where: 'id = ?', whereArgs: [c.id]);
  }

  Future<void> deleteClienteLocal(int id) async {
    final db = await dbHelper.database;
    await db.delete('Cliente', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Cliente>> getClientes({String? filtro}) async {
    final db = await dbHelper.database;
    List<Map<String, Object?>> rows;
    if (filtro != null && filtro.trim().isNotEmpty) {
      final q = '%${filtro.trim()}%';
      rows = await db.query('Cliente',
          where: 'acl_nombre LIKE ? OR acl_direccion LIKE ? OR acl_direccion_numero LIKE ?',
          whereArgs: [q, q, q],
          orderBy: 'acl_nombre COLLATE NOCASE ASC');
    } else {
      rows = await db.query('Cliente', orderBy: 'acl_nombre COLLATE NOCASE ASC');
    }
    return rows.map((e) => Cliente.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> clearClientesSincronizados() async {
    final db = await dbHelper.database;
    await db.delete('Cliente', where: 'enviado = 1');
  }

  Future<Cliente?> getClienteByServerId(int serverId) async {
    final db = await dbHelper.database;
    final rows = await db.query('Cliente', where: 'acl_id = ?', whereArgs: [serverId], limit: 1);
    if (rows.isEmpty) return null;
    return Cliente.fromJson(Map<String, dynamic>.from(rows.first));
  }
}