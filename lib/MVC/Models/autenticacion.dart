class Autenticacion {
  String username;
  String password;

  Autenticacion({
    required this.username,
    required this.password,
  });

  Map<String, dynamic> toJson() => {
        "Username": username,
        "Password": password,
      };
}
