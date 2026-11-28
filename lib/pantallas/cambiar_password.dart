import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../widgets/comunes.dart';

/// Cambio de contraseña. Si es [obligatorio] (contraseña temporal), la API no permite nada más hasta cambiarla.
class PantallaCambiarPassword extends StatefulWidget {
  const PantallaCambiarPassword({super.key, this.obligatorio = false});

  final bool obligatorio;

  @override
  State<PantallaCambiarPassword> createState() => _PantallaCambiarPasswordState();
}

class _PantallaCambiarPasswordState extends State<PantallaCambiarPassword> {
  final _form = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _repetir = TextEditingController();

  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _repetir.dispose();
    super.dispose();
  }

  /// Mismas reglas que el servidor (passwordSegura).
  String? _validarNueva(String? v) {
    final t = v ?? '';
    if (t.length < 8) return 'Al menos 8 caracteres';
    if (!RegExp(r'[A-Za-z]').hasMatch(t)) return 'Al menos una letra';
    if (!RegExp(r'\d').hasMatch(t)) return 'Al menos un número';
    if (t == _actual.text) return 'Debe ser distinta de la actual';
    return null;
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final sesion = context.read<Sesion>();
    final ok = await ejecutar(context, () async {
      await sesion.cambiarPassword(_actual.text, _nueva.text);
      return true;
    }, exito: 'Contraseña actualizada');
    if (ok == true && mounted && !widget.obligatorio) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cambiar contraseña'),
        automaticallyImplyLeading: !widget.obligatorio,
        actions: [
          if (widget.obligatorio)
            TextButton(
              onPressed: () => context.read<Sesion>().cerrar(),
              child: const Text('Salir'),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (widget.obligatorio)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text(
                        'Su contraseña es temporal. Elija una nueva para continuar.',
                        style: TextStyle(fontSize: 15),
                      ),
                    ),
                  TextFormField(
                    controller: _actual,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Contraseña actual'),
                    validator: (v) => (v ?? '').isEmpty ? 'Ingrese la contraseña actual' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nueva,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Nueva contraseña',
                      helperText: 'Mínimo 8 caracteres, con letras y números',
                    ),
                    validator: _validarNueva,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _repetir,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Repetir nueva contraseña'),
                    validator: (v) => v != _nueva.text ? 'No coincide' : null,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _guardar, child: const Text('Guardar')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
