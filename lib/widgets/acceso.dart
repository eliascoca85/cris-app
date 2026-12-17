import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema.dart';

/// Piezas de las pantallas sin sesión (ingreso y recuperación de contraseña).

/// Suelo del neomorfismo: blanco verdoso claro con viñeta radial sutil.
const _sueloBorde = Marca.fondo;
const _sueloCentro = Color(0xFFFDFEFB);
const _relleno = Marca.fondo;

/// Rojo de texto con contraste ≥4.5:1 sobre el pozo tintado.
const _tomateTexto = Color(0xFFB02A1C);

/// Columna centrada sobre el suelo claro, con desplazamiento si no cabe.
class FondoAcceso extends StatelessWidget {
  const FondoAcceso({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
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
                    children: children,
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

/// Título y bajada de la pantalla.
class TituloAcceso extends StatelessWidget {
  const TituloAcceso(this.titulo, this.detalle, {super.key});

  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: Marca.tinta,
            letterSpacing: -0.6,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          detalle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14.5,
            letterSpacing: 0.2,
            color: Marca.tintaSuave,
          ),
        ),
      ],
    );
  }
}

/// Texto que se escribe dentro de un [Pozo].
const estiloCampoAcceso = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w500,
  color: Marca.tinta,
);

/// El [Pozo] ya dibuja el contorno: el campo va sin bordes ni relleno.
InputDecoration decoracionCampoAcceso(String etiqueta, IconData icono, {Widget? accion}) => InputDecoration(
  labelText: etiqueta,
  prefixIcon: Icon(icono),
  prefixIconColor: Marca.tintaSuave,
  labelStyle: const TextStyle(color: Marca.tintaSuave, fontSize: 15),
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
  suffixIcon: accion,
);

/// Acción secundaria bajo el botón principal, sin competir con su verde.
class EnlaceAcceso extends StatelessWidget {
  const EnlaceAcceso(this.texto, {super.key, required this.alPulsar});

  final String texto;
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: alPulsar,
        style: TextButton.styleFrom(foregroundColor: Marca.tinta, minimumSize: const Size(48, 48)),
        child: Text(texto, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Medallón extruido con el logo. Mientras se envían credenciales, un arco de
/// oro gira a su alrededor: el único movimiento de la pantalla, y significa progreso.
class Medallon extends StatefulWidget {
  const Medallon({super.key, required this.activo});

  final bool activo;

  @override
  State<Medallon> createState() => _EstadoMedallon();
}

class _EstadoMedallon extends State<Medallon> with SingleTickerProviderStateMixin {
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
  void didUpdateWidget(Medallon old) {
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
class Pozo extends StatelessWidget {
  const Pozo({super.key, required this.foco, required this.child, this.error = false});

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
class BotonAcceso extends StatefulWidget {
  const BotonAcceso({super.key, required this.texto, required this.textoEnviando, required this.enviando, required this.alPulsar});

  final String texto;

  /// Lo que anuncia el lector de pantalla mientras gira el progreso.
  final String textoEnviando;
  final bool enviando;
  final VoidCallback alPulsar;

  @override
  State<BotonAcceso> createState() => _EstadoBoton();
}

class _EstadoBoton extends State<BotonAcceso> {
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
              onTap: widget.enviando ? null : widget.alPulsar,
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
                            ? SizedBox(
                                key: const ValueKey('enviando'),
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Marca.oro,
                                  semanticsLabel: widget.textoEnviando,
                                ),
                              )
                            : Text(widget.texto, key: const ValueKey('texto')),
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
class MensajeError extends StatelessWidget {
  const MensajeError(this.texto, {super.key});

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
class Alerta extends StatelessWidget {
  const Alerta(this.texto, {super.key, this.tono = Marca.tomate});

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
