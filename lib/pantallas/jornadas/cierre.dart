import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

class _Conteo {
  _Conteo(this.productoId, this.nombre, this.esperado) : devueltos = esperado;

  final String productoId;
  final String nombre;
  final int esperado;
  int devueltos;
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
        if (aInt(s['paquetes']) > 0) _Conteo(s['productoId'] as String, '${s['producto']}', aInt(s['paquetes'])),
    ];
    if (_efectivo.text.isEmpty) _efectivo.text = aNum(v['dinero']?['efectivoEsperado']).toStringAsFixed(2);
    return v;
  }

  Future<void> _cerrar() async {
    final efectivo = double.tryParse(_efectivo.text.replaceAll(',', '.'));
    if (efectivo == null || efectivo < 0) return avisar(context, 'Indique el efectivo entregado', error: true);
    final conteo = _conteo!;
    if (conteo.any((c) => c.faltante < 0)) return avisar(context, 'Se contó más de lo que hay en el vehículo', error: true);
    final faltantes = conteo.fold<int>(0, (a, c) => a + c.faltante);
    final esperado = aNum(_vista?['dinero']?['efectivoEsperado']);
    final dif = efectivo - esperado;
    final avisos = [
      if (faltantes > 0) '$faltantes paquete(s) faltante(s).',
      if (dif.abs() >= 0.01) 'Diferencia de efectivo: ${bs(dif)}.',
    ];
    if (!await confirmar(context, 'Cerrar jornada',
        [...avisos, 'Una vez cerrada no se puede modificar.'].join('\n'), si: 'Cerrar')) {
      return;
    }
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
                  decoration: const InputDecoration(labelText: 'Efectivo entregado (Bs)'),
                ),
              ]),
            ),
            const Titulo('Conteo del vehículo'),
            if (_conteo!.isEmpty)
              const Bloque(child: Text('El vehículo vuelve vacío.', style: TextStyle(color: Marca.tintaSuave)))
            else
              for (final c in _conteo!) _FilaConteo(conteo: c, onChanged: () => setState(() {})),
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
