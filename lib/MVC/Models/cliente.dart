class Cliente {
  int? id; // local pk
  int? aclId; // servidor
  int? aclNexaCliente;
  String? aclNombre;
  String? aclDireccion;
  String? aclDireccionNumero;
  String? aclCobro;
  String? aclFechaPago; // ISO string
  int enviado; // 0 local, 1 sincronizado
  int actualizado; // 0 no, 1 sí

  Cliente({
    this.id,
    this.aclId,
    this.aclNexaCliente,
    this.aclNombre,
    this.aclDireccion,
    this.aclDireccionNumero,
    this.aclCobro,
    this.aclFechaPago,
    this.enviado = 0,
    this.actualizado = 0,
  });

  String get direccionCompleta {
    final dir = (aclDireccion ?? '').trim();
    final num = (aclDireccionNumero ?? '').trim();
    if (dir.isEmpty) return num;
    if (num.isEmpty) return dir;
    return '$dir $num';
  }

  factory Cliente.fromJson(Map<String, dynamic> json) => Cliente(
        id: json['id'] as int?,
        aclId: json['acl_id'] as int?,
        aclNexaCliente: json['acl_nexa_cliente'] as int?,
        aclNombre: json['acl_nombre'] as String?,
        aclDireccion: json['acl_direccion'] as String?,
        aclDireccionNumero: json['acl_direccion_numero'] as String?,
        aclCobro: json['acl_cobro'] as String?,
        aclFechaPago: json['acl_fecha_pago'] as String?,
        enviado: (json['enviado'] as int?) ?? 0,
        actualizado: (json['actualizado'] as int?) ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'acl_id': aclId,
        'acl_nexa_cliente': aclNexaCliente,
        'acl_nombre': aclNombre,
        'acl_direccion': aclDireccion,
        'acl_direccion_numero': aclDireccionNumero,
        'acl_cobro': aclCobro,
        'acl_fecha_pago': aclFechaPago,
        'enviado': enviado,
        'actualizado': actualizado,
      };
}