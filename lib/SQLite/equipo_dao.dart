import 'database_helper.dart';
import '../MVC/Models/equipo.dart';
import '../MVC/Models/equipo_usuario.dart';
import '../MVC/Models/usuario.dart';

class EquipoDao {
  final dbHelper = DatabaseHelper();

  Future<void> insertEquipo(Equipo equipo) async {
    final db = await dbHelper.database;
    equipo.enviado ??= 0;
    equipo.actualizado ??= 0;

    // Actualiza si existe por aeq_id (ID de servidor válido > 0)
    if (equipo.aeqId != null && (equipo.aeqId ?? 0) > 0) {
      final exists = await db.query('Equipo', where: 'aeq_id = ?', whereArgs: [equipo.aeqId]);
      if (exists.isNotEmpty) {
        final existingId = exists.first['id'];
        if (existingId is int) {
          equipo.id = existingId;
        } else if (existingId is String) equipo.id = int.tryParse(existingId);
        await updateEquipo(equipo);
        return;
      }
    }

    // Actualiza si existe por id local
    if (equipo.id != null && equipo.id! > 0) {
      final exists = await db.query('Equipo', where: 'id = ?', whereArgs: [equipo.id]);
      if (exists.isNotEmpty) {
        await updateEquipo(equipo);
        return;
      }
    }

    final data = equipo.toJson();
    data.remove('id');
    equipo.id = await db.insert('Equipo', data);
  }

  Future<void> updateEquipo(Equipo equipo) async {
    final db = await dbHelper.database;
    await db.update('Equipo', equipo.toJson(), where: 'id = ?', whereArgs: [equipo.id]);
  }

  Future<List<Equipo>> getEquipos() async {
    final db = await dbHelper.database;
    final result = await db.query('Equipo', orderBy: 'aeq_nombre ASC');
    return result.map((e) => Equipo.fromJson(e)).toList();
  }

  Future<Equipo?> getEquipoById(int id) async {
    final db = await dbHelper.database;
    final result = await db.query('Equipo', where: 'id = ?', whereArgs: [id], limit: 1);
    if (result.isEmpty) return null;
    return Equipo.fromJson(result.first);
  }

  Future<Equipo?> getEquipoByServerId(int aeqId) async {
    final db = await dbHelper.database;
    final result = await db.query('Equipo', where: 'aeq_id = ?', whereArgs: [aeqId], limit: 1);
    if (result.isEmpty) return null;
    return Equipo.fromJson(result.first);
  }

  Future<List<Equipo>> getEquiposPendientes() async {
    final db = await dbHelper.database;
    final result = await db.query('Equipo', where: 'enviado = 0 OR actualizado = 1', orderBy: 'id ASC');
    return result.map((e) => Equipo.fromJson(e)).toList();
  }

  Future<void> updateEquipoEnviado(int idLocal, int aeqId) async {
    final db = await dbHelper.database;
    await db.update('Equipo', {'aeq_id': aeqId, 'enviado': 1, 'actualizado': 0}, where: 'id = ?', whereArgs: [idLocal]);
  }

  Future<void> clearEquiposSincronizados() async {
    final db = await dbHelper.database;
    await db.delete('Equipo', where: 'enviado = ?', whereArgs: [1]);
  }
}

class EquipoUsuarioDao {
  final dbHelper = DatabaseHelper();

  /// Intenta resolver el ID local del equipo a partir de un id dado que puede ser
  /// - id local (Equipo.id) o
  /// - id de servidor (Equipo.aeq_id)
  /// Retorna null si no logra resolver.
  Future<int?> _resolveLocalEquipoId(int equipoId) async {
    final db = await dbHelper.database;
    // ¿Existe como id local?
    final byLocal = await db.query('Equipo', where: 'id = ?', whereArgs: [equipoId], limit: 1);
    if (byLocal.isNotEmpty) {
      final v = byLocal.first['id'];
      if (v is int) return v; if (v is String) return int.tryParse(v);
    }
    // Intentar como id de servidor
    final byServer = await db.query('Equipo', where: 'aeq_id = ?', whereArgs: [equipoId], limit: 1);
    if (byServer.isNotEmpty) {
      final v = byServer.first['id'];
      if (v is int) return v; if (v is String) return int.tryParse(v);
    }
    return null;
  }

  Future<void> insertEquipoUsuario(int equipoId, int usuarioId, {int? aeaId}) async {
    final db = await dbHelper.database;
    await db.insert('EquipoUsuario', {
      'aea_id': aeaId,
      'aea_id_equipo': equipoId,
      'aea_id_usuario': usuarioId,
      'enviado': 0,
    });
  }

  Future<void> insertEquipoUsuarioIfNotExists(int equipoId, int usuarioId, {int? aeaId}) async {
    final db = await dbHelper.database;
    final exists = await db.query(
      'EquipoUsuario',
      where: 'aea_id_equipo = ? AND aea_id_usuario = ?',
      whereArgs: [equipoId, usuarioId],
      limit: 1,
    );
    if (exists.isEmpty) {
      await insertEquipoUsuario(equipoId, usuarioId, aeaId: aeaId);
    }
  }

  Future<List<Map<String, dynamic>>> getUsuariosDeEquipo(int equipoId) async {
    final db = await dbHelper.database;
    int targetId = equipoId;
    // Resolver ID local si fuera necesario
    final resolved = await _resolveLocalEquipoId(equipoId);
    if (resolved != null) targetId = resolved;
    return await db.query('EquipoUsuario', where: 'aea_id_equipo = ? AND eliminado = 0', whereArgs: [targetId]);
  }

  Future<Set<int>> getUsuarioIdsByEquipo(int equipoId) async {
    final rows = await getUsuariosDeEquipo(equipoId);
    final ids = <int>{};
    for (final r in rows) {
      final v = r['aea_id_usuario'];
      if (v is int) ids.add(v);
      if (v is String) {
        final p = int.tryParse(v);
        if (p != null) ids.add(p);
      }
    }
    return ids;
  }

  Future<void> clearEquipoUsuarioByEquipo(int equipoId) async {
    final db = await dbHelper.database;
    await db.delete('EquipoUsuario', where: 'aea_id_equipo = ? AND enviado = 1', whereArgs: [equipoId]);
  }

  Future<List<Map<String, dynamic>>> getPendientes() async {
    final db = await dbHelper.database;
    // Pendientes de alta/actualización: no enviados y NO eliminados
    return await db.query('EquipoUsuario', where: 'enviado = 0 AND eliminado = 0');
  }

  Future<List<Map<String, dynamic>>> getEliminadosPendientes() async {
    final db = await dbHelper.database;
    // Solo los marcados para eliminación, con id de servidor y aún no enviados
    return await db.query(
      'EquipoUsuario',
      where: 'eliminado = 1 AND enviado = 0 AND aea_id IS NOT NULL',
    );
  }

  Future<List<Map<String, dynamic>>> getEliminadosLocalesPendientes() async {
    final db = await dbHelper.database;
    // Eliminados sin id de servidor (nunca sincronizados)
    return await db.query(
      'EquipoUsuario',
      where: 'eliminado = 1 AND enviado = 0 AND aea_id IS NULL',
    );
  }

  Future<void> updateRelacionEnviada(int idLocal, {int? aeaId}) async {
    final db = await dbHelper.database;
    final data = {'enviado': 1};
    if (aeaId != null) data['aea_id'] = aeaId;
    await db.update('EquipoUsuario', data, where: 'id = ?', whereArgs: [idLocal]);
  }

  Future<int> countUsuariosByEquipo(int equipoId) async {
    final db = await dbHelper.database;
    int targetId = equipoId;
    final resolved = await _resolveLocalEquipoId(equipoId);
    if (resolved != null) targetId = resolved;
    final result = await db.rawQuery(
      '''
      SELECT COUNT(DISTINCT U.id) as c
      FROM EquipoUsuario EU
      JOIN Usuario U ON U.id = EU.aea_id_usuario
      WHERE EU.aea_id_equipo = ? AND EU.eliminado = 0
      ''',
      [targetId],
    );
    final c = result.isNotEmpty ? result.first['c'] : 0;
    if (c is int) return c; 
    if (c is String) return int.tryParse(c) ?? 0;
    return 0;
  }

  /// Cuenta usuarios asignados a un equipo por perfiles específicos (2 y 4).
  /// Retorna un mapa con claves 'p2' y 'p4'.
  Future<Map<String, int>> countPerfiles2y4ByEquipo(int equipoId) async {
    final db = await dbHelper.database;
    int targetId = equipoId;
    final resolved = await _resolveLocalEquipoId(equipoId);
    if (resolved != null) targetId = resolved;
    final result = await db.rawQuery(
      '''
      SELECT 
        COUNT(DISTINCT CASE WHEN (',' || U.id_perfiles || ',') LIKE '%,2,%' THEN U.id END) AS p2,
        COUNT(DISTINCT CASE WHEN (',' || U.id_perfiles || ',') LIKE '%,4,%' THEN U.id END) AS p4
      FROM EquipoUsuario EU
      JOIN Usuario U ON U.id = EU.aea_id_usuario
      WHERE EU.aea_id_equipo = ? AND EU.eliminado = 0
      ''',
      [targetId],
    );
    if (result.isEmpty) return {'p2': 0, 'p4': 0};
    final row = result.first;
    int _toInt(dynamic v) => v is int
        ? v
        : (v is String
            ? (int.tryParse(v) ?? 0)
            : (v is num ? v.toInt() : 0));
    return {
      'p2': _toInt(row['p2']),
      'p4': _toInt(row['p4']),
    };
  }

  /// Obtiene usuarios activos (no eliminados) asignados a un equipo, con todos sus campos.
  Future<List<Usuario>> getUsuariosActivosDeEquipo(int equipoId) async {
    final db = await dbHelper.database;
    int targetId = equipoId;
    final resolved = await _resolveLocalEquipoId(equipoId);
    if (resolved != null) targetId = resolved;
    final rows = await db.rawQuery(
      '''
      SELECT U.*
      FROM EquipoUsuario EU
      JOIN Usuario U ON U.id = EU.aea_id_usuario
      WHERE EU.aea_id_equipo = ? AND EU.eliminado = 0
      GROUP BY U.id
      ORDER BY U.aus_nombre ASC
      ''' ,
      [targetId],
    );
    return rows.map((e) => Usuario.fromJson(e)).toList();
  }

  Future<void> deleteRelacion(int equipoId, int usuarioId) async {
    final db = await dbHelper.database;
    // Soft delete: marcar eliminado=1 y enviado=0 para sincronizar la baja
    int updated = await db.update(
      'EquipoUsuario',
      {'eliminado': 1, 'enviado': 0},
      where: 'aea_id_equipo = ? AND aea_id_usuario = ?',
      whereArgs: [equipoId, usuarioId],
    );

    if (updated == 0) {
      // Fallback: por si recibimos IDs de servidor en lugar de locales
      int? localEquipoId = equipoId;
      int? localUsuarioId = usuarioId;

      // Resolver equipoId: si no existe como id local, buscar por aeq_id (server)
      final eqRows = await db.query('Equipo', where: 'id = ?', whereArgs: [equipoId], limit: 1);
      if (eqRows.isEmpty) {
        final eqByServer = await db.query('Equipo', where: 'aeq_id = ?', whereArgs: [equipoId], limit: 1);
        if (eqByServer.isNotEmpty) {
          final v = eqByServer.first['id'];
          if (v is int) localEquipoId = v; else if (v is String) localEquipoId = int.tryParse(v);
        }
      }

      // Resolver usuarioId: si no existe como id local, buscar por aus_id (server)
      final uRows = await db.query('Usuario', where: 'id = ?', whereArgs: [usuarioId], limit: 1);
      if (uRows.isEmpty) {
        final uByServer = await db.query('Usuario', where: 'aus_id = ?', whereArgs: [usuarioId], limit: 1);
        if (uByServer.isNotEmpty) {
          final v = uByServer.first['id'];
          if (v is int) localUsuarioId = v; else if (v is String) localUsuarioId = int.tryParse(v);
        }
      }

      if (localEquipoId != null && localUsuarioId != null) {
        await db.update(
          'EquipoUsuario',
          {'eliminado': 1, 'enviado': 0},
          where: 'aea_id_equipo = ? AND aea_id_usuario = ?',
          whereArgs: [localEquipoId, localUsuarioId],
        );
      }
    }
  }

  Future<void> purgeEliminadosEnviados() async {
    final db = await dbHelper.database;
    await db.delete('EquipoUsuario', where: 'eliminado = 1 AND enviado = 1');
  }

  Future<void> purgeEliminadosLocales() async {
    final db = await dbHelper.database;
    await db.delete('EquipoUsuario', where: 'eliminado = 1 AND aea_id IS NULL');
  }

  Future<void> purgeEliminadosEnviadosByEquipo(int equipoId) async {
    final db = await dbHelper.database;
    int targetId = equipoId;
    final resolved = await _resolveLocalEquipoId(equipoId);
    if (resolved != null) targetId = resolved;
    await db.delete(
      'EquipoUsuario',
      where: 'aea_id_equipo = ? AND eliminado = 1 AND enviado = 1',
      whereArgs: [targetId],
    );
  }

  /// Obtiene todas las relaciones Equipo-Usuario.
  Future<List<EquipoUsuario>> getEquipoUsuarios({bool soloActivos = true}) async {
    final db = await dbHelper.database;
    final result = await db.query(
      'EquipoUsuario',
      where: soloActivos ? 'eliminado = 0' : null,
      orderBy: 'id ASC',
    );
    return result.map((e) => EquipoUsuario.fromJson(e)).toList();
  }
}
