import 'package:nexa/MVC/Models/perfiles.dart';
import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

class PerfilesDao {
  final dbHelper = DatabaseHelper();

  /// Inserta o reemplaza múltiples perfiles
  Future<void> insertPerfiles(List<Perfiles> perfiles) async {
    if (perfiles.isEmpty) return;

    final db = await dbHelper.database;
    final batch = db.batch();

    for (var perfil in perfiles) {
      batch.insert(
        'Perfiles',
        perfil.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
    print('${perfiles.length} perfiles guardados en SQLite.');
  }

  /// Obtiene todos los perfiles locales
  Future<List<Perfiles>> getPerfiles() async {
    final db = await dbHelper.database;
    final result = await db.query('Perfiles', orderBy: 'perfil_nombre ASC');
    final perfiles = result.map((e) => Perfiles.fromJson(e)).toList();

    print('Cargados ${perfiles.length} perfiles desde SQLite.');
    return perfiles;
  }

  /// Limpia la tabla Perfiles
  Future<void> clearPerfiles() async {
    final db = await dbHelper.database;
    await db.delete('Perfiles');
  }
}
