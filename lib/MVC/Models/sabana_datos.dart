import 'menu.dart';
import 'perfiles.dart';
import 'usuario.dart'; 
import 'menufuncion.dart';
import 'equipo.dart';
import 'equipo_usuario.dart';
import 'cliente.dart';

class DatosBase {
  List<Menu>? datoBaseMenu;
  List<Perfiles>? datoBasePerfiles;
  List<Usuario>? datoBaseUsuarios; 
  List<MenuFuncion>? datoBaseMenuFuncion;
  List<Equipo>? datoBaseEquipo;
  List<EquipoUsuario>? datoBaseEquipoUsuario;
  List<Cliente>? datoBaseCliente;
  

  DatosBase({
    this.datoBaseMenu,
    this.datoBasePerfiles,
    this.datoBaseUsuarios,
    this.datoBaseMenuFuncion,
    this.datoBaseEquipo,
    this.datoBaseEquipoUsuario,
    this.datoBaseCliente,
  });

  factory DatosBase.fromJson(Map<String, dynamic> json) {
    return DatosBase(
      datoBaseMenu: json["datoBaseMenu"] != null
          ? List<Menu>.from(json["datoBaseMenu"].map((x) => Menu.fromJson(x)))
          : [],
      datoBasePerfiles: json["datoBasePerfiles"] != null
          ? List<Perfiles>.from(json["datoBasePerfiles"].map((x) => Perfiles.fromJson(x)))
          : [],
      datoBaseUsuarios: json["datoBaseUsuarios"] != null
          ? List<Usuario>.from(json["datoBaseUsuarios"].map((x) => Usuario.fromJson(x)))
          : [],
      datoBaseMenuFuncion: json["datoBaseMenuFuncion"] != null
          ? List<MenuFuncion>.from(json["datoBaseMenuFuncion"].map((x) => MenuFuncion.fromJson(x)))
      : [],
    datoBaseEquipo: json["datoBaseEquipo"] != null
      ? List<Equipo>.from(json["datoBaseEquipo"].map((x) => Equipo.fromJson(x)))
      : [],
    datoBaseEquipoUsuario: json["datoBaseEquipoUsuario"] != null
      ? List<EquipoUsuario>.from(json["datoBaseEquipoUsuario"].map((x) => EquipoUsuario.fromJson(x)))
      : [],
    datoBaseCliente: json["datoBaseCliente"] != null
      ? List<Cliente>.from(json["datoBaseCliente"].map((x) => Cliente.fromJson(x)))
      : [],
    );
  }

  Map<String, dynamic> toJson() => {
        "datoBaseMenu": datoBaseMenu?.map((x) => x.toJson()).toList(),
        "datoBasePerfiles": datoBasePerfiles?.map((x) => x.toJson()).toList(),
        "datoBaseUsuarios": datoBaseUsuarios?.map((x) => x.toJson()).toList(),
        "datoBaseMenuFuncion": datoBaseMenuFuncion?.map((x) => x.toJson()).toList(), 
        "datoBaseEquipo": datoBaseEquipo?.map((x) => x.toJson()).toList(),
        "datoBaseEquipoUsuario": datoBaseEquipoUsuario?.map((x) => x.toJson()).toList(),
        "datoBaseCliente": datoBaseCliente?.map((x) => x.toJson()).toList(),
      };
}
