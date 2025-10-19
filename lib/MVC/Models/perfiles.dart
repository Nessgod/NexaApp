class Perfiles {
  String? perfilId;
  String? perfilNombre;

  Perfiles({this.perfilId, this.perfilNombre});

  factory Perfiles.fromJson(Map<String, dynamic> json) => Perfiles(
        perfilId: json["Perfil_Id"]?.toString() ??
            json["PERFIL_ID"]?.toString() ??
            json["perfil_id"]?.toString(),
        perfilNombre: json["Perfil_Nombre"] ??
            json["PERFIL_NOMBRE"] ??
            json["perfil_nombre"] ??
            '',
      );

  Map<String, dynamic> toJson() => {
        "perfil_id": perfilId,
        "perfil_nombre": perfilNombre,
      };
}
