import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nexa/Services/notificadores/user_photo_notifier.dart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nexa/Services/session_manager.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';

// ===================== PERFIL =====================
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late SessionManager session;

  @override
  void initState() {
    super.initState();
    session = SessionManager();
  }

  /// Selecciona foto desde la galería y guarda en preferencias
  Future<void> _seleccionarFoto() async {
    final picker = ImagePicker();
    final imagen = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);

    if (imagen != null) {
      final bytes = await imagen.readAsBytes();

      // Guardar la foto codificada en Base64 en SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('usuario_foto', base64Encode(bytes));
      userPhotoNotifier.value = bytes; 

      AppSnackBar.success(context, "Foto de perfil actualizada correctamente");
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSession = session.nombreUsuario.isNotEmpty || session.correoUsuario.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil de Usuario'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: hasSession ? Column(
          children: [
            // 🔹 Imagen de perfil con botón cámara
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                CircleAvatar(
                  radius: 62,
                  backgroundColor: Colors.grey[300],
                  child: CircleAvatar(
                    radius: 60,
                    backgroundImage: session.usuarioFoto != null
                        ? MemoryImage(session.usuarioFoto!)
                        : const AssetImage('lib/assets/imagen/NexaPerfil.png') as ImageProvider,
                  ),
                ),
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: InkWell(
                    onTap: _seleccionarFoto,
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF0a2463),
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(8),
                      child: const Icon(Icons.camera_alt, color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Text(
              session.nombreUsuario,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(session.correoUsuario),
            const SizedBox(height: 32),

            ListTile(
              leading: const Icon(Icons.phone),
              title: const Text('Teléfono'),
              subtitle: Text(session.telefonoUsuario),
            ),
            ListTile(
              leading: const Icon(Icons.work),
              title: const Text('Perfil'),
              subtitle: Text(session.perfilUsuario),
            ),
          ],
        ) : const _ProfileSkeleton(),
      ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        ShimmerCircle(size: 124),
        SizedBox(height: 16),
        ShimmerBox(height: 20, width: 200),
        SizedBox(height: 8),
        ShimmerBox(height: 14, width: 240),
        SizedBox(height: 24),
        ShimmerBox(height: 56, radius: 12),
        SizedBox(height: 10),
        ShimmerBox(height: 56, radius: 12),
      ],
    );
  }
}
