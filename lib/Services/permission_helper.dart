import 'package:flutter/foundation.dart';
import 'package:nexa/MVC/Models/menufuncion.dart';
import 'package:nexa/SQLite/menufuncion_dao.dart';

/// Resultado de permisos para un menú concreto.
class PermissionSet {
  final bool canView;
  final bool canCreateEdit;

  const PermissionSet({required this.canView, required this.canCreateEdit});

  static const none = PermissionSet(canView: false, canCreateEdit: false);
}

/// Helper genérico para resolver permisos de MenuFuncion.
/// Usa cache en memoria para evitar consultas repetidas a SQLite.
class PermissionHelper {
  PermissionHelper._internal();
  static final PermissionHelper instance = PermissionHelper._internal();

  final MenuFuncionDao _dao = MenuFuncionDao();

  List<MenuFuncion>? _cache;

  /// Refresca el cache de permisos desde SQLite.
  Future<void> refresh() async {
    try {
      _cache = await _dao.getMenuFunciones();
    } catch (e) {
      debugPrint('PermissionHelper.refresh error: $e');
      _cache = const <MenuFuncion>[];
    }
  }

  Future<void> _ensureCache() async {
    if (_cache == null) {
      await refresh();
    }
  }

  /// Obtiene permisos por id de menú o por coincidencia parcial del nombre.
  /// Si no encuentra registro, retorna [PermissionSet.none].
  Future<PermissionSet> get({int? menuId, String? nameContains}) async {
    await _ensureCache();
    final list = _cache ?? const <MenuFuncion>[];

    MenuFuncion? mf;
    if (menuId != null) {
      mf = list.cast<MenuFuncion?>().firstWhere(
        (p) => p?.idMenu == menuId,
        orElse: () => null,
      );
    }

    // Fallback por nombre si no hay id o no hubo match por id
    if (mf == null && nameContains != null && nameContains.trim().isNotEmpty) {
      final term = nameContains.trim().toLowerCase();
      mf = list.cast<MenuFuncion?>().firstWhere(
        (p) => (p?.menuNombre?.toLowerCase().contains(term) ?? false),
        orElse: () => null,
      );
    }

    if (mf == null) return PermissionSet.none;
    return PermissionSet(
      canView: mf.ver ?? false,
      canCreateEdit: mf.crearEditar ?? false,
    );
  }

  /// Permisos para el módulo de Clientes.
  /// Preferimos id=2 si existe el mapeo; si no, coincidencia por nombre.
  Future<PermissionSet> forClientes() => get(menuId: 2, nameContains: 'cliente');

  /// Permisos para el módulo de Equipos (id=3 según implementación actual).
  Future<PermissionSet> forEquipos() => get(menuId: 3, nameContains: 'equipo');

  /// Helpers directos booleanos por id.
  Future<bool> canViewById(int menuId) async => (await get(menuId: menuId)).canView;
  Future<bool> canCreateEditById(int menuId) async => (await get(menuId: menuId)).canCreateEdit;
}
