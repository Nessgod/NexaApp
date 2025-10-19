import 'package:sqflite/sqflite.dart';
import '../MVC/Models/menufuncion.dart';
import 'database_helper.dart';

class MenuFuncionDao {
  final dbHelper = DatabaseHelper();

  /// Inserta o reemplaza múltiples funciones de menú
  Future<void> insertMenuFunciones(List<MenuFuncion> funciones) async {
    if (funciones.isEmpty) return;

    final db = await dbHelper.database;
    final batch = db.batch();

    for (var funcion in funciones) {
      batch.insert(
        'MenuFuncion',
        funcion.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  /// Obtiene todas las funciones de menú locales
  Future<List<MenuFuncion>> getMenuFunciones() async {
    final db = await dbHelper.database;
    final result = await db.query('MenuFuncion', orderBy: 'menufuncion_nombre ASC');

    final funciones = result.map((e) => MenuFuncion.fromJson(e)).toList();
    return funciones;
  }

    ///  Obtiene los menus pendientes de sincronización (enviado = 0 o actualizado = 1)
  Future<List<MenuFuncion>> getMenuFuncionPendientes() async {
    final db = await dbHelper.database;
    final result = await db.query(
      'MenuFuncion',
      where: 'enviado = 0 AND actualizado = 1',
      orderBy: 'amf_id ASC',
    );
    return result.map((e) => MenuFuncion.fromJson(e)).toList();
  }

  /// Obtiene los permisos de un perfil específico
  Future<List<MenuFuncion>> getPermisosPorPerfil(int perfilId) async {
    final db = await dbHelper.database;
    final result = await db.query(
      'MenuFuncion',
      where: 'amf_id_perfil = ?',
      whereArgs: [perfilId],
      orderBy: 'menufuncion_nombre ASC',
    );

    return result.map((e) => MenuFuncion.fromJson(e)).toList();
  }
  Future<void> updateMenuFuncionSincronizado(int amfId) async {
    final db = await dbHelper.database;
    await db.update(
      'MenuFuncion',
      {
        'enviado': 1,
        'actualizado': 0
      },
      where: 'amf_id = ?',
      whereArgs: [amfId],
    );
  }

  Future<void> updateMenuFuncionPermisoAsignado(int amfId, {bool? ver, bool? crearEditar}) async {
    final db = await dbHelper.database;

    final updateData = {
      'amf_id': amfId,
      'enviado': 0,
      'actualizado': 1,
    };

    if (ver != null) {
      updateData['amf_ver'] = ver ? 1 : 0;
    }

    if (crearEditar != null) {
      updateData['amf_crear_editar'] = crearEditar ? 1 : 0;
    }

    await db.update(
      'MenuFuncion',
      updateData,
      where: 'amf_id = ?',
      whereArgs: [amfId],
    );
  }

    /// Limpia la tabla MenuFuncion
  Future<void> clearMenuFunciones() async {
    final db = await dbHelper.database;
    await db.delete('MenuFuncion');
    print('Tabla MenuFuncion limpiada correctamente.');
  }
}