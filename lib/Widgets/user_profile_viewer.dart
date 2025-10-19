import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:nexa/MVC/Models/usuario.dart';

/// Muestra un visor de perfil en un BottomSheet con info básica del usuario
Future<void> showUserProfileViewer({
  required BuildContext context,
  required Usuario usuario,
}) async {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;

  String _initials(String? name) {
    final n = (name ?? '').trim();
    if (n.isEmpty) return '?';
    final parts = n.split(RegExp(r"\s+")).where((e) => e.isNotEmpty).toList();
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  ImageProvider? _avatarImage(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    return MemoryImage(bytes);
  }

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (ctx, controller) {
          return Column(
            children: [
              const SizedBox(height: 8),
              Container(height: 4, width: 40, decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 8),
              ListTile(
                leading: CircleAvatar(
                  radius: 28,
                  backgroundColor: colors.primaryContainer,
                  backgroundImage: _avatarImage(usuario.ausFoto),
                  child: _avatarImage(usuario.ausFoto) == null
                      ? Text(_initials(usuario.ausNombre), style: const TextStyle(fontWeight: FontWeight.bold))
                      : null,
                ),
                title: Text(usuario.ausNombre ?? 'Usuario', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(usuario.perfiles?.isNotEmpty == true ? usuario.perfiles! : 'Sin perfiles'),
                trailing: IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.all(16),
                  children: [
                    _InfoTile(icon: Icons.badge_outlined, label: 'Login', value: usuario.ausLogin),
                    _InfoTile(icon: Icons.mail_outline, label: 'Correo', value: usuario.ausCorreo),
                    _InfoTile(icon: Icons.phone_outlined, label: 'Teléfono', value: usuario.ausTelefono),
                    _InfoTile(icon: Icons.domain_outlined, label: 'Cliente', value: usuario.clienteNombre),
                    _InfoTile(icon: Icons.group_outlined, label: 'Equipo', value: usuario.equipoNombre),
                    _InfoTile(icon: Icons.tag_outlined, label: 'Perfiles', value: usuario.perfiles),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  const _InfoTile({required this.icon, required this.label, this.value});

  @override
  Widget build(BuildContext context) {
    final v = (value ?? '').trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                const SizedBox(height: 2),
                Text(v.isEmpty ? '—' : v, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
