import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:nexa/Services/api_service.dart';
import 'package:nexa/SQLite/equipo_dao.dart';
import 'package:nexa/MVC/Models/equipo.dart';
import 'package:nexa/Services/session_manager.dart';

class EquipoController {
  ApiService? _apiService;
  final equipoDao = EquipoDao();

  EquipoController() {
    _initializeApiService();
  }

  Future<void> _initializeApiService() async {
    _apiService ??= await ApiService.validarToken();
  }

  Future<void> insertEquipoLocal(Equipo equipo) async {
    await equipoDao.insertEquipo(equipo);
  }

  Future<void> updateEquipoLocal(Equipo equipo) async {
    equipo.enviado = 0;
    equipo.actualizado = 1;
    await equipoDao.updateEquipo(equipo);
  }

  Future<List<Equipo>> getEquiposLocal() async {
    return equipoDao.getEquipos();
  }

  Future<Equipo?> getEquipoByLocalId(int id) async {
    return equipoDao.getEquipoById(id);
  }

  // Sincroniza equipos pendientes con la API (offline -> online)
  Future<void> syncEquiposPendientes() async {
    await _initializeApiService();
    final pendientes = await equipoDao.getEquiposPendientes();
    if (pendientes.isEmpty) return;

    final connectivity = await Connectivity().checkConnectivity();
    final disconnected = connectivity.isEmpty || connectivity.contains(ConnectivityResult.none);
    if (disconnected) return;

    try {
      final data = pendientes.map((e) {
        // Usar el usuario definido en el equipo si existe; si no, el de la sesión
        final sessionUserId = (e.aeqUsuario != null && (e.aeqUsuario ?? 0) > 0)
            ? e.aeqUsuario!
            : SessionManager().usuarioId;
        return e.toApiJson(sessionUserId, clienteId: SessionManager().clienteId);
      }).toList();
      final response = await _apiService!.dio.post(
        '/Equipo/InsertClienteEquipo',
        data: data,
      );

      if (response.statusCode == 200) {
        final jsonRespuesta = response.data['jsonRespuesta'] is String
            ? json.decode(response.data['jsonRespuesta'])
            : response.data['jsonRespuesta'];

        if (jsonRespuesta is List) {
          for (final item in jsonRespuesta) {
            final dynamic idLocalRaw = item['id'];
            final int? idLocal = idLocalRaw is int ? idLocalRaw : int.tryParse('${idLocalRaw ?? ''}');

            // La API puede devolver aep_id o aeq_id como ID de servidor del equipo
            final dynamic serverIdRaw = item['aep_id'] ?? item['aeq_id'] ?? item['aepId'] ?? item['aeqId'];
            final int? serverId = serverIdRaw is int ? serverIdRaw : int.tryParse('${serverIdRaw ?? ''}');

            if (idLocal != null && serverId != null) {
              await equipoDao.updateEquipoEnviado(idLocal, serverId);
            }
          }
        }
      }
    } on DioException catch (_) {
      // Dejar pendientes
    } catch (_) {
      // Dejar pendientes
    }
  }
}
