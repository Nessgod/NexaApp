class EquipoUsuario {
  int? id; // local
  int? aeaId; // server id (optional)
  int? aeaIdEquipo;
  int? aeaIdUsuario;
  int? enviado; // 0: pendiente, 1: enviado
  int? eliminado; // 0: activo, 1: marcado para borrar en API

  EquipoUsuario({
    this.id,
    this.aeaId,
    this.aeaIdEquipo,
    this.aeaIdUsuario,
    this.enviado = 0,
    this.eliminado = 0,
  });

  factory EquipoUsuario.fromJson(Map<String, dynamic> json) => EquipoUsuario(
    id: json['id'] is String ? int.tryParse(json['id']) : json['id'],
    // API puede enviar aeu_*; SQLite usa aea_*
    aeaId: (json['aea_id'] is String)
      ? int.tryParse(json['aea_id'])
      : (json['aea_id'] ?? ((json['aeu_id'] is String) ? int.tryParse(json['aeu_id']) : json['aeu_id'])),
    aeaIdEquipo: (json['aea_id_equipo'] is String)
      ? int.tryParse(json['aea_id_equipo'])
      : (json['aea_id_equipo'] ?? ((json['aeu_id_equipo'] is String) ? int.tryParse(json['aeu_id_equipo']) : json['aeu_id_equipo'])),
    aeaIdUsuario: (json['aea_id_usuario'] is String)
      ? int.tryParse(json['aea_id_usuario'])
      : (json['aea_id_usuario'] ?? ((json['aeu_id_usuario'] is String) ? int.tryParse(json['aeu_id_usuario']) : json['aeu_id_usuario'])),
    enviado: (json['enviado'] is String) ? int.tryParse(json['enviado']) : json['enviado'],
    eliminado: (json['eliminado'] is String) ? int.tryParse(json['eliminado']) : json['eliminado'],
    );

  Map<String, dynamic> toJson() => {
        'id': id,
        'aea_id': aeaId,
        'aea_id_equipo': aeaIdEquipo,
    'aea_id_usuario': aeaIdUsuario,
    'enviado': enviado,
    'eliminado': eliminado,
      };
}
