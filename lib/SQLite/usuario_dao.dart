import 'database_helper.dart';
import '../MVC/Models/usuario.dart';

class UsuarioDao {
  final dbHelper = DatabaseHelper();


Future<void> insertUsuario(Usuario usuario) async {
  final db = await dbHelper.database;

    usuario.enviado ??= 0;
    usuario.actualizado = 0;

  // Verificar si el usuario ya existe por `ausId` (prioritario)
  if (usuario.ausId != null) {
    final existingByAusId = await db.query(
      'Usuario',
      where: 'aus_id = ?',
      whereArgs: [usuario.ausId],
    );

    // Actualizar usuario existente
    if (existingByAusId.isNotEmpty) {
      // Asegurar que el ID local esté seteado para el update
      final existingId = existingByAusId.first['id'];
      if (existingId is int) {
        usuario.id = existingId;
      } else if (existingId is String) {
        usuario.id = int.tryParse(existingId);
      }
      await updateUsuario(usuario);
      return;
    }
  }

  // Si no tiene `ausId`, verificar por `id`
  if (usuario.id != null && usuario.id! > 0) {
    final existingById = await db.query(
      'Usuario',
      where: 'id = ?',
      whereArgs: [usuario.id],
    );

    // Actualizar usuario existente
    if (existingById.isNotEmpty) {
      await updateUsuario(usuario);
      return;
    }
  }

  // Insertar nuevo usuario si no existe
  final data = usuario.toJson();
  data.remove('id');
  try {
    final id = await db.insert(
      'Usuario',
      data,
    );
    usuario.id = id; // Actualizar el ID local del usuario
  } catch (e) {
    print('Error al insertar usuario: $e');
  }
}

  /// Obtiene todos los usuarios locales
  Future<List<Usuario>> getUsuarios() async {
    final db = await dbHelper.database;
    final result = await db.query('Usuario', orderBy: 'aus_nombre ASC');
    final usuarios = result.map((e) => Usuario.fromJson(e)).toList();
    return usuarios;
  }

    Future<Usuario?> getUsuarioById(int usuarioId) async {
    final db = await dbHelper.database;
    final result = await db.query(
      'Usuario',
      where: 'id = ?',
      whereArgs: [usuarioId],
    );

    if (result.isNotEmpty) {
      return Usuario.fromJson(result.first);
    } else {
      return null;
    }
  }

  /// Obtiene un usuario por su aus_id (ID del servidor)
  Future<Usuario?> getUsuarioByAusId(String ausId) async {
    final db = await dbHelper.database;
    final result = await db.query(
      'Usuario',
      where: 'aus_id = ?',
      whereArgs: [ausId],
      limit: 1,
    );

    if (result.isNotEmpty) {
      return Usuario.fromJson(result.first);
    }
    return null;
  }

  /// Obtiene los usuarios pendientes de sincronización (enviado = 0 o actualizado = 1)
  Future<List<Usuario>> getUsuariosPendientes() async {
    final db = await dbHelper.database;
    final result = await db.query(
      'Usuario',
      where: 'enviado = 0 OR actualizado = 1',
      orderBy: 'id ASC',
    );
    return result.map((e) => Usuario.fromJson(e)).toList();
  }

/// Actualiza datos de un usuario según id local
Future<void> updateUsuario(Usuario usuario) async {
  final db = await dbHelper.database;
  final data = usuario.toJson();
    await db.update(
      'Usuario',
      data,
      where: 'id = ?',
      whereArgs: [usuario.id],
    );
}

/// Actualiza el aus_id y marca como enviado un usuario local
  Future<void> updateUsuarioEnviado(int idLocal, int ausId) async {
    final db = await dbHelper.database;
    await db.update(
      'Usuario',
      {
        'aus_id': ausId,
        'enviado': 1,
        'actualizado': 0
      },
      where: 'id = ?',
      whereArgs: [idLocal],
    );
  }

Future<void> deleteUsuariosSincronizados() async {
  final db = await dbHelper.database;
  await db.delete('Usuario', where: 'enviado = ?', whereArgs: [1]);
}


}
