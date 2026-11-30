import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

class _Conteo {
  _Conteo(this.productoId, this.nombre, this.esperado, this.vigentes);

  final String productoId;
  final String nombre;
  final int esperado;

  /// Paquetes sin vencer: solo estos pueden quedarse en el vehículo (lo vencido vuelve al almacén).
  final int vigentes;
  int devueltos = 0;
  int danados = 0;
  int quedan = 0;

  int get contado => devueltos + danados + quedan;
  int get faltante => esperado - contado;
}

/// Cierre (cuadre): conteo físico por producto y efectivo entregado.
/// La API no deja cerrar con ventas sin cobrar ni QR sin verificar.
class CierreJornada extends StatefulWidget {
  const CierreJornada({super.key, required this.id});

  final String id;

  @override
  State<CierreJornada> createState() => _CierreJornadaState();
}

class _CierreJornadaState extends State<CierreJornada> {
  final _inicio = DateTime.now();
  final _efectivo = TextEditingController();
  final _obs = TextEditingController();
  final _motivoDanados = TextEditingController();
  List<_Conteo>? _conteo;
  Map<String, dynamic>? _vista;

  /// Qué se hizo con lo que sobró: true = volvió al almacén, false = se queda en el vehículo, null = sin responder.
  bool? _alAlmacen;

  @override
  void dispose() {
    _efectivo.dispose();
    _obs.dispose();
    _motivoDanados.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _cargar() async {
    final v = await apiDe(context).get('/jornadas/${widget.id}/cierre') as Map<String, dynamic>;
    if (mounted) setState(() => _vista = v);
    _conteo ??= [
      for (final s in (v['stockEsperado'] as List).cast<Map<String, dynamic>>())
        if (aInt(s['paquetes']) > 0)
          _Conteo(s['productoId'] as String, '${s['producto']}', aInt(s['paquetes']), _vigentes(s['lotes'])),
    ];
    // Sin prellenar (igual que la web): el vendedor escribe lo que contó, no acepta el esperado sin contar
    return v;
  }

  /// Paquetes de lotes que no vencieron (sin fecha de vencimiento cuenta como vigente).
  static int _vigentes(Object? lotes) {
    final hoy = DateTime.now().toIso8601String().substring(0, 10);
    var n = 0;
    for (final l in (lotes as List? ?? const []).cast<Map<String, dynamic>>()) {
      final vence = l['fechaVencimiento'] as String?;
      if (vence == null || vence.substring(0, 10).compareTo(hoy) >= 0) n += aInt(l['paquetes']);
    }
    return n;
  }

  /// Aplica la respuesta a todos los productos; después se puede ajustar cada uno.
  void _elegirDestino(bool alAlmacen) {
    setState(() {
      _alAlmacen = alAlmacen;
      for (final c in _conteo!) {
        c.danados = 0;
        c.quedan = alAlmacen ? 0 : c.vigentes;
        c.devueltos = c.esperado - c.quedan;
      }
    });
  }

  Future<void> _cerrar() async {
    final efectivo = double.tryParse(_efectivo.text.replaceAll(',', '.'));
    if (efectivo == null || efectivo < 0) return avisar(context, 'Indique el efectivo entregado', error: true);
    final conteo = _conteo!;
    if (conteo.isNotEmpty && _alAlmacen == null) {
      return avisar(context, 'Indique si devolvió el producto al almacén o se queda en el vehículo', error: true);
    }
    if (conteo.any((c) => c.faltante < 0)) return avisar(context, 'Se contó más de lo que hay en el vehículo', error: true);
    if (conteo.any((c) => c.quedan > c.vigentes)) {
      return avisar(context, 'El producto vencido no puede quedarse en el vehículo: debe volver al almacén', error: true);
    }
    final faltantes = conteo.fold<int>(0, (a, c) => a + c.faltante);
    final devueltos = conteo.fold<int>(0, (a, c) => a + c.devueltos);
    final quedan = conteo.fold<int>(0, (a, c) => a + c.quedan);
    final esperado = aNum(_vista?['dinero']?['efectivoEsperado']);
    final dif = efectivo - esperado;
    final avisos = [
      if (devueltos > 0) '$devueltos paquete(s) vuelven al almacén.',
      if (quedan > 0) '$quedan paquete(s) se quedan en el vehículo: los recibe la próxima jornada que se abra con él.',
      if (faltantes > 0) '$faltantes paquete(s) faltante(s).',
      if (dif.abs() >= 0.01) 'Diferencia de efectivo: ${bs(dif)}.',
    ];
    if (!await confirmar(context, 'Cerrar jornada',
        [...avisos, 'Una vez cerrada no se puede modificar.'].join('\n'), si: 'Cerrar')) {
      return;
    }
    if (!mounted) return;
    // El vendedor que cierra la suya confirma una segunda vez: con la jornada se cierran todas sus ventas
    if (!usuarioDe(context).puede('jornadas.cerrar') && !await _segundaConfirmacion(aInt(_vista?['ventasAbiertas']))) return;
    if (!mounted) return;
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/jornadas/${widget.id}/cierre', {
        'conteo': [
          for (final c in conteo) {'productoId': c.productoId, 'devueltos': c.devueltos, 'danados': c.danados, 'quedan': c.quedan},
        ],
        'efectivoEntregado': efectivo,
        'inicioCuadre': _inicio.toUtc().toIso8601String(),
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
        if (_motivoDanados.text.trim().isNotEmpty) 'motivoDanados': _motivoDanados.text.trim(),
      }),
      exito: 'Jornada cerrada',
    );
    if (r != null && mounted) Navigator.pop(context, true);
  }

  Future<bool> _segundaConfirmacion(int ventas) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: Marca.tomate, size: 36),
        title: const Text('¿Está seguro?'),
        content: Text(
          ventas == 0
              ? 'Se cerrará su jornada. Ya no podrá vender ni cambiar nada en ella.'
              : 'Se cerrará su jornada y sus $ventas venta${ventas == 1 ? '' : 's'}. '
                  'Ya no podrá editarlas, cobrarlas ni retirar producto de ellas.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No, volver')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Marca.tomate),
            onPressed: () => Navigator.pop(c, true),
            child: Text(ventas == 0 ? 'Sí, cerrar' : 'Sí, cerrar todo'),
          ),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final puede = _vista?['puedeCerrar'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Cerrar jornada')),
      body: VistaAsync<Map<String, dynamic>>(
        cargar: _cargar,
        builder: (context, v, _) {
          final bloqueos = (v['bloqueos'] as List? ?? const []).cast<String>();
          final pendientes = (v['ventasPendientes'] as List? ?? const []).cast<Map<String, dynamic>>();
          final dinero = (v['dinero'] as Map).cast<String, dynamic>();
          final hayDanados = _conteo!.any((c) => c.danados > 0);
          return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
            Text('${v['jornada']?['vehiculo'] ?? ''} · ${dia(v['jornada']?['fecha'])}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Marca.verde)),
            if (bloqueos.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Marca.tomate.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Todavía no se puede cerrar', style: TextStyle(fontWeight: FontWeight.w700, color: Marca.tomate)),
                  const SizedBox(height: 4),
                  for (final b in bloqueos) Text('• $b', style: const TextStyle(color: Marca.tomate)),
                  for (final p in pendientes)
                    Text('   Venta N° ${p['numero']} · ${p['cliente']?['nombre'] ?? 'Sin cliente'} · ${bs(p['total'])}',
                        style: const TextStyle(color: Marca.tinta, fontSize: 13)),
                  if ((v['qrPendientes'] as List? ?? const []).isNotEmpty)
                    const Text('   Los QR se verifican desde el panel web.', style: TextStyle(color: Marca.tinta, fontSize: 13)),
                ]),
              ),
            ],
            const Titulo('Dinero'),
            Bloque(
              child: Column(children: [
                Dato('Vendido', bs(dinero['totalVendido'])),
                Dato('QR verificado', bs(dinero['qrVerificado'])),
                Dato('Efectivo esperado', bs(dinero['efectivoEsperado']), fuerte: true),
                const SizedBox(height: 8),
                TextField(
                  controller: _efectivo,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'Efectivo entregado (Bs)', hintText: 'Lo que contó'),
                ),
              ]),
            ),
            const Titulo('Producto que sobró'),
            if (_conteo!.isEmpty)
              const Bloque(child: Text('El vehículo vuelve vacío.', style: TextStyle(color: Marca.tintaSuave)))
            else ...[
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('¿Devolvió el producto al almacén o se queda en el vehículo?',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              _OpcionDestino(
                icono: Icons.warehouse_outlined,
                titulo: 'Lo devolví al almacén',
                detalle: 'El almacén lo recibe de vuelta.',
                elegida: _alAlmacen == true,
                onTap: () => _elegirDestino(true),
              ),
              _OpcionDestino(
                icono: Icons.local_shipping_outlined,
                titulo: 'Se queda en el vehículo',
                detalle: 'Lo recibe la próxima jornada que se abra con este vehículo.',
                elegida: _alAlmacen == false,
                onTap: () => _elegirDestino(false),
              ),
              if (_alAlmacen == false && _conteo!.any((c) => c.vigentes < c.esperado))
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('El producto vencido no se puede quedar: vuelve al almacén.',
                      style: TextStyle(color: Marca.tomate, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              if (_alAlmacen != null) ...[
                const Titulo('Conteo por producto'),
                for (final c in _conteo!) _FilaConteo(conteo: c, onChanged: () => setState(() {})),
              ],
            ],
            if (hayDanados) ...[
              const SizedBox(height: 8),
              TextField(controller: _motivoDanados, decoration: const InputDecoration(labelText: 'Motivo de los dañados')),
            ],
            const SizedBox(height: 12),
            TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)'), maxLines: 2),
          ]);
        },
      ),
      bottomNavigationBar: BarraAccion(texto: 'Cerrar jornada', icono: Icons.lock_outline, onPressed: puede ? _cerrar : null),
    );
  }
}

/// Una de las dos respuestas sobre el producto que sobró.
class _OpcionDestino extends StatelessWidget {
  const _OpcionDestino({required this.icono, required this.titulo, required this.detalle, required this.elegida, required this.onTap});

  final IconData icono;
  final String titulo;
  final String detalle;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = elegida ? Marca.verde : Marca.tintaSuave;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: elegida ? Marca.verde.withValues(alpha: 0.08) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: elegida ? Marca.verde : Colors.black12, width: elegida ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(icono, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(detalle, style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                ]),
              ),
              Icon(elegida ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: color),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FilaConteo extends StatelessWidget {
  const _FilaConteo({required this.conteo, required this.onChanged});

  final _Conteo conteo;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = conteo;
    Widget fila(String etiqueta, int valor, void Function(int) poner) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(etiqueta, style: const TextStyle(color: Marca.tintaSuave))),
            Contador(
              valor: valor,
              max: valor + (c.faltante > 0 ? c.faltante : 0),
              onChanged: (v) {
                poner(v);
                onChanged();
              },
            ),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(c.nombre, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            Text('Esperado ${c.esperado}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
            const SizedBox(width: 8),
          ]),
          fila('Vuelven al almacén', c.devueltos, (v) => c.devueltos = v),
          fila('Dañados', c.danados, (v) => c.danados = v),
          fila('Se quedan en el vehículo', c.quedan, (v) => c.quedan = v),
          if (c.faltante != 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Text(
                c.faltante > 0 ? 'Faltan ${c.faltante} paquete(s)' : 'Sobran ${-c.faltante}: revise el conteo',
                style: const TextStyle(color: Marca.tomate, fontWeight: FontWeight.w600),
              ),
            ),
        ]),
      ),
    );
  }
}
