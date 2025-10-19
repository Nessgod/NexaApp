import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:nexa/Services/api_service.dart';
import 'package:nexa/SQLite/equipo_dao.dart';
import 'package:nexa/SQLite/usuario_dao.dart';

class EquipoUsuarioController {
  ApiService? _apiService;
  final equipoUsuarioDao = EquipoUsuarioDao();
  final equipoDao = EquipoDao();
  final usuarioDao = UsuarioDao();

  EquipoUsuarioController() {
    _initializeApiService();
  }

  Future<void> _initializeApiService() async {
    _apiService ??= await ApiService.validarToken();
  }

  Future<void> syncRelacionesPendientes() async {
    await _initializeApiService();

    final pendientes = await equipoUsuarioDao.getPendientes();
    if (pendientes.isEmpty) return;

    // Evitar enviar sin red
    final results = await Connectivity().checkConnectivity();
    final disconnected = results.isEmpty || results.contains(ConnectivityResult.none);
    if (disconnected) return;

    try {
      // Preparar payload para API: aeu_id, aeu_id_usuario, aeu_id_equipo (IDs de servidor)
      final List<Map<String, dynamic>> entries = [];
      for (final row in pendientes) {
        final idLocal = row['id'] as int?;
        final aeaId = row['aea_id'] as int?; // id relación en servidor si existe (lo llamaremos aeu_id)
        final aeqLocal = row['aea_id_equipo'];
        final ausLocal = row['aea_id_usuario'];
        final eliminado = (row['eliminado'] is int) ? row['eliminado'] : int.tryParse('${row['eliminado'] ?? 0}') ?? 0;

        // Mapear equipo local -> id servidor
        int? aeqIdServer;
        if (aeqLocal is int) {
          final eq = await equipoDao.getEquipoById(aeqLocal);
          aeqIdServer = eq?.aeqId;
        } else if (aeqLocal is String) {
          final parsed = int.tryParse(aeqLocal);
          if (parsed != null) {
            final eq = await equipoDao.getEquipoById(parsed);
            aeqIdServer = eq?.aeqId;
          }
        }

        if (idLocal == null || aeqIdServer == null) continue;

        // Intentar resolver el id de servidor del usuario
        int? ausIdServer;
        if (ausLocal is int && ausLocal > 0) {
          // Ver si es un id local de Usuario y mapear a aus_id
          final u = await usuarioDao.getUsuarioById(ausLocal);
          if (u != null && (u.ausId ?? '').isNotEmpty) {
            ausIdServer = int.tryParse(u.ausId!);
          }
          ausIdServer ??= ausLocal; // fallback
        } else if (ausLocal is String) {
          ausIdServer = int.tryParse(ausLocal);
        }

        // Construir payload exactamente como solicita el API
        final payload = <String, dynamic>{
          'aeu_id': aeaId ?? 0,
          'aeu_id_usuario': ausIdServer ?? 0,
          'aeu_id_equipo': aeqIdServer,
        };

        entries.add({
          'idLocal': idLocal,
          'payload': payload,
          'eliminado': eliminado,
        });
      }

      if (entries.isEmpty) return;

      final response = await _apiService!.dio.post(
        '/Equipo/InsertClienteEquipoUsuario',
        data: entries.map((e) => e['payload'] as Map<String, dynamic>).toList(),
      );

      if (response.statusCode == 200) {
        final jsonRespuesta = response.data['jsonRespuesta'] is String
            ? json.decode(response.data['jsonRespuesta'])
            : response.data['jsonRespuesta'];

        if (jsonRespuesta is List) {
          // Intentar mapear por índice si coincide el tamaño, para actualizar aeu_id si lo retorna el API
          if (jsonRespuesta.length == entries.length) {
            for (var i = 0; i < entries.length; i++) {
              final idLocal = entries[i]['idLocal'] as int;
              final resp = jsonRespuesta[i];
              final aeuId = resp['aeu_id'] ?? resp['aea_id'];
              await equipoUsuarioDao.updateRelacionEnviada(idLocal, aeaId: aeuId);
            }
          } else {
            // Si no coincide, al menos marcar como enviado todas las entradas
            for (final e in entries) {
              await equipoUsuarioDao.updateRelacionEnviada(e['idLocal'] as int);
            }
          }
          // Purga de relaciones eliminadas ya enviadas (si aplica)
          await equipoUsuarioDao.purgeEliminadosEnviados();
        }
      }
    } on DioException catch (_) {
      // mantener pendientes
    } catch (_) {
      // mantener pendientes
    }
  }

  /// Sincroniza SOLO elementos eliminados (purgatoria): envía bajas a la API y purga local si éxito.
  Future<void> syncElementosEliminados() async {
    await _initializeApiService();

    final eliminados = await equipoUsuarioDao.getEliminadosPendientes();
    if (eliminados.isEmpty) return;

    // Evitar enviar sin red
    final results = await Connectivity().checkConnectivity();
    final disconnected = results.isEmpty || results.contains(ConnectivityResult.none);
    if (disconnected) return;

    try {
      final ids = <int>[];
      final idLocals = <int>[];
      for (final row in eliminados) {
        final idLocal = row['id'] as int?;
        final aeaId = row['aea_id'] as int?;
        if (idLocal == null || aeaId == null || aeaId == 0) continue;
        idLocals.add(idLocal);
        ids.add(aeaId);
      }

      if (ids.isEmpty) return;

      final response = await _apiService!.dio.post(
        '/Equipo/DeleteClienteEquipoUsuario',
        data: ids.map((id) => {'aeu_id': id}).toList(),
      );

      if (response.statusCode == 200) {
        // Marcar como enviados y purgar
        for (final idLocal in idLocals) {
          await equipoUsuarioDao.updateRelacionEnviada(idLocal);
        }
        await equipoUsuarioDao.purgeEliminadosEnviados();
        await equipoUsuarioDao.purgeEliminadosLocales();
      }
    } on DioException catch (_) {
      // mantener pendientes
    } catch (_) {
      // mantener pendientes
    }
  }
}
