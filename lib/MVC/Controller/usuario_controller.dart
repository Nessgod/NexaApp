import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../Models/usuario.dart';
import '../Models/respuesta.dart';
import '../../SQLite/usuario_dao.dart';
import '../../Services/api_service.dart';

class UsuarioController {
  ApiService? _apiService;
  final usuarioDao = UsuarioDao();

  UsuarioController() {
    _initializeApiService();
  }

  Future<void> _initializeApiService() async {
    _apiService ??= await ApiService.validarToken();
  }

  // ----------------------------------------------------------
  //  LOGIN
  // ----------------------------------------------------------
  Future<Respuesta> getLogin(Usuario usuario) async {
    await _initializeApiService();
    try {
      final response = await _apiService!.dio.get(
        '/Usuario/GetUsuarioLogin',
        queryParameters: {
          'Login': usuario.ausLogin,
          'Password': usuario.ausPassword,
        },
      );

      if (response.statusCode == 200) {
        return respuestaFromJson(json.encode(response.data));
      } else {
        throw Exception('Error al obtener login: ${response.statusCode}');
      }
    } on DioException catch (e) {
      final mensajeError = _apiService!.excepcionDio(e);
      throw Exception('Error de conexión API: $mensajeError');
    } catch (e) {
      throw Exception('Error inesperado en getLogin: $e');
    }
  }

  // ----------------------------------------------------------
  // OBTIENE UN USUARIO (por ID)
  // ----------------------------------------------------------
  Future<Usuario?> getUsuario(int id) async {
    await _initializeApiService();
    try {
      final response = await _apiService!.dio.get(
        '/Usuario/GetUsuario',
        queryParameters: {'id': id},
      );

      if (response.statusCode == 200) {
        final usuario = Usuario.fromJson(response.data)..enviado = 1;

        // Determinar existencia previa por aus_id (preferido) o id local
        Usuario? existente;
        if ((usuario.ausId ?? '').isNotEmpty) {
          existente = await usuarioDao.getUsuarioByAusId(usuario.ausId!);
        }
        existente ??= (usuario.id != null && usuario.id! > 0)
            ? await usuarioDao.getUsuarioById(usuario.id!)
            : null;

        if (existente != null) {
          // Mantener id local para update
          usuario.id = existente.id;
          await usuarioDao.updateUsuario(usuario);
        } else {
          await usuarioDao.insertUsuario(usuario);
        }

        return usuario;
      } else {
        throw Exception('Error al obtener usuario: ${response.statusCode}');
      }
    } on DioException {
      // Intento offline: por id local
      final offline = await usuarioDao.getUsuarioById(id);
      return offline;
    } catch (e) {
      throw Exception('Error inesperado en getUsuario: $e');
    }
  }

  // ----------------------------------------------------------
  //  INSERTA USUARIO (SQLite, pendiente de sincronización)
  // ----------------------------------------------------------
 Future<Respuesta> insertClienteUsuario(Usuario usuario) async {
  await usuarioDao.insertUsuario(usuario);
  return Respuesta(
    codigo: 0,
    detalle: "Usuario Guardado",
    error: false,
  );
}

  // ----------------------------------------------------------
  // ACTUALIZA USUARIO (SQLite, pendiente de sincronización)
  // ----------------------------------------------------------
  Future<Respuesta> updateClienteUsuario(Usuario usuario) async {
  usuario.enviado = 0;
  usuario.actualizado = 1;

  await usuarioDao.updateUsuario(usuario);
   
  return Respuesta(
    codigo: 0,
    detalle: "Usuario Actualizado",
    error: false,
  );
}

  // ----------------------------------------------------------
  // SINCRONIZA USUARIOS PENDIENTES (offline → online)
  // ----------------------------------------------------------
  Future<void> syncUsuariosPendientes() async {
    await _initializeApiService();

    final pendientes = await usuarioDao.getUsuariosPendientes();

    if (pendientes.isEmpty) {
      return;
    }

    final results = await Connectivity().checkConnectivity();
    final disconnected = results.isEmpty || results.contains(ConnectivityResult.none);
    if (disconnected) {
      return;
    }
    // Sincronizar usuarios pendientes
    if (pendientes.isNotEmpty) {
      try {
        final response = await _apiService!.dio.post(
          '/Usuario/InsertClienteUsuario',
          data: pendientes.map((u) => u.toJson()).toList(),
        );

        if (response.statusCode == 200) {
          final jsonRespuesta = response.data['jsonRespuesta'] is String
              ? json.decode(response.data['jsonRespuesta'])
              : response.data['jsonRespuesta'];

          if (jsonRespuesta is List) {
            for (var usuarioJson in jsonRespuesta) {
              final idLocal = usuarioJson['id'];
              final ausId = usuarioJson['aus_id'];

              if (idLocal != null && ausId != null) {
                await usuarioDao.updateUsuarioEnviado(idLocal, ausId);
              }
            }
          }
        }
      } catch (e) {
      }
    }
    print('Sincronización completada.');
  }
}
