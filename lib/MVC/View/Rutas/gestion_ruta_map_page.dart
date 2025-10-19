import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:nexa/Widgets/shimmer.dart';

class GestionRutaMapPage extends StatefulWidget {
  const GestionRutaMapPage({super.key});

  @override
  State<GestionRutaMapPage> createState() => _GestionRutaMapPageState();
}

class _GestionRutaMapPageState extends State<GestionRutaMapPage> {
  final MapController _map = MapController();
  final FlutterTts _tts = FlutterTts();
  final Distance _dist = const Distance();

  bool _loading = true;
  bool _followUser = true;          // seguir cámara a la posición
  bool _voiceOn = true;             // TTS
  bool _usarPlanificacion = true;   // ordenar por planificación
  bool _darkMode = false;           // modo oscuro de mapa

  static const Color nexaAzul = Color(0xFF0A2463);
  static const Color nexaCian = Colors.cyanAccent;

  final String _apiKey =
      "eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6IjdlZjJhNTY1ZjBmZjQ0OGU4ZTllNDQ2NThlNWI4ODQ5IiwiaCI6Im11cm11cjY0In0=";

  /// 🔹 Datos de ejemplo (reemplaza por tu API)
  final List<Map<String, dynamic>> _clientes = [
    {"id": 1, "nombre": "Cliente 1", "direccion": "Monjitas 1000, Santiago", "lat": -33.4372, "lng": -70.6506},
    {"id": 2, "nombre": "Cliente 2", "direccion": "Av. Libertador Bernardo O’Higgins 1200", "lat": -33.4455, "lng": -70.6608},
    {"id": 3, "nombre": "Cliente 3", "direccion": "Av. Matta 300", "lat": -33.4652, "lng": -70.6362},
    {"id": 4, "nombre": "Cliente 4", "direccion": "Plaza Ñuñoa", "lat": -33.4565, "lng": -70.5970},
  ];

  final List<Map<String, dynamic>> _planDia = [
    {"clienteId": 2, "fecha": "2025-10-14", "orden": 1},
    {"clienteId": 1, "fecha": "2025-10-14", "orden": 2},
    {"clienteId": 4, "fecha": "2025-10-14", "orden": 3},
    {"clienteId": 3, "fecha": "2025-10-14", "orden": 4},
  ];

  // Estado dinámico
  LatLng? _pos;
  double _bearing = 0;
  StreamSubscription<Position>? _posSub;

  List<LatLng> _shape = [];
  String _summary = "";
  List<dynamic> _steps = [];
  String _nextInstruction = "Calculando ruta…";
  double _nextInstructionDist = 0;
  double _progress = 0;
  int _currentStepIdx = 0;

  // Gestión de planificación/visitas
  final Set<int> _visitados = {}; // clienteId visitados

  // Índice de destino enfocado en la lista actual (para anterior/siguiente)
  int _destinoIndex = 0;

  @override
  void initState() {
    super.initState();
    _configurarTTS();
    _init();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    super.dispose();
  }

  // --- CONFIGURAR TTS ---
  Future<void> _configurarTTS() async {
    await _tts.setLanguage("es-ES");
    await _tts.setPitch(1.0);
    await _tts.setSpeechRate(0.63);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);
  }

  // --- INICIALIZAR ---
  Future<void> _init() async {
    try {
      final pos = await _obtenerUbicacion();
      _pos = LatLng(pos.latitude, pos.longitude);

      final ruta = _rutaActualOrdenada();
      await _fetchRutaMultiple(ruta);
      _escucharGPS();

      // inicializa índice con primer no visitado (o 0)
      _destinoIndex = _indiceSiguienteNoVisitado(ruta);
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        AppSnackBar.error(context, "Error: $e");
      }
    }
  }

  Future<Position> _obtenerUbicacion() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.deniedForever || perm == LocationPermission.denied) {
      throw Exception("Permiso de ubicación denegado.");
    }
    return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
  }

  // --- RUTA ACTUAL SEGÚN TOGGLE ---
  List<Map<String, dynamic>> _rutaActualOrdenada() {
    return _usarPlanificacion
        ? _ordenarPorPlanificacion(_planDia, _clientes)
        : _ordenarPorRuta(_pos!, _clientes);
  }

  // --- ORDENAR POR PLANIFICACIÓN ---
  List<Map<String, dynamic>> _ordenarPorPlanificacion(
    List<Map<String, dynamic>> plan,
    List<Map<String, dynamic>> clientes,
  ) {
    final mapaClientes = {for (final c in clientes) c["id"]: c};
    final hoy = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final planFiltrado = plan
        .where((p) => (p["fecha"] ?? "") == hoy)
        .toList()
      ..sort((a, b) => (a["orden"] as int).compareTo(b["orden"] as int));

    final ruta = <Map<String, dynamic>>[];
    for (final p in planFiltrado) {
      final c = mapaClientes[p["clienteId"]];
      if (c != null && c["lat"] != null && c["lng"] != null) {
        ruta.add({...c, "orden": p["orden"]});
      }
    }
    return ruta.isEmpty ? clientes : ruta;
  }

  // --- ORDENAR POR DISTANCIA ---
  List<Map<String, dynamic>> _ordenarPorRuta(LatLng inicio, List<Map<String, dynamic>> puntos) {
    final restantes = List<Map<String, dynamic>>.from(puntos);
    final ordenados = <Map<String, dynamic>>[];
    LatLng actual = inicio;
    while (restantes.isNotEmpty) {
      restantes.sort((a, b) {
        final da = _dist(actual, LatLng(a["lat"], a["lng"]));
        final db = _dist(actual, LatLng(b["lat"], b["lng"]));
        return da.compareTo(db);
      });
      final siguiente = restantes.removeAt(0);
      ordenados.add(siguiente);
      actual = LatLng(siguiente["lat"], siguiente["lng"]);
    }
    return ordenados;
  }

  // --- CALCULAR RUTA MULTIPLE ---
  Future<void> _fetchRutaMultiple(List<Map<String, dynamic>> ruta) async {
    _shape.clear();
    _steps.clear();

    for (int i = 0; i < ruta.length; i++) {
      final origen = i == 0 ? _pos! : LatLng(ruta[i - 1]["lat"], ruta[i - 1]["lng"]);
      final destino = LatLng(ruta[i]["lat"], ruta[i]["lng"]);
      final segmento = await _fetchRoute(origen, destino);
      _shape.addAll(segmento["shape"]);
      _steps.addAll(segmento["steps"]);
    }

    final total = _longitudPolyline(_shape);
    _summary = "${_formatMeters(total)} · ${ruta.length} destinos";
  }

  Future<Map<String, dynamic>> _fetchRoute(LatLng origin, LatLng dest) async {
    final start = "${origin.longitude},${origin.latitude}";
    final end = "${dest.longitude},${dest.latitude}";
    final url = Uri.parse(
        "https://api.openrouteservice.org/v2/directions/driving-car?api_key=$_apiKey&start=$start&end=$end");
    final res = await http.get(url);
    if (res.statusCode != 200) throw Exception("Error ORS: ${res.statusCode}");
    final data = jsonDecode(res.body);
    final feature = data["features"][0];

    final coords = feature["geometry"]["coordinates"] as List;
    final shape = coords.map<LatLng>((p) => LatLng(p[1], p[0])).toList();

    final steps = (feature["properties"]["segments"][0]["steps"] as List)
        .map((s) => {
              "instruction": _traducirInstruccion(s["instruction"]),
              "way_points": s["way_points"]
            })
        .toList();

    return {"shape": shape, "steps": steps};
  }

  // --- TRADUCCIÓN DE INSTRUCCIONES ---
  String _traducirInstruccion(String text) {
    final t = text.toLowerCase();
    if (t.contains("head")) return "Comienza hacia ${_extraerCalle(t)}";
    if (t.contains("turn right")) return "Gira a la derecha en ${_extraerCalle(t)}";
    if (t.contains("turn left")) return "Gira a la izquierda en ${_extraerCalle(t)}";
    if (t.contains("continue")) return "Continúa por ${_extraerCalle(t)}";
    if (t.contains("destination")) return "Has llegado a tu destino";
    return text;
  }

  String _extraerCalle(String t) {
    final partes = t.split("on ");
    return partes.length > 1 ? partes.last : "";
  }

  // --- GPS ---
  void _escucharGPS() {
    _posSub?.cancel();
    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 3),
    ).listen((p) {
      final prev = _pos;
      _pos = LatLng(p.latitude, p.longitude);
      if (prev != null) _bearing = _calcularBearing(prev, _pos!);

      if (_followUser && _pos != null) {
        _map.move(_pos!, _map.camera.zoom);
      }
      _actualizarTurnByTurn();
      _actualizarProgresoPolyline();
      setState(() {});
    });
  }

  // --- DESACTIVAR FOLLOW SI USUARIO MUEVE/ZOOMEA ---
  void _onMapUserInteraction(MapEvent event) {
    if (event.source != MapEventSource.custom) {
      if (_followUser) setState(() => _followUser = false);
    }
  }

  // --- TURNO A TURNO ---
  Future<void> _actualizarTurnByTurn() async {
    if (_steps.isEmpty || _pos == null || _shape.isEmpty) return;
    final step = _steps[_currentStepIdx];
    final wayPts = (step["way_points"] as List).cast<int>();
    final LatLng target = _shape[wayPts.last.clamp(0, _shape.length - 1)];
    _nextInstruction = step["instruction"].toString();
    _nextInstructionDist = _dist(_pos!, target);
    if (_nextInstructionDist < 25 && _currentStepIdx < _steps.length - 1) {
      _currentStepIdx++;
      if (_voiceOn) await _tts.speak(_nextInstruction);
    }
  }

  // --- UTILIDADES ---
  double _calcularBearing(LatLng from, LatLng to) {
    final lat1 = from.latitude * math.pi / 180;
    final lat2 = to.latitude * math.pi / 180;
    final dLon = (to.longitude - from.longitude) * math.pi / 180;
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) - math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  double _longitudPolyline(List<LatLng> pts) {
    double d = 0;
    for (int i = 0; i < pts.length - 1; i++) {
      d += _dist(pts[i], pts[i + 1]);
    }
    return d;
  }

  String _formatMeters(double m) =>
      m < 950 ? "${m.toStringAsFixed(0)} m" : "${(m / 1000).toStringAsFixed(1)} km";

  // --- PROGRESO ---
  void _actualizarProgresoPolyline() {
    if (_pos == null || _shape.length < 2) return;
    final total = _longitudPolyline(_shape);
    double recorrido = 0;
    for (int i = 0; i < _shape.length - 1; i++) {
      final a = _shape[i];
      final b = _shape[i + 1];
      final seg = _dist(a, b);
      if (_dist(_pos!, b) < _dist(_pos!, a)) recorrido += seg;
      else break;
    }
    _progress = total == 0 ? 0 : (recorrido / total).clamp(0, 1);
  }

  // --- RECALCULAR ---
  Future<void> _recalcularRuta() async {
    if (_pos == null) return;
    setState(() => _loading = true);
    _currentStepIdx = 0;
    _progress = 0;
    final ruta = _rutaActualOrdenada();
    await _fetchRutaMultiple(ruta);
    // mantener el índice en rango
    _destinoIndex = _destinoIndex.clamp(0, (ruta.length - 1).clamp(0, ruta.length - 1));
    if (mounted) setState(() => _loading = false);
  }

  // --- Siguiente destino no visitado ---
  Map<String, dynamic>? _siguienteDestino() {
    final ruta = _ordenarPorPlanificacion(_planDia, _clientes);
    for (final c in ruta) {
      final id = c["id"] as int;
      if (!_visitados.contains(id)) return c;
    }
    return null;
  }

  int _indiceSiguienteNoVisitado(List<Map<String, dynamic>> ruta) {
    for (int i = 0; i < ruta.length; i++) {
      final id = ruta[i]["id"] as int;
      if (!_visitados.contains(id)) return i;
    }
    return 0;
  }

  // --- Navegación Anterior / Siguiente ---
  void _goNext() {
    final ruta = _rutaActualOrdenada();
    if (ruta.isEmpty) return;
    setState(() {
      _destinoIndex = (_destinoIndex + 1) % ruta.length;
    });
    final c = ruta[_destinoIndex];
    _map.move(LatLng(c["lat"], c["lng"]), 16);
  }

  void _goPrev() {
    final ruta = _rutaActualOrdenada();
    if (ruta.isEmpty) return;
    setState(() {
      _destinoIndex = (_destinoIndex - 1) < 0 ? ruta.length - 1 : _destinoIndex - 1;
    });
    final c = ruta[_destinoIndex];
    _map.move(LatLng(c["lat"], c["lng"]), 16);
  }

  // --- MARCADORES ---
  List<Marker> _markers() {
    final markers = <Marker>[];

    // Usuario
    if (_pos != null) {
      markers.add(
        Marker(
          point: _pos!,
          width: 60,
          height: 60,
          child: Transform.rotate(
            angle: _bearing * math.pi / 180,
            child: const Icon(Icons.navigation_rounded, color: nexaCian, size: 40),
          ),
        ),
      );
    }

    // Para resaltar siguiente no visitado
    final next = _siguienteDestino();
    final nextId = next != null ? next["id"] as int : null;

    // Numeración según planificación
    final ordenPorId = <int, int>{};
    final hoy = DateFormat('yyyy-MM-dd').format(DateTime.now());
    for (final p in _planDia) {
      if (p["fecha"] == hoy) ordenPorId[p["clienteId"] as int] = p["orden"] as int;
    }

    for (int i = 0; i < _clientes.length; i++) {
      final c = _clientes[i];
      final id = c["id"] as int;
      final numOrden = ordenPorId[id] ?? (i + 1);
      final esVisitado = _visitados.contains(id);
      final esSiguiente = id == nextId;

      markers.add(
        Marker(
          point: LatLng(c["lat"], c["lng"]),
          width: 270,
          height: 120,
          child: _MarkerCliente(
            numero: numOrden,
            nombre: c["nombre"] ?? "",
            direccion: c["direccion"] ?? "",
            atenuado: esVisitado,
            resaltar: esSiguiente,
          ),
        ),
      );
    }
    return markers;
  }

  // --- UI ---
  @override
  Widget build(BuildContext context) {
    if (_loading || _pos == null) {
      return const _MapSkeleton();
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _pos!,
              initialZoom: 14,
              onMapEvent: _onMapUserInteraction, // desactiva follow al mover/zoom
            ),
            children: [
              // Tema de mapa según _darkMode
              TileLayer(
                urlTemplate: _darkMode
                    ? "https://cartodb-basemaps-a.global.ssl.fastly.net/dark_all/{z}/{x}/{y}.png"
                    : "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                userAgentPackageName: 'cl.nexa.app',
              ),
              if (_shape.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(points: _shape, strokeWidth: 10, color: Colors.black26),
                    Polyline(points: _shape, strokeWidth: 6, color: nexaAzul),
                  ],
                ),
              MarkerLayer(markers: _markers()),
            ],
          ),
          _buildHUD(),
          _buildInstructionPanel(),
          _buildRightSideButtons(), // 👈 vertical, derecha centrado
        ],
      ),
    );
  }

  // --- HUD superior ---
  Widget _buildHUD() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.95),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.access_time, color: Colors.blueGrey.shade600),
              const SizedBox(width: 6),
              Text(DateFormat('HH:mm').format(DateTime.now()),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(width: 14),
              const Icon(Icons.route, color: nexaAzul),
              const SizedBox(width: 6),
              Expanded(
                child: Text(_summary,
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Panel inferior con instrucción ---
  Widget _buildInstructionPanel() {
    return Positioned(
      left: 14,
      right: 14,
      bottom: 18,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Icon(Icons.navigation_rounded, color: nexaAzul, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _nextInstruction,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Text(_formatMeters(_nextInstructionDist),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            IconButton(
              icon: const Icon(Icons.volume_up, size: 22),
              onPressed: _voiceOn ? () => _tts.speak(_nextInstruction) : null,
              tooltip: "Repetir indicación",
            ),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _progress.clamp(0, 1),
              minHeight: 6,
              backgroundColor: Colors.grey.shade300,
              color: nexaAzul,
            ),
          )
        ]),
      ),
    );
  }

  // --- Botonera vertical derecha (estilo Google Maps, aireado) ---
  Widget _buildRightSideButtons() {
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(right: 12.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _roundFab(icon: Icons.arrow_upward_rounded, tooltip: "Anterior destino", onTap: _goPrev),
            const SizedBox(height: 12),
            _roundFab(icon: Icons.arrow_downward_rounded, tooltip: "Siguiente destino", onTap: _goNext),
            const SizedBox(height: 12),
            _roundFab(
              icon: _followUser ? Icons.my_location : Icons.location_searching,
              tooltip: _followUser ? "Siguiendo ubicación" : "Centrar en mi ubicación",
              onTap: () {
                if (_pos != null) {
                  setState(() => _followUser = true);
                  _map.move(_pos!, 16);
                }
              },
            ),
            const SizedBox(height: 12),
            _roundFab(icon: Icons.list_alt_rounded, tooltip: "Ver destinos", onTap: () => _mostrarModalDestinos(context)),
            const SizedBox(height: 12),
            _roundFab(icon: Icons.tune_rounded, tooltip: "Opciones", onTap: () => _mostrarPopupOpciones(context)),
          ],
        ),
      ),
    );
  }

  Widget _roundFab({required IconData icon, required String tooltip, required VoidCallback onTap}) {
    return Material(
      shape: const CircleBorder(),
      color: Colors.white,
      elevation: 6,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Center(child: Icon(icon, color: nexaAzul, size: 26)),
        ),
      ),
    );
  }

  // --- POPUP DE OPCIONES (blanco, sin transparencia) ---
  Future<void> _mostrarPopupOpciones(BuildContext context) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white, // 👈 blanco sólido
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12)],
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Opciones de ruta",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: nexaAzul)),
                const SizedBox(height: 6),
                const Divider(height: 16),
                _toggleTile(
                  title: "Seguir mi ubicación",
                  value: _followUser,
                  onChanged: (v) => setState(() => _followUser = v),
                  icon: Icons.navigation_rounded,
                ),
                _toggleTile(
                  title: "Voz de instrucciones",
                  value: _voiceOn,
                  onChanged: (v) => setState(() => _voiceOn = v),
                  icon: Icons.volume_up,
                ),
                _toggleTile(
                  title: "Usar planificación diaria",
                  subtitle: "Ordena según orden_planificación",
                  value: _usarPlanificacion,
                  onChanged: (v) => setState(() => _usarPlanificacion = v),
                  icon: Icons.calendar_today,
                ),
                _toggleTile(
                  title: "Modo oscuro del mapa",
                  value: _darkMode,
                  onChanged: (v) => setState(() => _darkMode = v),
                  icon: Icons.dark_mode,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _solidButton(
                        icon: Icons.refresh,
                        label: "Recalcular",
                        onTap: () async {
                          Navigator.of(ctx).pop();
                          await _recalcularRuta();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _solidButton(
                        icon: Icons.cleaning_services,
                        label: "Limpiar visitados",
                        onTap: () {
                          setState(() => _visitados.clear());
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _outlineButton(
                  icon: Icons.map,
                  label: "Ver toda la ruta",
                  onTap: () {
                    if (_shape.isNotEmpty) {
                      _map.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(_shape)));
                    }
                    Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _solidButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: nexaAzul,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  Widget _outlineButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: nexaAzul,
        side: BorderSide(color: nexaAzul.withOpacity(0.35)),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  Widget _toggleTile({
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required IconData icon,
  }) {
    return ListTile(
      leading: Icon(icon, color: nexaAzul),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: Colors.white,
        activeTrackColor: nexaAzul,        // track azul
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: Colors.black12,
        thumbIcon: MaterialStateProperty.resolveWith<Icon?>((states) {
          final isOn = states.contains(MaterialState.selected);
          return Icon(isOn ? Icons.check : Icons.close, size: 16, color: isOn ? nexaAzul : Colors.grey);
        }),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  // --- MODAL DE DESTINOS ---
  void _mostrarModalDestinos(BuildContext context) {
    final ruta = _rutaActualOrdenada();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.35,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 8),
                const Icon(Icons.drag_handle, color: Colors.grey, size: 28),
                const Text("Destinos planificados",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: nexaAzul)),
                const SizedBox(height: 8),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Text("Hoy: ${DateFormat('dd MMM').format(DateTime.now())}",
                          style: const TextStyle(color: Colors.black54)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          setState(() => _visitados.clear());
                          Navigator.pop(context);
                          _mostrarModalDestinos(context);
                        },
                        icon: const Icon(Icons.cleaning_services, size: 18),
                        label: const Text("Limpiar"),
                      )
                    ],
                  ),
                ),

                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: ruta.length,
                    itemBuilder: (context, i) {
                      final c = ruta[i];
                      final id = c["id"] as int;
                      final atenuado = _visitados.contains(id);
                      final distancia = _pos == null ? null : _dist(_pos!, LatLng(c["lat"], c["lng"]));
                      final distTxt = distancia == null
                          ? ""
                          : (distancia < 950 ? "${distancia.toStringAsFixed(0)} m" : "${(distancia / 1000).toStringAsFixed(1)} km");

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2))],
                            border: Border.all(color: nexaAzul.withOpacity(0.12)),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: atenuado ? Colors.grey : nexaAzul,
                              radius: 16,
                              child: Text(
                                "${c["orden"] ?? (i + 1)}",
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                            title: Text(
                              c["nombre"],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: atenuado ? Colors.black54 : Colors.black87),
                            ),
                            subtitle: Text(
                              [c["direccion"], if (distTxt.isNotEmpty) " · $distTxt"].join(""),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: atenuado ? Colors.black45 : Colors.black87),
                            ),
                            trailing: Wrap(
                              spacing: 6,
                              children: [
                                IconButton(
                                  tooltip: "Centrar en el mapa",
                                  icon: const Icon(Icons.center_focus_strong),
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _map.move(LatLng(c["lat"], c["lng"]), 16);
                                    setState(() => _destinoIndex = i);
                                  },
                                ),
                                IconButton(
                                  tooltip: atenuado ? "Marcar como pendiente" : "Marcar como visitado",
                                  icon: Icon(atenuado ? Icons.undo : Icons.check_circle,
                                      color: atenuado ? Colors.orange : Colors.green),
                                  onPressed: () {
                                    setState(() {
                                      if (atenuado) {
                                        _visitados.remove(id);
                                      } else {
                                        _visitados.add(id);
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              _map.move(LatLng(c["lat"], c["lng"]), 16);
                              setState(() => _destinoIndex = i);
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],
            );
          },
        );
      },
    );
  }
}

class _MapSkeleton extends StatelessWidget {
  const _MapSkeleton();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // HUD
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    ShimmerCircle(size: 20),
                    SizedBox(width: 8),
                    ShimmerBox(height: 16, width: 200),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Mapa placeholder
            Expanded(child: Container(color: Colors.black26, child: const Center(child: ShimmerBox(height: 12, width: 220))))
          ],
        ),
      ),
    );
  }
}

// ====== WIDGET MARCADOR CON ETIQUETA ======
class _MarkerCliente extends StatelessWidget {
  final int numero;
  final String nombre;
  final String direccion;
  final bool atenuado;
  final bool resaltar;

  const _MarkerCliente({
    required this.numero,
    required this.nombre,
    required this.direccion,
    this.atenuado = false,
    this.resaltar = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color badgeColor = resaltar
        ? Colors.green
        : (atenuado ? Colors.grey : _GestionRutaMapPageState.nexaAzul);

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minWidth: 180, maxWidth: 250),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
              border: Border.all(color: _GestionRutaMapPageState.nexaAzul.withOpacity(0.15)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Número redondo
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: badgeColor, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Text(
                    "$numero",
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                // Textos
                Expanded(
                  child: Opacity(
                    opacity: atenuado ? 0.55 : 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        const SizedBox(height: 2),
                        Text(direccion, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.black87)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Icon(Icons.location_on, color: Colors.redAccent, size: 32),
        const SizedBox(height: 2),
      ],
    );
  }
}
