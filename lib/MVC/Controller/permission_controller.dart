import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart' show Connectivity, ConnectivityResult;
import 'package:nexa/SQLite/menufuncion_dao.dart';
import 'package:nexa/Services/api_service.dart';
import 'package:nexa/Services/session_manager.dart';

class PermissionController {
  ApiService? _apiService;
  final menuFuncionDao = MenuFuncionDao();

  PermissionController() {
    _initializeApiService();
  }

  Future<void> _initializeApiService() async {
    _apiService ??= await ApiService.validarToken();
  }
  
  final SessionManager session = SessionManager();
   // ----------------------------------------------------------
  // SINCRONIZA USUARIOS PENDIENTES (offline → online)
  // ----------------------------------------------------------
  Future<void> syncMenuFuncionPendientes() async {
    await _initializeApiService();

    final pendientes = await menuFuncionDao.getMenuFuncionPendientes();
    
    if (pendientes.isEmpty) {
      return;
    }

    final results = await Connectivity().checkConnectivity();
    final disconnected = results.isEmpty || results.contains(ConnectivityResult.none);
    if (disconnected) {
      return;
    }

    try {
      // Enviar objetos completos de los pendientes
      final data = pendientes.map((u) => u.toJson()).toList();
      final response = await _apiService!.dio.post(
        '/MenuFuncion/UpdatePermisoMenu',
        data: data,
      );

      if (response.statusCode == 200) {
        final jsonRespuesta = response.data['jsonRespuesta'] is String
            ? json.decode(response.data['jsonRespuesta'])
            : response.data['jsonRespuesta'];

        if (jsonRespuesta is List) {
          for (var menuFuncionRespuestaJson in jsonRespuesta) {
            final amfId = menuFuncionRespuestaJson['amf_id'];

            if (amfId != null) {
              await menuFuncionDao.updateMenuFuncionSincronizado(amfId);
            }
          }
        }
      }
    } catch (e) {
    }
  }
}