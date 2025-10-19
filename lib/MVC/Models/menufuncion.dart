class MenuFuncion {
  int? id;
  int? idMenu;
  int? idPerfil;
  bool? ver;
  bool? crearEditar;
  String? perfilNombre;
  String? menuNombre;
  int? enviado;
  int? actualizado;

  MenuFuncion({
    this.id,
    this.idMenu,
    this.idPerfil,
    this.ver,
    this.crearEditar,
    this.perfilNombre,
    this.menuNombre,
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

  factory MenuFuncion.fromJson(Map<String, dynamic> json) {
    return MenuFuncion(
      id: json['amf_id'],
      idMenu: json['amf_id_menu'],
      idPerfil: json['amf_id_perfil'],
      ver: _toBool(json['amf_ver']),
      crearEditar: _toBool(json['amf_crear_editar']),
      perfilNombre: json['perfilfuncion_nombre'],
      menuNombre: json['menufuncion_nombre'],
      enviado: json['enviado'],
      actualizado: json['actualizado'],
    );
  }

  static List<MenuFuncion> fromJsonList(List<dynamic> jsonList) {
    return jsonList.map((json) {
      return MenuFuncion(
        id: json['amf_id'],
        idMenu: json['amf_id_menu'],
        idPerfil: json['amf_id_perfil'],
        ver: _toBool(json['amf_ver']),
        crearEditar: _toBool(json['amf_crear_editar']),
        perfilNombre: json['perfilfuncion_nombre'],
        menuNombre: json['menufuncion_nombre'],
        enviado: json['enviado'],
        actualizado: json['actualizado'],
      );
    }).toList();
  }

  Map<String, dynamic> toJson() {
    return {
      'amf_id': id,
      'amf_id_menu': idMenu,
      'amf_id_perfil': idPerfil,
      'amf_ver': (ver ?? false) ? 1 : 0, // Convertir booleano a entero
      'amf_crear_editar': (crearEditar ?? false) ? 1 : 0, // Convertir booleano a entero
      'perfilfuncion_nombre': perfilNombre,
      'menufuncion_nombre': menuNombre,
      'enviado': enviado,
      'actualizado': actualizado,
    };
  }
}
