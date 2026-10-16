import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../api/sesion.dart';
import '../tema.dart';

ClienteApi apiDe(BuildContext context) => context.read<Sesion>().api;
Usuario usuarioDe(BuildContext context) => context.read<Sesion>().usuario!;

String textoError(Object e) => e is ApiError ? e.texto : 'Ocurrió un error inesperado.';

void avisar(BuildContext context, String mensaje, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(mensaje),
      backgroundColor: error ? Marca.tomate : Marca.verde,
    ));
}

/// Ejecuta una operación de escritura con un indicador bloqueante y muestra el error si falla.
/// Devuelve null si falló.
Future<T?> ejecutar<T>(BuildContext context, Future<T> Function() accion, {String? exito}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
  );
  try {
    final r = await accion();
    nav.pop();
    if (exito != null && context.mounted) avisar(context, exito);
    return r;
  } catch (e) {
    nav.pop();
    if (context.mounted) avisar(context, textoError(e), error: true);
    return null;
  }
}

Future<bool> confirmar(BuildContext context, String titulo, String mensaje, {String si = 'Confirmar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
      ],
    ),
  );
  return r == true;
}

/// Carga datos de la API con estados de carga, error con reintento y "tirar para actualizar".
class VistaAsync<T> extends StatefulWidget {
  const VistaAsync({super.key, required this.cargar, required this.builder});

  final Future<T> Function() cargar;
  final Widget Function(BuildContext context, T datos, Future<void> Function() recargar) builder;

  @override
  State<VistaAsync<T>> createState() => VistaAsyncState<T>();
}

class VistaAsyncState<T> extends State<VistaAsync<T>> {
  T? _datos;
  Object? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    recargar();
  }

  Future<void> recargar() async {
    setState(() {
      _cargando = _datos == null;
      _error = null;
    });
    try {
      final d = await widget.cargar();
      if (mounted) setState(() => _datos = d);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_error != null && _datos == null) {
      return Mensaje(
        icono: Icons.cloud_off_outlined,
        texto: textoError(_error!),
        accion: OutlinedButton.icon(onPressed: recargar, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
      );
    }
    return RefreshIndicator(onRefresh: recargar, child: widget.builder(context, _datos as T, recargar));
  }
}

class Mensaje extends StatelessWidget {
  const Mensaje({super.key, required this.icono, required this.texto, this.accion});

  final IconData icono;
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icono, size: 48, color: Marca.tintaSuave.withValues(alpha: 0.6)),
                const SizedBox(height: 12),
                Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: Marca.tintaSuave, fontSize: 15)),
                if (accion != null) ...[const SizedBox(height: 16), accion!],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class Titulo extends StatelessWidget {
  const Titulo(this.texto, {super.key, this.accion});

  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(children: [
        Expanded(
          child: Text(
            texto.toUpperCase(),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Marca.tintaSuave),
          ),
        ),
        ?accion,
      ]),
    );
  }
}

/// Fila "etiqueta ........ valor".
class Dato extends StatelessWidget {
  const Dato(this.etiqueta, this.valor, {super.key, this.fuerte = false, this.color});

  final String etiqueta;
  final String valor;
  final bool fuerte;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(fontWeight: fuerte ? FontWeight.w700 : FontWeight.w500, fontSize: fuerte ? 16 : 14, color: color);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(etiqueta, style: const TextStyle(color: Marca.tintaSuave))),
        Text(valor, style: estilo),
      ]),
    );
  }
}

class Etiqueta extends StatelessWidget {
  const Etiqueta(this.texto, {super.key, this.color = Marca.verdeVivo});

  final String texto;
  final Color color;

  static Color deEstado(String e) => switch (e) {
        'COBRADA' || 'VALIDO' || 'VERIFICADO' || 'APROBADO' || 'ABIERTA' || 'LLENO' => Marca.verdeVivo,
        'PENDIENTE' || 'PARCIAL' || 'PENDIENTE_VERIFICACION' || 'EN_USO' => const Color(0xFFB7791F),
        'ANULADA' || 'ANULADO' || 'RECHAZADO' || 'RETIRADA' => Marca.tomate,
        _ => Marca.tintaSuave,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(texto, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// Selector de cantidad entera: − [n] +, con límite opcional.
class Contador extends StatefulWidget {
  const Contador({super.key, required this.valor, required this.onChanged, this.max, this.min = 0});

  final int valor;
  final int min;
  final int? max;
  final ValueChanged<int> onChanged;

  @override
  State<Contador> createState() => _ContadorState();
}

class _ContadorState extends State<Contador> {
  late final _ctrl = TextEditingController(text: '${widget.valor}');

  @override
  void didUpdateWidget(Contador old) {
    super.didUpdateWidget(old);
    if (int.tryParse(_ctrl.text) != widget.valor) _ctrl.text = '${widget.valor}';
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _poner(int v) {
    final max = widget.max;
    final n = v.clamp(widget.min, max ?? 1 << 30);
    widget.onChanged(n);
  }

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton.outlined(
        onPressed: widget.valor > widget.min ? () => _poner(widget.valor - 1) : null,
        icon: const Icon(Icons.remove),
        visualDensity: VisualDensity.compact,
      ),
      SizedBox(
        width: 56,
        child: TextField(
          controller: _ctrl,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 10)),
          onChanged: (t) => _poner(int.tryParse(t) ?? 0),
        ),
      ),
      IconButton.outlined(
        onPressed: widget.max == null || widget.valor < widget.max! ? () => _poner(widget.valor + 1) : null,
        icon: const Icon(Icons.add),
        visualDensity: VisualDensity.compact,
      ),
    ]);
  }
}

/// Tarjeta con relleno estándar.
class Bloque extends StatelessWidget {
  const Bloque({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Botón principal fijo al pie de un formulario.
class BarraAccion extends StatelessWidget {
  const BarraAccion({super.key, required this.texto, required this.onPressed, this.icono, this.extra});

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Marca.verde.withValues(alpha: 0.08)))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (extra != null) ...[extra!, const SizedBox(height: 8)],
          FilledButton.icon(onPressed: onPressed, icon: Icon(icono ?? Icons.check), label: Text(texto)),
        ]),
      ),
    );
  }
}
