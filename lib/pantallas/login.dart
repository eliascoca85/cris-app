import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../config.dart';
import '../tema.dart';
import '../widgets/acceso.dart';
import '../widgets/comunes.dart';
import 'recuperar_password.dart';

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _form = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _password = TextEditingController();
  final _focoUsuario = FocusNode();
  final _focoClave = FocusNode();
  bool _ver = false;
  bool _enviando = false;
  String? _error;
  String? _errorUsuario;
  String? _errorClave;

  @override
  void dispose() {
    _usuario.dispose();
    _password.dispose();
    _focoUsuario.dispose();
    _focoClave.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    _errorUsuario = _usuario.text.trim().isEmpty ? 'Ingrese su usuario' : null;
    _errorClave = _password.text.isEmpty ? 'Ingrese su contraseña' : null;
    if (_errorUsuario != null || _errorClave != null) {
      setState(() {});
      return;
    }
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

  void _recuperar() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PantallaRecuperarPassword(identificador: _usuario.text.trim())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aviso = context.watch<Sesion>().aviso;
    return FondoAcceso(
      children: [
        Center(child: Medallon(activo: _enviando)),
        const SizedBox(height: 34),
        const TituloAcceso('Bienvenido', 'Ventas, reparto y almacén'),
        const SizedBox(height: 42),
        if (!apiConfigurada) ...[
          // Ámbar: el oro puro no contrasta en texto sobre suelo claro
          const Alerta(
            'Falta configurar el servidor. Compile con --dart-define=API_URL=https://…',
            tono: Marca.ambar,
          ),
          const SizedBox(height: 16),
        ],
        if ((_error ?? aviso) != null) ...[
          Alerta(_error ?? aviso!),
          const SizedBox(height: 16),
        ],
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Pozo(
                foco: _focoUsuario,
                error: _errorUsuario != null,
                child: TextFormField(
                  controller: _usuario,
                  focusNode: _focoUsuario,
                  autofillHints: const [AutofillHints.username],
                  style: estiloCampoAcceso,
                  decoration: decoracionCampoAcceso('Usuario', Icons.person_outline_rounded),
                  onChanged: (_) => setState(() => _errorUsuario = null),
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _focoClave.requestFocus(),
                  autocorrect: false,
                ),
              ),
              if (_errorUsuario != null) ...[
                MensajeError(_errorUsuario!),
                const SizedBox(height: 6),
              ],
              const SizedBox(height: 18),
              Pozo(
                foco: _focoClave,
                error: _errorClave != null,
                child: TextFormField(
                  controller: _password,
                  focusNode: _focoClave,
                  autofillHints: const [AutofillHints.password],
                  obscureText: !_ver,
                  style: estiloCampoAcceso,
                  decoration: decoracionCampoAcceso(
                    'Contraseña',
                    Icons.lock_outline_rounded,
                    accion: IconButton(
                      icon: Icon(_ver ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      color: Marca.tintaSuave,
                      tooltip: _ver ? 'Ocultar contraseña' : 'Mostrar contraseña',
                      onPressed: () => setState(() => _ver = !_ver),
                    ),
                  ),
                  onChanged: (_) => setState(() => _errorClave = null),
                  onFieldSubmitted: (_) => _ingresar(),
                ),
              ),
            ],
          ),
        ),
        if (_errorClave != null) ...[
          MensajeError(_errorClave!),
          const SizedBox(height: 6),
        ],
        const SizedBox(height: 36),
        BotonAcceso(texto: 'Ingresar', textoEnviando: 'Ingresando', enviando: _enviando, alPulsar: _ingresar),
        const SizedBox(height: 14),
        EnlaceAcceso('¿Olvidó su contraseña?', alPulsar: _enviando ? null : _recuperar),
      ],
    );
  }
}
