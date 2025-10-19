import 'dart:typed_data';
import 'package:nexa/Services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../MVC/Models/usuario.dart';
import '../SQLite/database_helper.dart';

class SessionManager {
  static final SessionManager _instance = SessionManager._internal();
  factory SessionManager() => _instance;
  SessionManager._internal();

  // Variables globales reutilizables
  Uint8List? usuarioFoto;
  Uint8List? clienteLogo;
  String nombreUsuario = "Usuario";
  String correoUsuario = "Sin correo";
  String nombreCliente = "Nexa";
  String perfilUsuario = "Sin perfil";
  String perfilIdUsuario = "0";
  String telefonoUsuario = "Sin telefono";
  int usuarioId = 0;
  int clienteId = 0;

  Future<void> saveActiveUser(Usuario usuario) async {
  final prefs = await SharedPreferences.getInstance();

  // Limpieza previa para evitar datos residuales
  await prefs.remove('usuario_foto');
  await prefs.remove('usuario_id');
  await prefs.remove('cliente_id');
  await prefs.remove('nombre_usuario');
  await prefs.remove('correo_usuario');
  await prefs.remove('nombre_cliente');
  await prefs.remove('perfil_usuario');
  await prefs.remove('perfil_id_usuario');
  await prefs.remove('telefono_usuario');

  // 🔹 Ahora guardamos los nuevos valores
  usuarioId = int.tryParse(usuario.ausId ?? '0') ?? 0;
  clienteId = int.tryParse(usuario.ausNexaCliente ?? '0') ?? 0;
  nombreUsuario = usuario.ausNombre ?? "Usuario";
  correoUsuario = usuario.ausCorreo ?? "Sin correo";
  nombreCliente = usuario.clienteNombre ?? "Nexa";
  perfilUsuario = usuario.perfiles ?? "Sin perfil";
  perfilIdUsuario = usuario.idPerfiles ?? "0";
  telefonoUsuario = usuario.ausTelefono ?? "Sin telefono";

  // Guardar los demás campos
  await prefs.setBool('isLogged', true);
  await prefs.setInt('usuario_id', usuarioId);
  await prefs.setInt('cliente_id', clienteId);
  await prefs.setString('nombre_usuario', nombreUsuario);
  await prefs.setString('correo_usuario', correoUsuario);
  await prefs.setString('nombre_cliente', nombreCliente);
  await prefs.setString('perfil_usuario', perfilUsuario);
  await prefs.setString('perfil_id_usuario', perfilIdUsuario);
  await prefs.setString('telefono_usuario', telefonoUsuario);
}


  Future<void> loadSessionData() async {
  final prefs = await SharedPreferences.getInstance();

  usuarioId = prefs.getInt('usuario_id') ?? 0;
  clienteId = prefs.getInt('cliente_id') ?? 0;
  nombreUsuario = prefs.getString('nombre_usuario') ?? "Usuario";
  correoUsuario = prefs.getString('correo_usuario') ?? "Sin correo";
  nombreCliente = prefs.getString('nombre_cliente') ?? "Nexa";
  perfilUsuario = prefs.getString('perfil_usuario') ?? "Sin perfil";
  perfilIdUsuario = prefs.getString('perfil_id_usuario') ?? "0";
  telefonoUsuario = prefs.getString('telefono_usuario') ?? "Sin telefono";
  print("🔹 Sesión cargada: $nombreUsuario / Cliente $clienteId");
}
Future<void> clearSession() async {
  nombreUsuario = "";
  correoUsuario = "";
  nombreCliente = "";
  perfilUsuario = "";
  perfilIdUsuario = "";
  telefonoUsuario = "";
  usuarioFoto = null;
  clienteLogo = null;
  usuarioId = 0;
  clienteId = 0;
  // Limpia tablas con registros ya sincronizados (enviado = 1)
  await DatabaseHelper().clearAllTables();
  print("Sesión completamente limpiada. Datos sincronizados (enviado=1) purgados.");

  // Ejecuta sincronización de pendientes al limpiar sesión
  try {
    await SyncService().runOnce();
  } catch (e) {
    print('Error al ejecutar sincronización tras limpiar sesión: $e');
  }
}
}
