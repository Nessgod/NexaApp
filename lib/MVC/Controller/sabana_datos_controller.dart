import 'package:nexa/MVC/Models/equipo.dart';
import 'package:nexa/MVC/Models/cliente.dart';
import 'package:nexa/MVC/Models/sabana_datos.dart';
import '../Models/usuario.dart';
import '../../SQLite/menu_dao.dart';
import '../../SQLite/perfiles_dao.dart';
import '../../SQLite/usuario_dao.dart';
import '../../SQLite/menufuncion_dao.dart';
import '../../SQLite/equipo_dao.dart';
import '../../SQLite/cliente_dao.dart';
import '../../Services/api_service.dart';
import '../../Services/session_manager.dart'; 

class SabanaDatosController {
  ApiService? _apiService;
  final menuDao = MenuDao();
  final perfilesDao = PerfilesDao();
  final usuarioDao = UsuarioDao();
  final menuFuncionDao = MenuFuncionDao(); 
  final equipoDao = EquipoDao();
  final equipoUsuarioDao = EquipoUsuarioDao();
  final clienteDao = ClienteDao();

  SabanaDatosController() {
    _initializeApiService();
  }

  Future<void> _initializeApiService() async {
    _apiService ??= await ApiService.validarToken();
  }

  /// Obtiene sabana completa (menús + perfiles + usuarios)
  Future<DatosBase?> getSabanaDatos() async {
    try {
      await _initializeApiService();

      // Carga sesión actual (usuarioId + clienteId)
      final session = SessionManager();
      await session.loadSessionData();
      final usuarioId = session.usuarioId;
      final clienteId = session.clienteId;

      if (usuarioId == 0 || clienteId == 0) {
        throw Exception('No hay datos de sesión válidos (usuarioId o clienteId = 0).');
      }

      final response = await _apiService!.dio.get(
        '/SabanaDatosPrincipales/GetSabanaDatos',
        queryParameters: {
          'Usuario': usuarioId,
          'Cliente': clienteId, 
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        print("SabanaDatos recibidos: ${response.data}");
        return DatosBase.fromJson(response.data);
      } else {
        throw Exception('Error HTTP ${response.statusCode}');
      }
    } catch (e) {
      print('Error al obtener SabanaDatos: $e');
      return null;
    }
  }

  /// Almacena la sabana de dstos Localmente
  Future<void> saveSabanaDatosLocal() async {
    print('Sincronizando SabanaDatos');
    final datos = await getSabanaDatos();

    if (datos == null) {
      return;
    }

    // Guardar Menús
    await menuDao.clearMenus();
    await menuDao.insertMenus(datos.datoBaseMenu ?? []);

    // Guardar Perfiles
    await perfilesDao.clearPerfiles();
    await perfilesDao.insertPerfiles(datos.datoBasePerfiles ?? []);

    // Guardar Usuarios
    if (datos.datoBaseUsuarios != null && datos.datoBaseUsuarios!.isNotEmpty) {
      await usuarioDao.deleteUsuariosSincronizados();
      await Future.forEach<Usuario>(datos.datoBaseUsuarios!, (u) async {
        u.enviado = 1;
        await usuarioDao.insertUsuario(u);
      });
    }
    // Guardar Funciones de Menú
    if (datos.datoBaseMenuFuncion != null && datos.datoBaseMenuFuncion!.isNotEmpty) {
      await menuFuncionDao.clearMenuFunciones();
      await menuFuncionDao.insertMenuFunciones(datos.datoBaseMenuFuncion!);
    }

    // Guardar Equipos
    if (datos.datoBaseEquipo != null && datos.datoBaseEquipo!.isNotEmpty) {
      await equipoDao.clearEquiposSincronizados();
       await Future.forEach<Equipo>(datos.datoBaseEquipo!, (u) async {
        u.enviado = 1;
        await equipoDao.insertEquipo(u);
      });
    }

    // Guardar Clientes
    if (datos.datoBaseCliente != null && datos.datoBaseCliente!.isNotEmpty) {
      await clienteDao.clearClientesSincronizados();
      await Future.forEach<Cliente>(datos.datoBaseCliente!, (c) async {
        c.enviado = 1;
        await clienteDao.insertCliente(c);
      });
    }

    // Guardar Equipo-Usuario
    if (datos.datoBaseEquipoUsuario != null && datos.datoBaseEquipoUsuario!.isNotEmpty) {
      final db = await equipoUsuarioDao.dbHelper.database;

      // Limpiar relaciones previas por equipo (mapear id servidor -> id local)
      for (final eu in datos.datoBaseEquipoUsuario!) {
        final serverEquipoId = eu.aeaIdEquipo; // puede venir como aeu_id_equipo
        if (serverEquipoId == null) continue;
        final eq = await equipoDao.getEquipoByServerId(serverEquipoId);
        if (eq != null && eq.id != null) {
          await equipoUsuarioDao.clearEquipoUsuarioByEquipo(eq.id!);
        }
      }

      // Insertar relaciones mapeando a ids locales y marcarlas enviadas
      for (final eu in datos.datoBaseEquipoUsuario!) {
        final serverEquipoId = eu.aeaIdEquipo;
        final serverUsuarioId = eu.aeaIdUsuario;
        if (serverEquipoId == null || serverUsuarioId == null) continue;

        final eq = await equipoDao.getEquipoByServerId(serverEquipoId);
        if (eq == null || eq.id == null) continue;

        final uRows = await db.query('Usuario', where: 'aus_id = ?', whereArgs: [serverUsuarioId], limit: 1);
        if (uRows.isEmpty) continue;
        final localUsuarioIdRaw = uRows.first['id'];
        int? localUsuarioId;
        if (localUsuarioIdRaw is int) localUsuarioId = localUsuarioIdRaw; else if (localUsuarioIdRaw is String) localUsuarioId = int.tryParse(localUsuarioIdRaw);
        if (localUsuarioId == null) continue;

        await equipoUsuarioDao.insertEquipoUsuario(eq.id!, localUsuarioId, aeaId: eu.aeaId);
      }

      // Marcar como enviadas todas las relaciones con id de servidor
      await db.rawUpdate('UPDATE EquipoUsuario SET enviado = 1 WHERE aea_id IS NOT NULL');
    }
  }

  /// Recupera datos locales (modo offline)
  Future<DatosBase> getSabanaDatosLocal() async {
    final menus = await menuDao.getMenus();
    final perfiles = await perfilesDao.getPerfiles();
    final usuarios = await usuarioDao.getUsuarios();
    final funciones = await menuFuncionDao.getMenuFunciones();
    final equipos = await equipoDao.getEquipos();
  final clientes = await clienteDao.getClientes();
    final equipoUsuarios = await equipoUsuarioDao.getEquipoUsuarios();

    return DatosBase(
      datoBaseMenu: menus,
      datoBasePerfiles: perfiles,
      datoBaseUsuarios: usuarios,
      datoBaseMenuFuncion: funciones,
      datoBaseEquipo: equipos,
      datoBaseEquipoUsuario: equipoUsuarios,
      datoBaseCliente: clientes,
    );
  }
}
