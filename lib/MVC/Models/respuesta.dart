import 'dart:convert';

Respuesta respuestaFromJson(String str) => Respuesta.fromMap(json.decode(str));

String respuestaToJson(Respuesta data) => json.encode(data.toMap());

class Respuesta {
  int? codigo;
  String? detalle;
  bool? error;
  dynamic table;
  int? cantidaCargada;
  int? cantidaError;
  String? code;
  String? jsonRespuesta; // ✅ Nuevo campo

  Respuesta({
    this.codigo,
    this.detalle,
    this.error,
    this.table,
    this.cantidaCargada,
    this.cantidaError,
    this.code,
    this.jsonRespuesta,
  });

  /// Constructor seguro desde JSON o API
  factory Respuesta.fromMap(Map<String, dynamic> json) {
    return Respuesta(
      codigo: _parseInt(json["codigo"]),
      detalle: json["detalle"]?.toString(),
      error: _parseBool(json["error"]),
      table: json["table"],
      cantidaCargada: _parseInt(json["cantidaCargada"]),
      cantidaError: _parseInt(json["cantidaError"]),
      code: json["Code"]?.toString() ?? json["code"]?.toString(),
      jsonRespuesta: json["jsonRespuesta"]?.toString(), // ✅ Añadido
    );
  }

  Map<String, dynamic> toMap() => {
        "codigo": codigo,
        "detalle": detalle,
        "error": error,
        "table": table,
        "cantidaCargada": cantidaCargada,
        "cantidaError": cantidaError,
        "Code": code,
        "jsonRespuesta": jsonRespuesta, // ✅ Incluido
      };

  /// Convertidor de int seguro
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  /// Convertidor de bool seguro
  static bool? _parseBool(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    if (value is int) return value == 1;
    if (value is String) {
      final v = value.toLowerCase();
      return v == "true" || v == "1" || v == "ok" || v == "success";
    }
    return null;
  }
}
