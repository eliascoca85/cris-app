import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../tema.dart';
import '../widgets/acceso.dart';
import '../widgets/comunes.dart';

/// Pide el enlace de recuperación por correo. La nueva contraseña se crea en la
/// página web que abre ese enlace; aquí solo se solicita.
class PantallaRecuperarPassword extends StatefulWidget {
  const PantallaRecuperarPassword({super.key, this.identificador = ''});

  /// Lo que ya se había escrito en el ingreso.
  final String identificador;

  @override
  State<PantallaRecuperarPassword> createState() => _PantallaRecuperarPasswordState();
}

class _PantallaRecuperarPasswordState extends State<PantallaRecuperarPassword> {
  late final _identificador = TextEditingController(text: widget.identificador);
  final _foco = FocusNode();
  bool _enviando = false;
  String? _error;
  String? _errorCampo;

  /// Respuesta del servidor: la misma exista o no la cuenta.
  String? _enviado;

  @override
  void dispose() {
    _identificador.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    if (_identificador.text.trim().isEmpty) {
      setState(() => _errorCampo = 'Ingrese su usuario o correo');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final mensaje = await context.read<Sesion>().solicitarRecuperacion(_identificador.text);
      if (mounted) setState(() => _enviado = mensaje);
    } catch (e) {
      if (mounted) setState(() => _error = textoError(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FondoAcceso(
      children: [
        Center(child: Medallon(activo: _enviando)),
        const SizedBox(height: 34),
        ...(_enviado == null ? _formulario() : _confirmacion(_enviado!)),
      ],
    );
  }

  List<Widget> _formulario() => [
    const TituloAcceso(
      'Recuperar contraseña',
      'Le enviaremos un enlace a su correo para crear una nueva.',
    ),
    const SizedBox(height: 34),
    if (_error != null) ...[
      Alerta(_error!),
      const SizedBox(height: 16),
    ],
    Pozo(
      foco: _foco,
      error: _errorCampo != null,
      child: TextField(
        controller: _identificador,
        focusNode: _foco,
        autofillHints: const [AutofillHints.username, AutofillHints.email],
        keyboardType: TextInputType.emailAddress,
        // Largo máximo de un correo, el mismo que acepta el servidor
        inputFormatters: [LengthLimitingTextInputFormatter(254)],
        style: estiloCampoAcceso,
        decoration: decoracionCampoAcceso('Usuario o correo', Icons.person_outline_rounded),
        onChanged: (_) => setState(() => _errorCampo = null),
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => _enviar(),
        autocorrect: false,
      ),
    ),
    if (_errorCampo != null) MensajeError(_errorCampo!),
    const SizedBox(height: 28),
    BotonAcceso(texto: 'Enviar enlace', textoEnviando: 'Enviando', enviando: _enviando, alPulsar: _enviar),
    const SizedBox(height: 14),
    EnlaceAcceso('Volver al ingreso', alPulsar: () => Navigator.of(context).pop()),
  ];

  List<Widget> _confirmacion(String mensaje) => [
    Semantics(liveRegion: true, child: TituloAcceso('Revise su correo', mensaje)),
    const SizedBox(height: 22),
    const Text(
      'El enlace vence en 15 minutos. Si no lo ve, revise la carpeta de spam.\n\n'
      'Si no le llega, pida al Administrador que restablezca su contraseña.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14.5, height: 1.45, color: Marca.tinta),
    ),
    const SizedBox(height: 32),
    BotonAcceso(
      texto: 'Volver al ingreso',
      textoEnviando: '',
      enviando: false,
      alPulsar: () => Navigator.of(context).pop(),
    ),
  ];
}
