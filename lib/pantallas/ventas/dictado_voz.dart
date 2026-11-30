import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

/// Datos interpretados por Gemini a partir del dictado por voz.
class ResultadoVoz {
  ResultadoVoz({
    required this.transcripcion,
    this.clienteDicho,
    this.cliente,
    this.sugerencias = const [],
    this.items = const [],
    required this.total,
    required this.cobro,
    this.observacion,
    this.noEntendido = const [],
    this.avisos = const [],
  });

  factory ResultadoVoz.deMapa(Map<String, dynamic> m) {
    final cobroMap = (m['cobro'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ResultadoVoz(
      transcripcion: '${m['transcripcion'] ?? ''}',
      clienteDicho: m['clienteDicho'] as String?,
      cliente: (m['cliente'] as Map?)?.cast<String, dynamic>(),
      sugerencias: ((m['sugerencias'] as List?) ?? const [])
          .cast<Map<dynamic, dynamic>>()
          .map((e) => e.cast<String, dynamic>())
          .toList(),
      items: ((m['items'] as List?) ?? const [])
          .cast<Map<dynamic, dynamic>>()
          .map((e) => ItemVoz.deMapa(e.cast<String, dynamic>()))
          .toList(),
      total: aNum(m['total']),
      cobro: CobroVoz.deMapa(cobroMap),
      observacion: m['observacion'] as String?,
      noEntendido: ((m['noEntendido'] as List?) ?? const []).map((e) => '$e').toList(),
      avisos: ((m['avisos'] as List?) ?? const []).map((e) => '$e').toList(),
    );
  }

  final String transcripcion;
  final String? clienteDicho;
  Map<String, dynamic>? cliente;
  final List<Map<String, dynamic>> sugerencias;
  final List<ItemVoz> items;
  final double total;
  final CobroVoz cobro;
  final String? observacion;
  final List<String> noEntendido;
  final List<String> avisos;
}

class ItemVoz {
  ItemVoz({
    required this.productoId,
    required this.producto,
    required this.paquetes,
    required this.disponible,
    this.precio,
  });

  factory ItemVoz.deMapa(Map<String, dynamic> m) => ItemVoz(
        productoId: '${m['productoId']}',
        producto: '${m['producto']}',
        paquetes: aInt(m['paquetes']),
        disponible: aInt(m['disponible']),
        precio: m['precio'] != null ? aNum(m['precio']) : null,
      );

  final String productoId;
  final String producto;
  final int paquetes;
  final int disponible;
  final double? precio;
}

class CobroVoz {
  CobroVoz({
    required this.cobrar,
    required this.metodo,
    required this.monto,
    this.titular,
  });

  factory CobroVoz.deMapa(Map<String, dynamic> m) => CobroVoz(
        cobrar: m['cobrar'] as bool?,
        metodo: '${m['metodo'] ?? 'EFECTIVO'}' == 'QR' ? 'QR' : 'EFECTIVO',
        monto: aNum(m['monto']),
        titular: m['titular'] as String?,
      );

  final bool? cobrar;
  final String metodo;
  final double monto;
  final String? titular;
}

/// Hoja modal para dictar la venta por voz utilizando Gemini AI.
class HojaDictadoVoz extends StatefulWidget {
  const HojaDictadoVoz({super.key, required this.jornadaId});

  final String jornadaId;

  /// Abre el asistente por voz y devuelve el borrador interpretado si el usuario lo acepta.
  static Future<ResultadoVoz?> mostrar(BuildContext context, {required String jornadaId}) {
    return showModalBottomSheet<ResultadoVoz>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Marca.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => HojaDictadoVoz(jornadaId: jornadaId),
    );
  }

  @override
  State<HojaDictadoVoz> createState() => _HojaDictadoVozState();
}

enum _Paso { listoParaGrabar, grabando, procesando, borrador, textoAlternativo }

class _HojaDictadoVozState extends State<HojaDictadoVoz> with SingleTickerProviderStateMixin {
  final _recorder = AudioRecorder();
  final _textoCtrl = TextEditingController();

  _Paso _paso = _Paso.listoParaGrabar;
  String? _archivoAudio;
  int _segundos = 0;
  Timer? _timerGrabacion;
  double _amplitud = 0.0;
  StreamSubscription<Amplitude>? _subAmplitud;

  ResultadoVoz? _resultado;
  String? _error;

  late final AnimationController _animPulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _timerGrabacion?.cancel();
    _subAmplitud?.cancel();
    _animPulso.dispose();
    _textoCtrl.dispose();
    _recorder.dispose();
    if (_archivoAudio != null) {
      File(_archivoAudio!).delete().ignore();
    }
    super.dispose();
  }

  Future<void> _iniciarGrabacion() async {
    setState(() {
      _error = null;
    });
    try {
      final tienePermiso = await _recorder.hasPermission();
      if (!tienePermiso) {
        setState(() {
          _error = 'Se requiere permiso de micrófono para dictar por voz.';
        });
        return;
      }

      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/dictado_${DateTime.now().millisecondsSinceEpoch}.wav';
      _archivoAudio = path;

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
        path: path,
      );

      _segundos = 0;
      _timerGrabacion?.cancel();
      _timerGrabacion = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() {
          _segundos = t.tick;
        });
        // Límite preventivo de 60 segundos
        if (_segundos >= 60) {
          _detenerGrabacionYProcesar();
        }
      });

      _subAmplitud?.cancel();
      _subAmplitud = _recorder.onAmplitudeChanged(const Duration(milliseconds: 120)).listen((amp) {
        if (!mounted) return;
        // amp.current oscila generalmente entre -60dB y 0dB
        final normalizado = ((amp.current + 50) / 50).clamp(0.0, 1.0);
        setState(() => _amplitud = normalizado);
      });

      setState(() => _paso = _Paso.grabando);
    } catch (e) {
      setState(() {
        _error = 'No se pudo iniciar el micrófono: $e';
        _paso = _Paso.listoParaGrabar;
      });
    }
  }

  Future<void> _detenerGrabacionYProcesar() async {
    _timerGrabacion?.cancel();
    _subAmplitud?.cancel();
    setState(() => _paso = _Paso.procesando);

    try {
      final path = await _recorder.stop();
      final archivo = File(path ?? _archivoAudio ?? '');
      if (!await archivo.exists()) {
        throw 'No se generó el archivo de audio';
      }

      final bytes = await archivo.readAsBytes();
      // El audio ya está en memoria: no se acumulan grabaciones en el teléfono
      archivo.delete().ignore();
      _archivoAudio = null;
      if (bytes.length < 500) {
        throw 'Audio muy corto o vacío. Intente hablar más cerca del micrófono.';
      }

      final base64Audio = base64Encode(bytes);
      await _enviarAInterpretacion(audio: base64Audio);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = textoError(e);
          _paso = _Paso.listoParaGrabar;
        });
      }
    }
  }

  Future<void> _cancelarGrabacion() async {
    _timerGrabacion?.cancel();
    _subAmplitud?.cancel();
    await _recorder.cancel();
    if (_archivoAudio != null) {
      File(_archivoAudio!).delete().ignore();
      _archivoAudio = null;
    }
    setState(() {
      _paso = _Paso.listoParaGrabar;
      _segundos = 0;
      _amplitud = 0.0;
    });
  }

  Future<void> _enviarTextoDirecto() async {
    final t = _textoCtrl.text.trim();
    if (t.length < 3) {
      avisar(context, 'Escriba lo que desea registrar', error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _paso = _Paso.procesando;
    });
    await _enviarAInterpretacion(texto: t);
  }

  Future<void> _enviarAInterpretacion({String? audio, String? texto}) async {
    try {
      final r = await apiDe(context).post(
        '/ventas/voz',
        {
          'jornadaId': widget.jornadaId,
          'audio': ?audio,
          if (audio != null) 'formato': 'audio/wav',
          'texto': ?texto,
        },
        // El servidor prueba varios modelos hasta 50 s (ruta de 60 s): esperar menos dejaba la venta
        // interpretándose en el servidor mientras la app ya mostraba error
        const Duration(seconds: 60),
      ) as Map<String, dynamic>;

      if (!mounted) return;
      final resultado = ResultadoVoz.deMapa(r);

      if (resultado.items.isEmpty) {
        setState(() {
          _error = resultado.noEntendido.isNotEmpty
              ? 'No se identificaron productos del vehículo: ${resultado.noEntendido.join(", ")}'
              : 'La IA no detectó productos en el dictado. Intente de nuevo indicando cantidades y producto.';
          _paso = _Paso.listoParaGrabar;
        });
        return;
      }

      setState(() {
        _resultado = resultado;
        _paso = _Paso.borrador;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = textoError(e);
          _paso = _Paso.listoParaGrabar;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _encabezado(),
              const SizedBox(height: 12),
              if (_error != null) _mensajeError(),
              switch (_paso) {
                _Paso.listoParaGrabar => _vistaListo(),
                _Paso.grabando => _vistaGrabando(),
                _Paso.procesando => _vistaProcesando(),
                _Paso.borrador => _vistaBorrador(),
                _Paso.textoAlternativo => _vistaTextoAlternativo(),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _encabezado() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Marca.verdeSuave,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.auto_awesome, color: Marca.verde, size: 20),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Venta rápida con IA (Voz)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              Text(
                'Gemini reconoce productos, cliente y cobro',
                style: TextStyle(fontSize: 12, color: Marca.tintaSuave),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Cerrar',
        ),
      ],
    );
  }

  Widget _mensajeError() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Marca.tomate.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Marca.tomate.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Marca.tomate, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _error!,
                style: const TextStyle(color: Marca.tomate, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vistaListo() {
    return Column(
      children: [
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Marca.fondo,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Marca.borde),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ejemplo de lo que puede dictar:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Marca.verde),
              ),
              SizedBox(height: 4),
              Text(
                '«Tres aceites de litro y dos de cinco para Doña Rosa, cobrado en efectivo.»',
                style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Marca.tinta),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: GestureDetector(
            onTap: _iniciarGrabacion,
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Marca.verde,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Marca.verde.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(Icons.mic, color: Colors.white, size: 44),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Toque el micrófono para empezar a hablar',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () => setState(() => _paso = _Paso.textoAlternativo),
          icon: const Icon(Icons.keyboard_outlined, size: 18),
          label: const Text('O escribir dictado a mano'),
        ),
      ],
    );
  }

  Widget _vistaGrabando() {
    final minutos = (_segundos ~/ 60).toString().padLeft(2, '0');
    final segs = (_segundos % 60).toString().padLeft(2, '0');

    return Column(
      children: [
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: _animPulso,
          builder: (context, child) {
            final escala = 1.0 + (_amplitud * 0.35) + (_animPulso.value * 0.08);
            return Transform.scale(
              scale: escala,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Marca.tomate.withValues(alpha: 0.15 + (_amplitud * 0.2)),
                  border: Border.all(color: Marca.tomate, width: 2),
                ),
                child: Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: Marca.tomate,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.mic, color: Colors.white, size: 36),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(color: Marca.tomate, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              'Grabando… $minutos:$segs',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: Marca.tomate),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Hable claro mencionando cantidades, productos y cliente.',
          style: TextStyle(fontSize: 13, color: Marca.tintaSuave),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _cancelarGrabacion,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _detenerGrabacionYProcesar,
                style: FilledButton.styleFrom(backgroundColor: Marca.verde),
                icon: const Icon(Icons.stop),
                label: const Text('Listo'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _vistaProcesando() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(strokeWidth: 3, color: Marca.verde),
          ),
          SizedBox(height: 20),
          Text(
            'Gemini está interpretando la venta…',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 6),
          Text(
            'Verificando productos disponibles y buscando el cliente.',
            style: TextStyle(fontSize: 13, color: Marca.tintaSuave),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _vistaTextoAlternativo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        TextField(
          controller: _textoCtrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Dictado escrito',
            hintText: 'Ej: 2 de litro y 1 de cinco a Rosa Mamani cobrado',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _paso = _Paso.listoParaGrabar),
                icon: const Icon(Icons.mic),
                label: const Text('Volver a voz'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _enviarTextoDirecto,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Interpretar'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _vistaBorrador() {
    final res = _resultado!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Transcripción literal
        if (res.transcripcion.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Marca.fondo,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Marca.borde),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.format_quote, size: 20, color: Marca.tintaSuave),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    res.transcripcion,
                    style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Avisos o partes no entendidas
        if (res.avisos.isNotEmpty || res.noEntendido.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Marca.ambar.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Marca.ambar.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final a in res.avisos)
                  Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 16, color: Marca.ambar),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(a, style: const TextStyle(fontSize: 12.5, color: Marca.ambar)),
                      ),
                    ],
                  ),
                if (res.noEntendido.isNotEmpty)
                  Row(
                    children: [
                      const Icon(Icons.help_outline, size: 16, color: Marca.ambar),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'No se asoció: ${res.noEntendido.join(", ")}',
                          style: const TextStyle(fontSize: 12.5, color: Marca.ambar),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Cliente
        Bloque(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    res.cliente != null ? Icons.verified : Icons.storefront_outlined,
                    color: res.cliente != null ? Marca.verde : Marca.tintaSuave,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      res.cliente != null
                          ? '${res.cliente!['nombre']}'
                          : res.clienteDicho != null
                              ? '${res.clienteDicho} (Cliente nuevo)'
                              : 'Sin cliente especificado',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ],
              ),
              if (res.cliente?['direccion'] != null)
                Padding(
                  padding: const EdgeInsets.only(left: 26, top: 2),
                  child: Text(
                    '${res.cliente!['direccion']}',
                    style: const TextStyle(fontSize: 12, color: Marca.tintaSuave),
                  ),
                ),
              if (res.cliente == null && res.sugerencias.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  '¿Se refiere a alguno de estos clientes?',
                  style: TextStyle(fontSize: 12, color: Marca.tintaSuave),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final s in res.sugerencias)
                      ActionChip(
                        avatar: const Icon(Icons.person_outline, size: 16, color: Marca.verde),
                        label: Text('${s['nombre']}', style: const TextStyle(fontSize: 12)),
                        onPressed: () {
                          setState(() => res.cliente = s);
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Productos
        Bloque(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Productos detectados', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const Divider(height: 16),
              for (final i in res.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Marca.verdeSuave,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${i.paquetes} paq.',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Marca.verde),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(i.producto, style: const TextStyle(fontSize: 13.5)),
                      ),
                      Text(
                        i.precio != null ? bs(i.precio! * i.paquetes) : '—',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total estimado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(bs(res.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Marca.verde)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Cobro
        Bloque(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(
                res.cobro.cobrar == false
                    ? Icons.schedule
                    : res.cobro.metodo == 'QR'
                        ? Icons.qr_code_2
                        : Icons.payments_outlined,
                color: Marca.verde,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      res.cobro.cobrar == false
                          ? 'Venta al crédito / Cobrar después'
                          : 'Cobro en ${res.cobro.metodo == 'QR' ? 'QR' : 'Efectivo'} (${bs(res.cobro.monto)})',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                    if (res.cobro.titular != null && res.cobro.titular!.isNotEmpty)
                      Text('Titular QR: ${res.cobro.titular}', style: const TextStyle(fontSize: 12, color: Marca.tintaSuave)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Botones de acción
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, res),
          icon: const Icon(Icons.check),
          label: const Text('Cargar en la venta', style: TextStyle(fontSize: 15)),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => setState(() {
            _resultado = null;
            _paso = _Paso.listoParaGrabar;
          }),
          icon: const Icon(Icons.refresh),
          label: const Text('Volver a dictar'),
        ),
      ],
    );
  }
}
