import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'formulario_planificacion_page.dart';
import 'gestion_ruta_map_page.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';

class GestionRutasPage extends StatefulWidget {
  const GestionRutasPage({super.key});

  @override
  State<GestionRutasPage> createState() => _GestionRutasPageState();
}

class _GestionRutasPageState extends State<GestionRutasPage> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  final Map<DateTime, List<Map<String, dynamic>>> _planificaciones = {};
  static const Color nexaAzul = Color(0xFF0A2463);
  bool _loading = true;
  DateTime? _loadingStart;
  static const int _skeletonMinMs = 1200;

  @override
  void initState() {
    super.initState();
    _loading = true;
    _loadingStart = DateTime.now();
    initializeDateFormatting('es_ES');
    _selectedDay = _normalizeDate(DateTime.now());
    _cargarEjemplo();
    // Asegurar que el shimmer se vea al menos ~1.2s
    final elapsed = DateTime.now().difference(_loadingStart ?? DateTime.now()).inMilliseconds;
    final remain = _skeletonMinMs - elapsed;
    Future.delayed(Duration(milliseconds: remain > 0 ? remain : 0), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  DateTime _normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  void _cargarEjemplo() {
    final hoy = _normalizeDate(DateTime.now());
    _planificaciones[hoy] = [
      {
        "orden": 1,
        "cliente": "Cliente 1 - Monjitas 1000",
        "equipo": "Equipo Norte",
        "servicio": "Despacho de Productos",
        "hora": "09:00",
        "visitado": false,
      },
      {
        "orden": 2,
        "cliente": "Cliente 2 - Plaza Ñuñoa",
        "equipo": "Equipo Sur",
        "servicio": "Servicio de Limpieza",
        "hora": "11:30",
        "visitado": true,
      },
    ];
  }

  void _onDaySelected(DateTime d, DateTime f) {
    setState(() {
      _selectedDay = _normalizeDate(d);
      _focusedDay = f;
    });
  }

  List<Map<String, dynamic>> _getPlanDia(DateTime d) {
    final k = _normalizeDate(d);
    final l = List<Map<String, dynamic>>.from(_planificaciones[k] ?? []);
    l.sort((a, b) => (a["orden"] as int).compareTo(b["orden"] as int));
    return l;
  }

  void _abrirFormulario(DateTime f) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FormularioPlanificacionPage(fechaSeleccionada: f)),
    );
    setState(() {});
  }

  void _abrirMapaDia(DateTime f) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const GestionRutaMapPage()));
  }

  void _terminarDia() {
    AppSnackBar.success(context, "Día cerrado exitosamente ✅");
  }

  @override
  Widget build(BuildContext context) {
    final planDia = _getPlanDia(_selectedDay ?? DateTime.now());
    final colorP = Theme.of(context).colorScheme.primary;
    final colorBg = Theme.of(context).colorScheme.background;

    return Scaffold(
      backgroundColor: colorBg,
      appBar: AppBar(title: const Text("Gestión de Rutas")),
      body: _loading
          ? const _RutasSkeleton()
          : Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // ===== CALENDARIO =====
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TableCalendar(
                  locale: 'es_ES',
                  firstDay: DateTime.utc(2020, 1, 1),
                  lastDay: DateTime.utc(2030, 12, 31),
                  focusedDay: _focusedDay,
                  selectedDayPredicate: (d) => isSameDay(_selectedDay, _normalizeDate(d)),
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  calendarStyle: CalendarStyle(
                    todayDecoration: BoxDecoration(color: colorP.withOpacity(0.25), shape: BoxShape.circle),
                    selectedDecoration: BoxDecoration(color: colorP, shape: BoxShape.circle),
                    weekendTextStyle: const TextStyle(color: Colors.redAccent),
                    selectedTextStyle: const TextStyle(color: Colors.white),
                  ),
                  headerStyle: const HeaderStyle(
                    titleCentered: true,
                    formatButtonVisible: false,
                    titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  onDaySelected: _onDaySelected,
                  onPageChanged: (f) => _focusedDay = f,
                ),
              ),
            ),

            const SizedBox(height: 6),

            // ===== BOTONES ACCIÓN COMPACTOS =====
            Row(
              children: [
                _miniBtn(
                  colorP,
                  Icons.add,
                  "Agregar",
                  () => _abrirFormulario(_selectedDay ?? DateTime.now()),
                ),
                const SizedBox(width: 6),
                if (planDia.isNotEmpty)
                  _miniBtn(
                    Colors.green.shade700,
                    Icons.map_rounded,
                    "Ver ruta",
                    () => _abrirMapaDia(_selectedDay ?? DateTime.now()),
                  ),
                const SizedBox(width: 6),
                _miniBtn(
                  Colors.red.shade700,
                  Icons.flag_circle_rounded,
                  "Terminar",
                  _terminarDia,
                ),
              ],
            ),

            const SizedBox(height: 8),

            // ===== LISTA =====
            Expanded(
              child: planDia.isEmpty
                  ? _noHay()
                  : ReorderableListView.builder(
                      itemCount: planDia.length,
                      onReorder: (o, n) {
                        setState(() {
                          if (n > o) n -= 1;
                          final m = planDia.removeAt(o);
                          planDia.insert(n, m);
                          for (int i = 0; i < planDia.length; i++) {
                            planDia[i]["orden"] = i + 1;
                          }
                          _planificaciones[_normalizeDate(_selectedDay ?? DateTime.now())] = planDia;
                        });
                      },
                      itemBuilder: (c, i) => _card(planDia[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniBtn(Color color, IconData icon, String text, VoidCallback onTap) {
    return Expanded(
      child: SizedBox(
        height: 36,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            elevation: 2,
          ),
          icon: Icon(icon, color: Colors.white, size: 16),
          label: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
          onPressed: onTap,
        ),
      ),
    );
  }

  Widget _noHay() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, size: 50, color: Colors.grey.shade400),
            const SizedBox(height: 6),
            const Text("No hay planificaciones para este día",
                style: TextStyle(color: Colors.black54, fontSize: 14)),
          ],
        ),
      );

  Widget _card(Map<String, dynamic> p) {
    final tipo = p["servicio"];
    final visitado = p["visitado"] == true;
    IconData icono;
    Color colorTipo;

    switch (tipo) {
      case "Despacho de Productos":
        icono = Icons.local_shipping_rounded;
        colorTipo = nexaAzul;
        break;
      case "Servicio de Limpieza":
        icono = Icons.cleaning_services_rounded;
        colorTipo = Colors.green;
        break;
      case "Servicio de Limpieza con producto":
        icono = Icons.sanitizer_rounded;
        colorTipo = Colors.teal;
        break;
      default:
        icono = Icons.miscellaneous_services;
        colorTipo = Colors.grey;
    }

    return Card(
      key: ValueKey(p["orden"]),
      elevation: 3,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        leading: Stack(
          alignment: Alignment.center,
          children: [
            CircleAvatar(
              backgroundColor: visitado ? Colors.green : colorTipo,
              radius: 18,
              child: Text("${p["orden"]}",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
            if (visitado)
              const Positioned(
                right: 0,
                bottom: 0,
                child: Icon(Icons.check_circle, color: Colors.white, size: 14),
              ),
          ],
        ),
        title: Text(p["cliente"],
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icono, color: colorTipo, size: 14),
              const SizedBox(width: 4),
              Text(tipo, style: TextStyle(color: colorTipo, fontSize: 13)),
            ]),
            Text("Equipo: ${p["equipo"]}",
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
            Text("Hora: ${p["hora"]}",
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'editar') _abrirFormulario(_selectedDay ?? DateTime.now());
            if (v == 'reprogramar') {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Reprogramar aún no implementado.")));
            }
            if (v == 'visitado') {
              setState(() => p["visitado"] = !(p["visitado"] ?? false));
            }
          },
          itemBuilder: (c) => [
            const PopupMenuItem(
              value: 'editar',
              child: Row(children: [
                Icon(Icons.edit, size: 18, color: Colors.blue),
                SizedBox(width: 8),
                Text("Editar"),
              ]),
            ),
            const PopupMenuItem(
              value: 'reprogramar',
              child: Row(children: [
                Icon(Icons.schedule, size: 18, color: Colors.orange),
                SizedBox(width: 8),
                Text("Reprogramar"),
              ]),
            ),
            PopupMenuItem(
              value: 'visitado',
              child: Row(children: [
                Icon(
                  p["visitado"] == true
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  size: 18,
                  color: Colors.green,
                ),
                const SizedBox(width: 8),
                const Text("Marcar visitado"),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _RutasSkeleton extends StatelessWidget {
  const _RutasSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          // Calendario placeholder
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6, offset: const Offset(0, 2))],
            ),
            padding: const EdgeInsets.all(12),
            child: const ShimmerBox(height: 220, radius: 12),
          ),
          const SizedBox(height: 6),
          // Botones acción
          Row(
            children: const [
              Expanded(child: ShimmerBox(height: 36, radius: 8)),
              SizedBox(width: 6),
              Expanded(child: ShimmerBox(height: 36, radius: 8)),
              SizedBox(width: 6),
              Expanded(child: ShimmerBox(height: 36, radius: 8)),
            ],
          ),
          const SizedBox(height: 8),
          // Lista de cards
          Expanded(
            child: ListView.builder(
              itemCount: 6,
              itemBuilder: (_, __) => Card(
                elevation: 3,
                margin: const EdgeInsets.symmetric(vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      ShimmerCircle(size: 36),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(height: 14, width: 220),
                            SizedBox(height: 6),
                            ShimmerBox(height: 12, width: 160),
                            SizedBox(height: 6),
                            ShimmerBox(height: 12, width: 140),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      ShimmerBox(height: 28, width: 28, radius: 8),
                    ],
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
