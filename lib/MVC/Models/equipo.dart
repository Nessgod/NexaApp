class Equipo {
  int? id; // local
  int? aeqId; // server id
  int? aeqClienteNexa;
  String? aeqNombre;
  String? aeqFechaLocal; // ISO8601 local time
  int? aeqUsuario;
  int? enviado; // 0/1
  int? actualizado; // 0/1

  Equipo({
    this.id,
    this.aeqId,
    this.aeqClienteNexa,
    this.aeqNombre,
    this.aeqFechaLocal,
    this.aeqUsuario,
    this.enviado = 0,
    this.actualizado = 0,
  });

  factory Equipo.fromJson(Map<String, dynamic> json) => Equipo(
    id: json['id'] is String ? int.tryParse(json['id']) : json['id'],
    aeqId: json['aeq_id'] is String ? int.tryParse(json['aeq_id']) : json['aeq_id'],
    aeqClienteNexa: json['aeq_cliente_nexa'] is String ? int.tryParse(json['aeq_cliente_nexa']) : json['aeq_cliente_nexa'],
    aeqNombre: json['aeq_nombre'],
    aeqFechaLocal: json['aeq_fecha_local'],
    aeqUsuario: json['aeq_usuario'] is String ? int.tryParse(json['aeq_usuario']) : json['aeq_usuario'],
    enviado: (json['enviado'] is String) ? int.tryParse(json['enviado']) : json['enviado'],
    actualizado: (json['actualizado'] is String) ? int.tryParse(json['actualizado']) : json['actualizado'],
    );

  // Mapeo para SQLite (columnas aeq_*)
  Map<String, dynamic> toJson() => {
        'id': id,
        'aeq_id': aeqId,
        'aeq_cliente_nexa': aeqClienteNexa,
        'aeq_nombre': aeqNombre,
        'aeq_fecha_local': aeqFechaLocal,
        'aeq_usuario': aeqUsuario,
        'enviado': enviado,
        'actualizado': actualizado,
      };

  // Mapeo para API (mantener aeq_* para consistencia)
  Map<String, dynamic> toApiJson(int sessionUserId, {int? clienteId}) {
    // Normaliza fecha_local para evitar valores por defecto en backend (.NET 01-01-0001)
    String _normalizeFechaLocal(String? v) {
      if (v == null || v.trim().isEmpty) {
        final now = DateTime.now();
        return _fmtYmdHms(now);
      }
      final parsed = DateTime.tryParse(v);
      if (parsed != null) {
        return _fmtYmdHms(parsed.toLocal());
      }
      // Si no parsea, enviar tal cual (backend puede aceptar)
      return v;
    }

    final payload = <String, dynamic>{
      // Identificador local para correlación
      'id': id,
      // Contrato usando aeq_*
      'aeq_id': aeqId ?? 0,
      'aeq_cliente_nexa': aeqClienteNexa ?? clienteId ?? 0,
      'aeq_nombre': aeqNombre ?? '',
      'aeq_fecha_local': _normalizeFechaLocal(aeqFechaLocal),
      'aeq_usuario': aeqUsuario ?? sessionUserId,
    };

    return payload;
  }

  // Formatea DateTime como 'yyyy-MM-dd HH:mm:ss'
  static String _fmtYmdHms(DateTime dt) {
    String two(int n) => n < 10 ? '0$n' : '$n';
    final y = dt.year.toString().padLeft(4, '0');
    final mo = two(dt.month);
    final d = two(dt.day);
    final h = two(dt.hour);
    final mi = two(dt.minute);
    final s = two(dt.second);
    return '$y-$mo-$d $h:$mi:$s';
  }
}
