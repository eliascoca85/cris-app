import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../api/cliente_api.dart';
import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';
import '../clientes/clientes.dart';

/// Lema impreso bajo el nombre de la empresa. Nombre, dirección, teléfono y NIT vienen de la configuración.
const _lema = 'Aceite comestible de origen vegetal';

/// Ancho de diseño de la nota (px lógicos). Se captura a 3× para que se lea nítida en WhatsApp.
const _anchoNota = 400.0;
const _escalaCaptura = 3.0;

/// Abre la nota de venta (comprobante) de una venta ya cargada con `GET /ventas/:id`.
/// Devuelve `true` si durante la emisión se guardó o cambió el cliente de la venta.
Future<bool> abrirNotaVenta(BuildContext context, Map<String, dynamic> venta) async {
  final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => NotaVenta(venta: venta)));
  return r == true;
}

String _numeroNota(Map<String, dynamic> v) => '${v['numero'] ?? ''}'.padLeft(7, '0');

/// "1.234,50" (sin el prefijo Bs).
String _monto(dynamic v) => bs(v).substring(3);

/// Línea agrupada por presentación (producto), sumando los paquetes de distintos lotes.
class _LineaPresentacion {
  _LineaPresentacion({required this.nombre, required this.cantidad, required this.subtotal});

  final String nombre;
  int cantidad;
  double subtotal;

  double get precioUnitario => cantidad > 0 ? subtotal / cantidad : 0;
}

/// Agrupa los ítems de la venta por presentación (`productoId`) para que varios lotes del mismo producto
/// salgan en una sola fila con el total de unidades.
List<_LineaPresentacion> _agruparPorPresentacion(List<Map<String, dynamic>> items) {
  final mapa = <String, _LineaPresentacion>{};
  for (final i in items) {
    final cant = aInt(i['paquetes']) - aInt(i['paquetesRetirados']);
    if (cant <= 0) continue;
    final nombre = '${i['producto']?['nombre'] ?? ''}'.trim();
    final clave = '${i['productoId'] ?? i['producto']?['id'] ?? nombre}';
    final sub = aNum(i['precioPaquete']) * cant;
    final existente = mapa[clave];
    if (existente != null) {
      existente.cantidad += cant;
      existente.subtotal += sub;
    } else {
      mapa[clave] = _LineaPresentacion(nombre: nombre, cantidad: cant, subtotal: sub);
    }
  }
  return mapa.values.toList();
}

/// Vista previa de la nota de venta y opciones para compartirla como imagen o PDF (WhatsApp, correo, etc.).
class NotaVenta extends StatefulWidget {
  const NotaVenta({super.key, required this.venta});

  final Map<String, dynamic> venta;

  @override
  State<NotaVenta> createState() => _NotaVentaState();
}

class _NotaVentaState extends State<NotaVenta> {
  final _marco = GlobalKey();
  late final Future<Map<String, dynamic>> _empresa;
  late Map<String, dynamic>? _clienteVenta = (widget.venta['cliente'] as Map?)?.cast<String, dynamic>();
  late Map<String, dynamic>? _clienteElegido = _clienteVenta;
  late final _nombreCtrl = TextEditingController(text: _clienteVenta?['nombre'] as String? ?? '');
  bool _ocupado = false;
  bool _clienteActualizadoEnVenta = false;

  @override
  void initState() {
    super.initState();
    _empresa = _cargarEmpresa();
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    super.dispose();
  }

  /// Datos de la empresa para el encabezado. Sin conexión, la nota sale igual con el nombre CRISOY.
  Future<Map<String, dynamic>> _cargarEmpresa() async {
    try {
      return (await apiDe(context).get('/configuracion') as Map).cast<String, dynamic>();
    } catch (_) {
      return const {};
    }
  }

  /// Nombre que se imprime en `Señor(es):` de la nota.
  String get _nombreEnNota {
    final t = _nombreCtrl.text.trim();
    return t.isEmpty ? 'Sin nombre' : t;
  }

  /// Datos adicionales del cliente para la nota (código CRISOY y NIT/CI) solo si el nombre coincide con el cliente elegido.
  Map<String, dynamic> get _clienteParaNota {
    final t = _nombreCtrl.text.trim();
    final c = _clienteElegido;
    if (c != null && '${c['nombre']}'.trim().toLowerCase() == t.toLowerCase()) {
      return {...c, 'nombre': t};
    }
    return {'nombre': _nombreEnNota};
  }

  /// ¿El cliente/nombre actual es distinto del que tiene registrado la venta y se puede guardar en ella?
  bool get _puedeGuardarClienteEnVenta {
    final t = _nombreCtrl.text.trim();
    if (t.length < 2) return false;
    final originalNombre = ('${_clienteVenta?['nombre'] ?? ''}').trim();
    final originalId = _clienteVenta?['id'];
    if (_clienteElegido != null && '${_clienteElegido!['nombre']}'.trim().toLowerCase() == t.toLowerCase()) {
      return _clienteElegido!['id'] != originalId;
    }
    return t.toLowerCase() != originalNombre.toLowerCase();
  }

  Future<void> _elegirDeClientes() async {
    FocusScope.of(context).unfocus();
    final c = await elegirCliente(context);
    if (c == null || !mounted) return;
    setState(() {
      _clienteElegido = c;
      _nombreCtrl.text = '${c['nombre'] ?? ''}';
    });
  }

  Future<void> _guardarClienteEnVenta() async {
    FocusScope.of(context).unfocus();
    final t = _nombreCtrl.text.trim();
    if (t.length < 2) return;
    final usarId = _clienteElegido != null && '${_clienteElegido!['nombre']}'.trim().toLowerCase() == t.toLowerCase();
    final api = apiDe(context);
    final r = await ejecutar(
      context,
      () async {
        final cuerpo = {if (usarId) 'clienteId': _clienteElegido!['id'] else 'clienteNombre': t};
        try {
          return await api.patch('/ventas/${widget.venta['id']}/cliente', cuerpo);
        } on ApiError catch (e) {
          if (e.status != 404) rethrow;
          return await api.patch('/ventas/${widget.venta['id']}', cuerpo);
        }
      },
      exito: 'Cliente registrado en la venta',
    );
    if (r is Map && mounted) {
      final nuevo = (r['cliente'] as Map?)?.cast<String, dynamic>();
      setState(() {
        widget.venta['cliente'] = nuevo;
        _clienteVenta = nuevo;
        _clienteElegido = nuevo;
        if (nuevo?['nombre'] != null) _nombreCtrl.text = '${nuevo!['nombre']}';
        _clienteActualizadoEnVenta = true;
      });
    }
  }

  Future<({Uint8List bytes, int ancho, int alto})?> _capturar() async {
    final b = _marco.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return null;
    final img = await b.toImage(pixelRatio: _escalaCaptura);
    try {
      final datos = await img.toByteData(format: ui.ImageByteFormat.png);
      if (datos == null) return null;
      return (bytes: datos.buffer.asUint8List(), ancho: img.width, alto: img.height);
    } finally {
      img.dispose();
    }
  }

  String _textoCompartir(String empresa) {
    final v = widget.venta;
    final cliente = _nombreCtrl.text.trim();
    return [
      '$empresa · Nota de venta N° ${_numeroNota(v)}',
      if (cliente.isNotEmpty) 'Cliente: $cliente',
      'Total: ${bs(v['total'])}',
    ].join('\n');
  }

  Future<void> _compartir({required bool pdf}) async {
    if (_ocupado) return;
    FocusScope.of(context).unfocus();
    setState(() => _ocupado = true);
    try {
      final empresa = '${(await _empresa)['empresaNombre'] ?? 'CRISOY'}';
      final captura = await _capturar();
      if (captura == null) throw StateError('Sin captura');
      final dir = await getTemporaryDirectory();
      final base = 'nota_venta_${_numeroNota(widget.venta)}';
      final File archivo;
      if (pdf) {
        final doc = pw.Document(title: 'Nota de venta N° ${_numeroNota(widget.venta)}', author: empresa, creator: empresa);
        final imagen = pw.MemoryImage(captura.bytes);
        final ancho = PdfPageFormat.a5.width;
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat(ancho, ancho * captura.alto / captura.ancho, marginAll: 0),
            build: (_) => pw.Image(imagen, fit: pw.BoxFit.contain),
          ),
        );
        archivo = File('${dir.path}/$base.pdf');
        await archivo.writeAsBytes(await doc.save(), flush: true);
      } else {
        archivo = File('${dir.path}/$base.png');
        await archivo.writeAsBytes(captura.bytes, flush: true);
      }
      if (!mounted) return;
      final caja = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(archivo.path, mimeType: pdf ? 'application/pdf' : 'image/png')],
          text: _textoCompartir(empresa),
          subject: '$empresa · Nota de venta N° ${_numeroNota(widget.venta)}',
          // iPad: el menú de compartir necesita un punto de origen
          sharePositionOrigin: caja == null ? null : caja.localToGlobal(Offset.zero) & caja.size,
        ),
      );
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo preparar la nota para compartir.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _clienteActualizadoEnVenta);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => Navigator.pop(context, _clienteActualizadoEnVenta)),
          title: Text('Nota de venta N° ${_numeroNota(widget.venta)}'),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _empresa,
          builder: (context, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: Column(
                children: [
                  Bloque(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _nombreCtrl,
                                textCapitalization: TextCapitalization.words,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: 'Señor(es) / Cliente en la nota',
                                  hintText: 'Escriba un nombre o elija un cliente',
                                  isDense: true,
                                  prefixIcon: const Icon(Icons.person_outline),
                                  suffixIcon: _nombreCtrl.text.isNotEmpty
                                      ? IconButton(
                                          tooltip: 'Limpiar nombre',
                                          onPressed: () => setState(() {
                                            _nombreCtrl.clear();
                                            _clienteElegido = null;
                                          }),
                                          icon: const Icon(Icons.clear, size: 18),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: _elegirDeClientes,
                              icon: const Icon(Icons.person_search_outlined, size: 18),
                              label: const Text('Clientes'),
                            ),
                          ],
                        ),
                        if (_puedeGuardarClienteEnVenta) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.info_outline, size: 16, color: Marca.tintaSuave),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _clienteVenta == null
                                      ? 'Esta venta se creó sin cliente.'
                                      : 'El nombre cambió respecto a la venta.',
                                  style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _guardarClienteEnVenta,
                                icon: const Icon(Icons.save_outlined, size: 17),
                                label: const Text('Guardar en la venta'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 14, offset: Offset(0, 4))],
                        ),
                        child: RepaintBoundary(
                          key: _marco,
                          // La nota se ve igual en todos los teléfonos, sin importar el tamaño de letra del sistema
                          child: MediaQuery(
                            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                            child: SizedBox(
                              width: _anchoNota,
                              child: _Nota(venta: widget.venta, empresa: s.data!, cliente: _clienteParaNota),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Elija WhatsApp u otra aplicación para enviarla.',
                  style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        onPressed: _ocupado ? null : () => _compartir(pdf: false),
                        icon: _ocupado
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.share_outlined),
                        label: const Text('Compartir imagen'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: _ocupado ? null : () => _compartir(pdf: true),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('PDF'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// El papel de la nota: encabezado de la empresa, datos del cliente, detalle por presentación, total, a cuenta y saldo, firmas.
class _Nota extends StatelessWidget {
  const _Nota({required this.venta, required this.empresa, required this.cliente});

  final Map<String, dynamic> venta;
  final Map<String, dynamic> empresa;
  final Map<String, dynamic> cliente;

  static const _tinta = Marca.tinta;
  static const _banda = Marca.verde;

  @override
  Widget build(BuildContext context) {
    final v = venta;
    final fecha = DateTime.tryParse('${v['fecha'] ?? ''}')?.toLocal() ?? DateTime.now();
    final lineas = _agruparPorPresentacion((v['items'] as List? ?? const []).cast<Map<String, dynamic>>());
    final anulada = v['estado'] == 'ANULADA';

    final nota = Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: DefaultTextStyle(
        style: const TextStyle(color: _tinta, fontSize: 10.5, height: 1.25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _encabezado(fecha),
            const SizedBox(height: 12),
            _cliente(cliente),
            const SizedBox(height: 10),
            _detalle(lineas),
            const SizedBox(height: 8),
            _totales(),
            const SizedBox(height: 26),
            _firmas(),
            const SizedBox(height: 10),
            _pie(),
          ],
        ),
      ),
    );

    if (!anulada) return nota;
    return Stack(
      alignment: Alignment.center,
      children: [
        nota,
        IgnorePointer(
          child: Transform.rotate(
            angle: -0.45,
            child: Text(
              'ANULADA',
              style: TextStyle(
                fontSize: 64,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
                color: Marca.tomate.withValues(alpha: 0.28),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _encabezado(DateTime fecha) {
    final nombre = '${empresa['empresaNombre'] ?? 'CRISOY'}';
    final tel = empresa['empresaTelefono'] as String?;
    final dir = empresa['empresaDireccion'] as String?;
    final nit = empresa['empresaNit'] as String?;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset('assets/logo.webp', width: 46, height: 46, fit: BoxFit.contain),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      nombre.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: _banda, letterSpacing: 1.2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(_lema, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic)),
              if (tel != null) Text('Cel.: $tel', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
              if (dir != null) Text(dir, style: const TextStyle(fontSize: 9.5)),
              if (nit != null) Text('NIT: $nit', style: const TextStyle(fontSize: 9.5)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 138,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'NOTA DE\nVENTA',
                textAlign: TextAlign.right,
                style: TextStyle(fontFamily: 'serif', fontSize: 22, height: 1.0, fontWeight: FontWeight.w700, color: _banda),
              ),
              const SizedBox(height: 6),
              _cuadroFecha(fecha),
              const SizedBox(height: 6),
              Text(
                'N° ${_numeroNota(venta)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Marca.tomate, letterSpacing: 1),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cuadroFecha(DateTime f) {
    Widget celda(String t, {bool cabecera = false}) => Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 3),
          color: cabecera ? _banda : null,
          child: Text(
            t,
            style: TextStyle(
              fontSize: cabecera ? 7.5 : 10.5,
              fontWeight: cabecera ? FontWeight.w700 : FontWeight.w600,
              color: cabecera ? Colors.white : _tinta,
              letterSpacing: cabecera ? 0.6 : 0,
            ),
          ),
        );
    return Table(
      border: TableBorder.all(color: _banda, width: 0.8),
      children: [
        TableRow(children: [celda('DÍA', cabecera: true), celda('MES', cabecera: true), celda('AÑO', cabecera: true)]),
        TableRow(children: [
          celda(DateFormat('dd').format(f)),
          celda(DateFormat('MM').format(f)),
          celda(DateFormat('yyyy').format(f)),
        ]),
      ],
    );
  }

  Widget _linea(String etiqueta, String valor, {bool fuerte = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('$etiqueta ', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic)),
        Expanded(
          child: Container(
            padding: const EdgeInsets.only(bottom: 1),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Marca.borde))),
            child: Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: fuerte ? FontWeight.w700 : FontWeight.w500)),
          ),
        ),
      ],
    );
  }

  Widget _cliente(Map<String, dynamic> c) {
    final codigo = c['codigo'] as String?;
    final nit = c['nitCi'] as String?;
    return Column(
      children: [
        _linea('Señor(es):', c['nombre'] as String? ?? 'Sin nombre', fuerte: true),
        if (codigo != null || nit != null) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              if (codigo != null) Expanded(child: _linea('Cód. cliente:', codigo, fuerte: true)),
              if (codigo != null && nit != null) const SizedBox(width: 10),
              if (nit != null) Expanded(child: _linea('NIT/CI:', nit)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _detalle(List<_LineaPresentacion> lineas) {
    const minimoFilas = 6;
    TableRow fila(List<String> c, {bool cabecera = false}) {
      Widget celda(String t, TextAlign a) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            child: Text(
              t,
              textAlign: cabecera ? TextAlign.center : a,
              style: cabecera
                  ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 9.5, letterSpacing: 0.8)
                  : const TextStyle(fontSize: 10.5),
            ),
          );
      return TableRow(
        decoration: cabecera ? const BoxDecoration(color: _banda) : null,
        children: [
          celda(c[0], TextAlign.center),
          celda(c[1], TextAlign.left),
          celda(c[2], TextAlign.right),
          celda(c[3], TextAlign.right),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(border: Border.all(color: _banda, width: 1), borderRadius: BorderRadius.circular(5)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Table(
          columnWidths: const {
            0: FixedColumnWidth(42),
            1: FlexColumnWidth(),
            2: FixedColumnWidth(62),
            3: FixedColumnWidth(70),
          },
          border: TableBorder(
            verticalInside: BorderSide(color: _banda.withValues(alpha: 0.55), width: 0.8),
            horizontalInside: const BorderSide(color: Marca.borde, width: 0.6),
          ),
          children: [
            fila(['CANT.', 'DETALLE', 'P/UNIT', 'TOTAL'], cabecera: true),
            for (final l in lineas)
              fila([
                '${l.cantidad}',
                l.nombre,
                _monto(l.precioUnitario),
                _monto(l.subtotal),
              ]),
            for (var k = lineas.length; k < minimoFilas; k++) fila(['', '', '', '']),
          ],
        ),
      ),
    );
  }

  Widget _totales() {
    final total = aNum(venta['total']);
    final cobrado = aNum(venta['cobrado']);
    final saldo = venta['saldo'] == null ? total - cobrado : aNum(venta['saldo']);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: [
              _linea('A/C:', 'Bs ${_monto(cobrado)}'),
              const SizedBox(height: 5),
              _linea('Saldo:', 'Bs ${_monto(saldo < 0 ? 0 : saldo)}', fuerte: saldo > 0),
            ],
          ),
        ),
        const SizedBox(width: 14),
        const Padding(
          padding: EdgeInsets.only(top: 7),
          child: Text('TOTAL Bs', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 6),
        Container(
          width: 96,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: Marca.verdeSuave,
            border: Border.all(color: _banda),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            _monto(total),
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _banda),
          ),
        ),
      ],
    );
  }

  Widget _firmas() {
    Widget firma(String t) => Column(
          children: [
            Container(height: 0.8, color: _tinta),
            const SizedBox(height: 3),
            Text(t, style: const TextStyle(fontSize: 9.5, fontStyle: FontStyle.italic, fontFamily: 'serif')),
          ],
        );
    return Row(
      children: [
        Expanded(child: firma('Entregué conforme')),
        const SizedBox(width: 28),
        Expanded(child: firma('Recibí conforme')),
      ],
    );
  }

  Widget _pie() {
    final vendedor = venta['vendedor']?['nombre'] as String?;
    return Column(
      children: [
        Text(
          [
            if (vendedor != null) 'Vendedor: $vendedor',
            'Emitida: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
          ].join('  ·  '),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 8.5, color: Marca.tintaSuave),
        ),
        const SizedBox(height: 2),
        const Text(
          'Nota de venta · No válida para crédito fiscal',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 8.5, color: Marca.tintaSuave),
        ),
      ],
    );
  }
}
