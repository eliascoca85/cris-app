import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../config.dart';
import '../tema.dart';
import '../widgets/comunes.dart';

/// Suelo del neomorfismo: blanco verdoso claro con viñeta radial sutil.
const _sueloBorde = Marca.fondo;
const _sueloCentro = Color(0xFFFDFEFB);
const _relleno = Marca.fondo;

/// Advertencias legibles sobre suelo claro (el oro puro no contrasta en texto).
const _ambar = Marca.ambar;

/// Rojo de texto con contraste ≥4.5:1 sobre el pozo tintado.
const _tomateTexto = Color(0xFFB02A1C);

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

  @override
  Widget build(BuildContext context) {
    final aviso = context.watch<Sesion>().aviso;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.35),
              radius: 1.3,
              colors: [_sueloCentro, _sueloBorde],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 40, 28, 44),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: _Medallon(activo: _enviando)),
                      const SizedBox(height: 34),
                      const Text(
                        'Bienvenido',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: Marca.tinta,
                          letterSpacing: -0.6,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Ventas, reparto y almacén',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          letterSpacing: 0.2,
                          color: Marca.tintaSuave,
                        ),
                      ),
                      const SizedBox(height: 42),
                      if (!apiConfigurada) ...[
                        _Alerta(
                          'Falta configurar el servidor. Compile con --dart-define=API_URL=https://…',
                          tono: _ambar,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if ((_error ?? aviso) != null) ...[
                        _Alerta(_error ?? aviso!),
                        const SizedBox(height: 16),
                      ],
                      Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Pozo(
                              foco: _focoUsuario,
                              error: _errorUsuario != null,
                              child: TextFormField(
                                controller: _usuario,
                                focusNode: _focoUsuario,
                                autofillHints: const [AutofillHints.username],
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Marca.tinta,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Usuario',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                  prefixIconColor: Marca.tintaSuave,
                                  labelStyle: TextStyle(color: Marca.tintaSuave, fontSize: 15),
                                  floatingLabelStyle: TextStyle(
                                    color: Marca.verdeVivo,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.symmetric(vertical: 18),
                                ),
                                onChanged: (_) => setState(() => _errorUsuario = null),
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) => _focoClave.requestFocus(),
                                autocorrect: false,
                              ),
                            ),
                            if (_errorUsuario != null) ...[
                              _MensajeError(_errorUsuario!),
                              const SizedBox(height: 6),
                            ],
                            const SizedBox(height: 18),
                            _Pozo(
                              foco: _focoClave,
                              error: _errorClave != null,
                              child: TextFormField(
                                controller: _password,
                                focusNode: _focoClave,
                                autofillHints: const [AutofillHints.password],
                                obscureText: !_ver,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Marca.tinta,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Contraseña',
                                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                                  prefixIconColor: Marca.tintaSuave,
                                  labelStyle: const TextStyle(
                                    color: Marca.tintaSuave,
                                    fontSize: 15,
                                  ),
                                  floatingLabelStyle: const TextStyle(
                                    color: Marca.verdeVivo,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _ver
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                    ),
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
                        _MensajeError(_errorClave!),
                        const SizedBox(height: 6),
                      ],
                      const SizedBox(height: 36),
                      _BotonIngresar(enviando: _enviando, onIngresar: _ingresar),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Medallón extruido con el logo. Mientras se envían credenciales, un arco de
/// oro gira a su alrededor: el único movimiento de la pantalla, y significa progreso.
class _Medallon extends StatefulWidget {
  const _Medallon({required this.activo});

  final bool activo;

  @override
  State<_Medallon> createState() => _MedallonState();
}

class _MedallonState extends State<_Medallon> with SingleTickerProviderStateMixin {
  late final _girar = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _actualizarGiro();
  }

  @override
  void didUpdateWidget(_Medallon old) {
    super.didUpdateWidget(old);
    _actualizarGiro();
  }

  void _actualizarGiro() {
    if (widget.activo && !MediaQuery.disableAnimationsOf(context)) {
      _girar.repeat();
    } else {
      _girar
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _girar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 150,
      child: AnimatedBuilder(
        animation: _girar,
        builder: (context, child) => CustomPaint(
          painter: widget.activo ? _PintorArco(_girar.value * 2 * math.pi) : null,
          child: child,
        ),
        child: RepaintBoundary(
          child: Container(
            margin: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _relleno,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Marca.tinta.withValues(alpha: 0.10),
                  offset: const Offset(8, 8),
                  blurRadius: 24,
                ),
                const BoxShadow(color: Colors.white, offset: Offset(-8, -8), blurRadius: 24),
              ],
            ),
            padding: const EdgeInsets.all(22),
            child: ClipOval(
              clipBehavior: Clip.antiAlias,
              child: SizedBox.fromSize(
                size: const Size(106, 106),
                child: Image.asset('assets/logo.webp', fit: BoxFit.cover, semanticLabel: 'CRISOY'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Arco de oro redondeado que orbita el borde del medallón.
class _PintorArco extends CustomPainter {
  const _PintorArco(this.angulo);

  final double angulo;

  @override
  void paint(Canvas canvas, Size size) {
    final pico = Paint()
      ..color = Marca.oro
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - 2.5),
      angulo,
      1.9,
      false,
      pico,
    );
  }

  @override
  bool shouldRepaint(_PintorArco old) => old.angulo != angulo;
}

/// Contenedor neomórfico elevado ("pozo"): el contenido nunca se pinta encima;
/// la profundidad viene de doble sombra fuera del contenido. El contorno
/// verde de foco mantiene el contraste sin añadir brillo decorativo.
class _Pozo extends StatelessWidget {
  const _Pozo({required this.foco, required this.child, this.error = false});

  final FocusNode foco;
  final Widget child;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: foco,
      builder: (context, _) {
        final tieneFoco = foco.hasFocus;
        return AnimatedContainer(
          duration: duracionUI(context),
          curve: Curves.easeOutCubic,
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: _relleno,
            border: Border.all(
              color: tieneFoco
                  ? Marca.verdeVivo
                  : error
                  ? Marca.tomate.withValues(alpha: 0.7)
                  : Colors.transparent,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Marca.tinta.withValues(alpha: 0.08),
                offset: const Offset(4, 4),
                blurRadius: 14,
              ),
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.9),
                offset: const Offset(-4, -4),
                blurRadius: 14,
              ),
            ],
          ),
          child: child,
        );
      },
    );
  }
}

/// Botón verde profundo que se hunde al pulsar: la sombra se recoge y la
/// superficie se apaga un instante, como piedra presionada.
class _BotonIngresar extends StatefulWidget {
  const _BotonIngresar({required this.enviando, required this.onIngresar});

  final bool enviando;
  final VoidCallback onIngresar;

  @override
  State<_BotonIngresar> createState() => _BotonIngresarState();
}

class _BotonIngresarState extends State<_BotonIngresar> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final hundido = _presionado || widget.enviando;
    return Listener(
      onPointerDown: widget.enviando ? null : (_) => setState(() => _presionado = true),
      onPointerUp: (_) => setState(() => _presionado = false),
      onPointerCancel: (_) => setState(() => _presionado = false),
      child: AnimatedScale(
        scale: hundido && !MediaQuery.disableAnimationsOf(context) ? 0.985 : 1,
        duration: duracionUI(context, 140),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: duracionUI(context, 180),
          curve: Curves.easeOutCubic,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hundido
                  ? const [Marca.verde, Marca.verde]
                  : const [Marca.verdeVivo, Marca.verde],
            ),
            boxShadow: [
              BoxShadow(
                color: Marca.verde.withValues(alpha: hundido ? 0.16 : 0.32),
                offset: Offset(0, hundido ? 3 : 10),
                blurRadius: hundido ? 10 : 22,
                spreadRadius: -4,
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: widget.enviando ? null : widget.onIngresar,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: duracionUI(context, 180),
                      style: TextStyle(
                        fontFamily: Theme.of(context).textTheme.labelLarge?.fontFamily,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: Marca.crema.withValues(alpha: widget.enviando ? 0.6 : 1),
                      ),
                      child: AnimatedSwitcher(
                        duration: duracionUI(context, 180),
                        child: widget.enviando
                            ? const SizedBox(
                                key: ValueKey('enviando'),
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Marca.oro,
                                  semanticsLabel: 'Ingresando',
                                ),
                              )
                            : const Text('Ingresar', key: ValueKey('ingresar')),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mensaje de error debajo del campo (fuera del widget de entrada).
class _MensajeError extends StatelessWidget {
  const _MensajeError(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: Marca.tomate, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                color: _tomateTexto,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Alerta como tarjeta tintada: tomate para errores, ámbar para advertencias.
class _Alerta extends StatelessWidget {
  const _Alerta(this.texto, {this.tono = Marca.tomate});

  final String texto;
  final Color tono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: tono.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            tono == Marca.tomate ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: tono,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: tono == Marca.tomate ? _tomateTexto : Marca.tinta,
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
