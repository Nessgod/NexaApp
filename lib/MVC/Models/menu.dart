class Menu {
  String? menuId;
  String? menuNombre;

  Menu({this.menuId, this.menuNombre});

  factory Menu.fromJson(Map<String, dynamic> json) => Menu(
        menuId: json["menu_id"]?.toString() ??
            json["Menu_Id"]?.toString() ??
            json["MENU_ID"]?.toString(),
        menuNombre: json["menu_nombre"] ??
            json["Menu_Nombre"] ??
            json["MENU_NOMBRE"] ??
            '',
      );

  Map<String, dynamic> toJson() => {
        "menu_id": menuId,
        "menu_nombre": menuNombre,
      };
}
