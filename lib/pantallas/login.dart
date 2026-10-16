import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../config.dart';
import '../tema.dart';
import '../widgets/comunes.dart';

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _form = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _password = TextEditingController();
  bool _ver = false;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _usuario.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await context.read<Sesion>().ingresar(_usuario.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = textoError(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aviso = context.watch<Sesion>().aviso;
    return Scaffold(
      backgroundColor: Marca.verde,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Image.asset('assets/logo.webp', height: 96)),
                const SizedBox(height: 12),
                const Text(
                  'Ventas, reparto y almacén',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Marca.crema, fontSize: 16),
                ),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _form,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const Text('Ingresar', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Marca.tinta)),
                        const SizedBox(height: 16),
                        if (!apiConfigurada) ...[
                          const _Alerta('Falta configurar el servidor. Compile con --dart-define=API_URL=https://…'),
                          const SizedBox(height: 12),
                        ],
                        if ((_error ?? aviso) != null) ...[
                          _Alerta(_error ?? aviso!),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _usuario,
                          decoration: const InputDecoration(labelText: 'Usuario', prefixIcon: Icon(Icons.person_outline)),
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Ingrese su usuario' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          obscureText: !_ver,
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_ver ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              onPressed: () => setState(() => _ver = !_ver),
                            ),
                          ),
                          onFieldSubmitted: (_) => _ingresar(),
                          validator: (v) => (v ?? '').isEmpty ? 'Ingrese su contraseña' : null,
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _enviando ? null : _ingresar,
                          child: _enviando
                              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                              : const Text('Ingresar'),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Alerta extends StatelessWidget {
  const _Alerta(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Marca.tomate.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
      child: Text(texto, style: const TextStyle(color: Marca.tomate)),
    );
  }
}
