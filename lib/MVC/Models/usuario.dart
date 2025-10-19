import 'dart:typed_data';

class Usuario {
  int? id; 
  String? ausId;
  String? ausNexaCliente;
  String? ausNombre;
  String? ausTelefono;
  String? ausCorreo;
  String? ausLogin;
  String? ausPassword;
  bool? ausHabilitado;
  bool? ausOcultar;
  String? clienteNombre;
  String? equipoNombre;
  String? perfiles;
  String? idPerfiles;
  Uint8List? ausFoto;
  Uint8List? clienteLogo;
  int? enviado;
  int? actualizado;

  Usuario({
    this.id,
    this.ausId,
    this.ausNexaCliente,
    this.ausNombre,
    this.ausTelefono,
    this.ausCorreo,
    this.ausLogin,
    this.ausPassword,
    this.ausHabilitado,
    this.ausOcultar,
    this.clienteNombre,
    this.equipoNombre,
    this.perfiles,
    this.idPerfiles,
    this.enviado = 0,
    this.actualizado = 0,
  });

  // Helper robusto para convertir a bool
  static bool _toBool(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is int) return v == 1;
    if (v is String) {
      final s = v.trim().toLowerCase();
      return s == '1' || s == 'true' || s == 't' || s == 'sí' || s == 'si';
    }
    return false;
  }

  factory Usuario.fromJson(Map<String, dynamic> json) => Usuario(
        id: json["id"],
        ausId: json["aus_id"]?.toString(),
        ausNexaCliente: json["aus_nexa_cliente"]?.toString(),
        ausNombre: json["aus_nombre"],
        ausTelefono: json["aus_telefono"],
        ausCorreo: json["aus_correo"],
        ausLogin: json["aus_login"],
        ausPassword: json["aus_password"],
        ausHabilitado: _toBool(json["aus_habilitado"]),
        ausOcultar: _toBool(json["aus_ocultar"]),
        clienteNombre: json["cliente_nombre"],
        equipoNombre: json["equipo_nombre"],
        perfiles: json["perfiles"],
        idPerfiles: json["id_perfiles"],
        enviado: json["enviado"],
        actualizado: json["actualizado"],
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "aus_id": ausId,
        "aus_nexa_cliente": ausNexaCliente,
        "aus_nombre": ausNombre,
        "aus_telefono": ausTelefono,
        "aus_correo": ausCorreo,
        "aus_login": ausLogin,
        "aus_password": ausPassword,
        "aus_habilitado": (ausHabilitado ?? false) ? 1 : 0,
        "aus_ocultar": (ausOcultar ?? false) ? 1 : 0,
        "cliente_nombre": clienteNombre,
        "equipo_nombre": equipoNombre,
        "perfiles": perfiles,
        "id_perfiles": idPerfiles,
        "enviado": enviado,
        "actualizado": actualizado,
      };
}
