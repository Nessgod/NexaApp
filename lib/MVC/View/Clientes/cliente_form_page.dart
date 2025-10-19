import 'package:flutter/material.dart';
import 'package:nexa/MVC/Controller/cliente_controller.dart';
import 'package:nexa/MVC/Models/cliente.dart';
import 'package:nexa/Widgets/ui_snackbar.dart';

class ClienteFormPage extends StatefulWidget {
  final Cliente? cliente;
  const ClienteFormPage({super.key, this.cliente});

  @override
  State<ClienteFormPage> createState() => _ClienteFormPageState();
}

class _ClienteFormPageState extends State<ClienteFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _dirCtrl = TextEditingController();
  final _numCtrl = TextEditingController();
  final _cobroCtrl = TextEditingController();
  DateTime? _fechaPago;
  bool _saving = false;

  final _controller = ClienteController();

  @override
  void initState() {
    super.initState();
    final c = widget.cliente;
    if (c != null) {
      _nombreCtrl.text = c.aclNombre ?? '';
      _dirCtrl.text = c.aclDireccion ?? '';
      _numCtrl.text = c.aclDireccionNumero ?? '';
      _cobroCtrl.text = c.aclCobro ?? '';
      if (c.aclFechaPago != null && c.aclFechaPago!.isNotEmpty) {
        _fechaPago = DateTime.tryParse(c.aclFechaPago!);
      }
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _dirCtrl.dispose();
    _numCtrl.dispose();
    _cobroCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final c = Cliente(
        id: widget.cliente?.id,
        aclId: widget.cliente?.aclId,
        aclNombre: _nombreCtrl.text.trim(),
        aclDireccion: _dirCtrl.text.trim(),
        aclDireccionNumero: _numCtrl.text.trim(),
        aclCobro: _cobroCtrl.text.trim(),
        aclFechaPago: _fechaPago?.toIso8601String(),
      );
      await _controller.guardarCliente(c);
      if (!mounted) return;
      AppSnackBar.success(context, 'Cliente guardado localmente');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.error(context, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.cliente == null ? 'Nuevo cliente' : 'Editar cliente')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nombreCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _dirCtrl,
                decoration: const InputDecoration(labelText: 'Dirección'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _numCtrl,
                decoration: const InputDecoration(labelText: 'Número'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _cobroCtrl,
                decoration: const InputDecoration(labelText: 'Cobro'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Fecha de pago'),
                      child: Text(_fechaPago == null
                          ? 'No definida'
                          : '${_fechaPago!.day.toString().padLeft(2, '0')}/${_fechaPago!.month.toString().padLeft(2, '0')}/${_fechaPago!.year}'),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.calendar_today),
                    onPressed: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        firstDate: DateTime(now.year - 5),
                        lastDate: DateTime(now.year + 5),
                        initialDate: _fechaPago ?? now,
                      );
                      if (picked != null) setState(() => _fechaPago = picked);
                    },
                  )
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(_saving ? 'Guardando...' : 'Guardar'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}