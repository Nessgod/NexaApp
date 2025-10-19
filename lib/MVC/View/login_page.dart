import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:nexa/MVC/Controller/sabana_datos_controller.dart';
import 'package:nexa/MVC/Controller/usuario_controller.dart';
import 'package:nexa/MVC/Models/usuario.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ===================== PÁGINA DE LOGIN =====================
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usuarioController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  bool _obscurePassword = true;
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool('remember_me') ?? false;
    final savedUser = prefs.getString('remember_username') ?? '';
    setState(() {
      _rememberMe = remember;
      if (remember && savedUser.isNotEmpty) {
        _usuarioController.text = savedUser;
      }
    });
  }

/// Maneja el proceso de autenticación
Future<void> _login() async {
  if (!_formKey.currentState!.validate()) return;

  setState(() {
    _loading = true;
    _loadingStart = DateTime.now();
  });
  FocusScope.of(context).unfocus();

  final usuario = Usuario(
    ausLogin: _usuarioController.text.trim(),
    ausPassword: _passwordController.text.trim(),
  );

  final controller = UsuarioController();
  final sabanaController = SabanaDatosController();

  try {
    final respuesta = await controller.getLogin(usuario);

    final code = respuesta.code?.trim() ?? '';
    final codigo = respuesta.codigo ?? 0;

    if ((code == "200" || code == "OK") && codigo > 0 && !(respuesta.error ?? true)) {
      // 🔹 Obtener usuario completo
      final usuarioCompleto = await controller.getUsuario(codigo);

      if (usuarioCompleto != null) {
        // Guardar sesión activa
        final session = SessionManager();
        await session.saveActiveUser(usuarioCompleto);

        // Sincronizar sabana completa
        await sabanaController.saveSabanaDatosLocal();

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/');

        AppSnackBar.success(context, "Sesión iniciada correctamente");

        // Guardar/limpiar usuario recordado
        final prefs = await SharedPreferences.getInstance();
        if (_rememberMe) {
          await prefs.setBool('remember_me', true);
          await prefs.setString('remember_username', _usuarioController.text.trim());
        } else {
          await prefs.remove('remember_me');
          await prefs.remove('remember_username');
        }
      }
    } else {
      AppSnackBar.error(context, respuesta.detalle ?? "Usuario o contraseña incorrectos");
    }
  } catch (e) {
    AppSnackBar.alert(context, "Error de conexión: $e");
  } finally {
    final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
    final remain = _skeletonMinMs - elapsed;
    await Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0));
    if (mounted) setState(() => _loading = false);
  }
}
  /// Widget principal
  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF0a2463);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fondo corporativo con degradado y formas
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0a2463), Color(0xFF0077B6)],
              ),
            ),
          ),
          Positioned(
            top: -60,
            right: -40,
            child: _bubble(180, Colors.white.withOpacity(0.06)),
          ),
          Positioned(
            bottom: -50,
            left: -30,
            child: _bubble(140, Colors.white.withOpacity(0.05)),
          ),

          // Contenido
          Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          )
                        ],
                      ),
                      padding: const EdgeInsets.all(28),
                      child: _loading
                          ? const _LoginSkeleton()
                          : Form(
                              key: _formKey,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Branding
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Image.asset('lib/assets/imagen/logo_Nexa_Lg.png', height: 72),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Bienvenido a Nexa',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: primaryColor,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tecnología que impulsa tu gestión',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13.5),
                                  ),
                                  const SizedBox(height: 22),

                                  // Usuario
                                  _LabeledField(
                                    label: 'Usuario',
                                    child: TextFormField(
                                      controller: _usuarioController,
                                      textInputAction: TextInputAction.next,
                                      decoration: _inputDecoration(
                                        hint: 'Ingresa tu usuario',
                                        icon: Icons.person_outline,
                                      ),
                                      validator: (value) => (value == null || value.trim().isEmpty)
                                          ? 'Ingrese su usuario'
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // Contraseña
                                  _LabeledField(
                                    label: 'Contraseña',
                                    child: TextFormField(
                                      controller: _passwordController,
                                      obscureText: _obscurePassword,
                                      onFieldSubmitted: (_) => _login(),
                                      decoration: _inputDecoration(
                                        hint: 'Ingresa tu contraseña',
                                        icon: Icons.lock_outline,
                                        suffix: IconButton(
                                          tooltip: _obscurePassword ? 'Mostrar' : 'Ocultar',
                                          icon: Icon(
                                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                            color: Colors.grey,
                                          ),
                                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                        ),
                                      ),
                                      validator: (value) => (value == null || value.trim().isEmpty)
                                          ? 'Ingrese su contraseña'
                                          : null,
                                    ),
                                  ),

                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Checkbox(
                                        value: _rememberMe,
                                        onChanged: (v) async {
                                          final prefs = await SharedPreferences.getInstance();
                                          setState(() => _rememberMe = v ?? false);
                                          if (_rememberMe) {
                                            await prefs.setBool('remember_me', true);
                                            await prefs.setString('remember_username', _usuarioController.text.trim());
                                          } else {
                                            await prefs.remove('remember_me');
                                            await prefs.remove('remember_username');
                                          }
                                        },
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      const Text('Recordarme', style: TextStyle(fontSize: 13.5)),
                                      const Spacer(),
                                    ],
                                  ),

                                  const SizedBox(height: 10),
                                  // CTA
                                  SizedBox(
                                    height: 48,
                                    child: ElevatedButton(
                                      onPressed: _login,
                                      style: ElevatedButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        elevation: 2,
                                      ),
                                      child: Ink(
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [Color(0xFF0a2463), Color(0xFF0077B6)],
                                          ),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Center(
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.login_rounded, color: Colors.white),
                                              SizedBox(width: 8),
                                              Text('Iniciar sesión', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 16),
                                  const Divider(),
                                  const SizedBox(height: 12),
                                  const Text(
                                    '© Nexa 2025 · Todos los derechos reservados',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 11.5, color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginSkeleton extends StatelessWidget {
  const _LoginSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [
        ShimmerBox(height: 160, radius: 16),
        SizedBox(height: 20),
        ShimmerBox(height: 20, width: 200),
        SizedBox(height: 8),
        ShimmerBox(height: 14, width: 240),
        SizedBox(height: 26),
        ShimmerBox(height: 56, radius: 12),
        SizedBox(height: 16),
        ShimmerBox(height: 56, radius: 12),
        SizedBox(height: 24),
        ShimmerBox(height: 44, radius: 12),
        SizedBox(height: 16),
        ShimmerBox(height: 12, width: 220),
      ],
    );
  }
}

// Helper UI
InputDecoration _inputDecoration({required String hint, required IconData icon, Widget? suffix}) {
  return InputDecoration(
    hintText: hint,
    prefixIcon: Icon(icon, color: Colors.grey.shade700),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.grey.shade100,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFF0a2463), width: 1.4),
    ),
  );
}

class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const _LabeledField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade800)),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

Widget _bubble(double size, Color color) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
