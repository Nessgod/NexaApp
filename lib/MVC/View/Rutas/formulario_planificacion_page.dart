import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';
import 'package:dropdown_search/dropdown_search.dart';

class FormularioPlanificacionPage extends StatefulWidget {
  final DateTime fechaSeleccionada;

  const FormularioPlanificacionPage({super.key, required this.fechaSeleccionada});

  @override
  State<FormularioPlanificacionPage> createState() =>
      _FormularioPlanificacionPageState();
}

class _FormularioPlanificacionPageState
    extends State<FormularioPlanificacionPage> {
  static const Color nexaAzul = Color(0xFF0A2463);

  final TextEditingController _productoCtrl = TextEditingController();
  final TextEditingController _cantidadCtrl = TextEditingController();
  final TextEditingController _precioCtrl = TextEditingController();
  final TextEditingController _ordenCtrl = TextEditingController();

  String? _clienteSeleccionado;
  String? _equipoSeleccionado;
  String? _tipoServicio;
  String? _modoEntrega; // Retiro o Entrega
  final List<Map<String, dynamic>> _detalles = [];

  final List<String> _clientes = [
    "Cliente 1 - Monjitas 1000",
    "Cliente 2 - Plaza Ñuñoa",
    "Cliente 3 - Av. Matta 300",
    "Cliente 4 - Las Condes 900",
    "Cliente 5 - Providencia 321",
  ];

  final List<String> _equipos = ["Equipo Norte", "Equipo Sur", "Equipo Centro"];

  final List<String> _tiposServicio = [
    "Despacho de Productos",
    "Servicio de Limpieza",
    "Servicio de Limpieza con producto",
  ];

  void _agregarDetalle() {
    if (_productoCtrl.text.isEmpty) return;
    setState(() {
      _detalles.add({
        "producto": _productoCtrl.text,
        "cantidad": _cantidadCtrl.text.isEmpty ? "1" : _cantidadCtrl.text,
        "precio": _precioCtrl.text.isEmpty ? "0" : _precioCtrl.text,
        "conlleva": true,
      });
      _productoCtrl.clear();
      _cantidadCtrl.clear();
      _precioCtrl.clear();
    });
  }

  void _guardarPlanificacion() {
    if (_clienteSeleccionado == null || _clienteSeleccionado!.isEmpty) {
      AppSnackBar.error(context, "Debe seleccionar un cliente antes de guardar.");
      return;
    }

    AppSnackBar.success(context, "Planificación guardada correctamente.");
    Navigator.pop(context);
  }

 @override
Widget build(BuildContext context) {
  TimeOfDay? _horaSeleccionada;

  void _seleccionarHora() async {
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: nexaAzul,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (hora != null) {
      setState(() {
        _horaSeleccionada = hora;
      });
    }
  }

  return Scaffold(
    backgroundColor: Colors.grey.shade100,
    appBar: AppBar(
      backgroundColor: nexaAzul,
      title:
          const Text("Nueva planificación", style: TextStyle(color: Colors.white)),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
        onPressed: () => Navigator.pop(context),
      ),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
         // ======== FECHA Y HORA =========
        Row(
          children: [
            // Fecha seleccionada
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded,
                        color: nexaAzul, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        DateFormat('EEEE d MMMM', 'es_ES')
                            .format(widget.fechaSeleccionada)
                            .replaceFirstMapped(RegExp(r'^\w'),
                                (m) => m.group(0)!.toUpperCase()), // primera letra mayúscula
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Botón de hora (solo ícono reloj)
            SizedBox(
              width: 44,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: nexaAzul,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: EdgeInsets.zero,
                ),
                onPressed: _seleccionarHora,
                child: const Icon(Icons.access_time, color: Colors.white, size: 22),
              ),
            ),
          ],
        ),

        if (_horaSeleccionada != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              children: [
                const Icon(Icons.schedule, color: nexaAzul, size: 18),
                const SizedBox(width: 6),
                Text(
                  "Hora seleccionada: ${_horaSeleccionada!.format(context)}",
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 20),


          // CLIENTE (Combo con buscador)
          DropdownSearch<String>(
            items: _clientes,
            selectedItem: _clienteSeleccionado,
            popupProps: PopupProps.menu(
              showSearchBox: true,
              searchFieldProps: TextFieldProps(
                decoration: InputDecoration(
                  hintText: "Buscar cliente...",
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              constraints: const BoxConstraints(maxHeight: 300),
              menuProps: MenuProps(
                backgroundColor: Colors.white,
                elevation: 4,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            dropdownDecoratorProps: DropDownDecoratorProps(
              dropdownSearchDecoration: InputDecoration(
                labelText: "Seleccionar cliente",
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            onChanged: (value) {
              setState(() => _clienteSeleccionado = value);
            },
            dropdownBuilder: (context, selectedItem) {
              return Text(
                selectedItem ?? "Seleccionar cliente...",
                style: const TextStyle(fontWeight: FontWeight.w500),
              );
            },
          ),

          const SizedBox(height: 20),

          // ORDEN
          TextField(
            controller: _ordenCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: "Orden de planificación",
              hintText: "Ejemplo: 1, 2, 3...",
              prefixIcon: const Icon(Icons.sort),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),

          const SizedBox(height: 20),

          // EQUIPO
          _comboBox(
            label: "Asignar a equipo",
            value: _equipoSeleccionado,
            items: _equipos,
            onChanged: (v) => setState(() => _equipoSeleccionado = v),
          ),

          const SizedBox(height: 20),

          // TIPO DE SERVICIO
          _comboBox(
            label: "Tipo de servicio",
            value: _tipoServicio,
            items: _tiposServicio,
            onChanged: (v) => setState(() => _tipoServicio = v),
          ),

          if (_tipoServicio == "Despacho de Productos") ...[
            const SizedBox(height: 10),
            const Text("Tipo de despacho:",
                style: TextStyle(fontWeight: FontWeight.w600)),
            Row(
              children: [
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text("Retiro"),
                    value: "Retiro",
                    groupValue: _modoEntrega,
                    activeColor: nexaAzul,
                    onChanged: (v) => setState(() => _modoEntrega = v),
                  ),
                ),
                Expanded(
                  child: RadioListTile<String>(
                    title: const Text("Entrega"),
                    value: "Entrega",
                    groupValue: _modoEntrega,
                    activeColor: nexaAzul,
                    onChanged: (v) => setState(() => _modoEntrega = v),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 25),

          // DETALLES
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Detalle de productos",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.add_circle, color: nexaAzul, size: 28),
                onPressed: _agregarDetalle,
              ),
            ],
          ),
          _buildDetalleInputs(),
          const SizedBox(height: 12),
          _buildListaDetalles(),

          const SizedBox(height: 25),

          Center(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: nexaAzul,
                padding:
                    const EdgeInsets.symmetric(horizontal: 50, vertical: 14),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text("Guardar planificación",
                  style: TextStyle(color: Colors.white, fontSize: 16)),
              onPressed: _guardarPlanificacion,
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildDetalleInputs() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _productoCtrl,
                decoration: const InputDecoration(labelText: "Producto"),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _cantidadCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Cant."),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _precioCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Precio"),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildListaDetalles() {
    if (_detalles.isEmpty) {
      return const Text("No hay productos agregados.",
          style: TextStyle(color: Colors.black54));
    }
    return Column(
      children: _detalles.map((d) {
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          elevation: 2,
          child: ListTile(
            title: Text(d["producto"]),
            subtitle: Text("Cant: ${d["cantidad"]} · Precio: \$${d["precio"]}"),
            trailing: IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => setState(() => _detalles.remove(d)),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _comboBox({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: items
          .map((e) => DropdownMenuItem<String>(
                value: e,
                child: Text(e),
              ))
          .toList(),
      onChanged: onChanged,
    );
  }
}
