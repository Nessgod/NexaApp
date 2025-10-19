import 'package:sqflite/sqflite.dart';
import '../MVC/Models/menu.dart';
import 'database_helper.dart';

class MenuDao {
  final dbHelper = DatabaseHelper();

  /// Inserta o reemplaza múltiples menús
  Future<void> insertMenus(List<Menu> menus) async {
    if (menus.isEmpty) return;

    final db = await dbHelper.database;
    final batch = db.batch();

    for (var menu in menus) {
      batch.insert(
        'Menu',
        menu.toJson(), // usa "menu_id" y "menu_nombre"
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  /// Obtiene todos los menús locales
  Future<List<Menu>> getMenus() async {
    final db = await dbHelper.database;
    final result = await db.query('Menu', orderBy: 'menu_nombre ASC');

    final menus = result.map((e) => Menu.fromJson(e)).toList();
    return menus;
  }

  /// Limpia tabla Menu
  Future<void> clearMenus() async {
    final db = await dbHelper.database;
    await db.delete('Menu');
  }
}
