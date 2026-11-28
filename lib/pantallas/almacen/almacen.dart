import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';
import '../jornadas/confirmar_carga.dart';
import '../jornadas/encargado.dart';
import 'granel.dart';
import 'insumos.dart';
import 'produccion.dart';

/// Menú de almacén: cada módulo aparece según los permisos del usuario.
class PestanaAlmacen extends StatelessWidget {
  const PestanaAlmacen({super.key});

  @override
  Widget build(BuildContext context) {
    final u = usuarioDe(context);
    void ir(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    final opciones = [
      if (u.puede('inventario.ver'))
        _Opcion(
          Icons.inventory_2_outlined,
          'Existencias',
          'Paquetes por producto y lote, ajustes y reproceso',
          () => ir(const PantallaExistencias()),
        ),
      if (u.puede('inventario.ver'))
        _Opcion(Icons.rule_folder_outlined, 'Ajustes de inventario', 'Solicitudes y su estado', () => ir(const PantallaAjustes())),
      if (u.puede('produccion.ver'))
        _Opcion(
          Icons.precision_manufacturing_outlined,
          'Producción',
          'Embotellar, etiquetar y empaquetar',
          () => ir(const PantallaProduccion()),
        ),
      if (u.puede('produccion.ver'))
        _Opcion(Icons.liquor_outlined, 'Botellas en proceso', 'Sobrantes sin empaquetar', () => ir(const PantallaProceso())),
      if (u.puede('granel.ver'))
        _Opcion(Icons.propane_tank_outlined, 'Aceite a granel', 'Turriles, tanques y recepciones', () => ir(const PantallaGranel())),
      if (u.puede('insumos.ver'))
        _Opcion(Icons.category_outlined, 'Insumos', 'Botellas, tapas, etiquetas e ingresos', () => ir(const PantallaInsumos())),
      if (u.puede('jornadas.gestionar'))
        _Opcion(
          Icons.badge_outlined,
          'Encargado de aperturas',
          'Quién abre las jornadas de los vendedores',
          () => ir(const PantallaEncargado()),
        ),
    ];
    final principales = opciones.where((o) => o.titulo == 'Existencias' || o.titulo == 'Producción').toList();
    final otras = opciones.where((o) => !principales.contains(o)).toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth - 32;
        final columnas = ancho >= 340 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        // Ocupa justo la pantalla; solo se desplaza si no cabe (pantallas muy chicas o letra muy grande)
        return CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AvisoPorConfirmar(margen: EdgeInsets.only(bottom: 12)),
                    if (principales.isNotEmpty)
                      Expanded(
                        child: Flex(
                          direction: columnas ? Axis.horizontal : Axis.vertical,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (n, o) in principales.indexed) ...[
                              if (n > 0) const SizedBox(width: 12, height: 12),
                              Expanded(child: _AccesoPrincipal(opcion: o)),
                            ],
                          ],
                        ),
                      ),
                    if (principales.isNotEmpty && otras.isNotEmpty) const SizedBox(height: 16),
                    if (otras.isNotEmpty) _otras(otras),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _otras(List<_Opcion> otras) => Bloque(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, o) in otras.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 20, endIndent: 20),
          InkWell(
            onTap: o.ir,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(o.icono, size: 26, color: Marca.verdeVivo),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(o.detalle, style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, size: 20, color: Marca.verde),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _AccesoPrincipal extends StatelessWidget {
  const _AccesoPrincipal({required this.opcion});

  final _Opcion opcion;

  @override
  Widget build(BuildContext context) {
    final existencias = opcion.titulo == 'Existencias';
    final fondo = existencias ? Marca.verde : Marca.oro;
    final tinta = existencias ? Colors.white : Marca.verde;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: fondo.withValues(alpha: 0.22), offset: const Offset(0, 7), blurRadius: 18)],
      ),
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: opcion.ir,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconoModulo(
                        icono: opcion.icono,
                        etiqueta: existencias ? 'modulo-existencias' : null,
                        color: existencias ? Marca.oro : Colors.white,
                      ),
                      Icon(Icons.arrow_forward_rounded, size: 22, color: tinta),
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(height: 12),
                  Text(
                    opcion.titulo,
                    style: TextStyle(color: tinta, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4),
                  ),
                  const SizedBox(height: 8),
                  Text(opcion.detalle, style: TextStyle(color: existencias ? Marca.verdeSuave : Marca.verde, fontSize: 13, height: 1.4)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Opcion {
  const _Opcion(this.icono, this.titulo, this.detalle, this.ir);

  final IconData icono;
  final String titulo;
  final String detalle;
  final VoidCallback ir;
}

// ─── Existencias ───

class PantallaExistencias extends StatefulWidget {
  const PantallaExistencias({super.key});

  @override
  State<PantallaExistencias> createState() => _PantallaExistenciasState();
}

class _PantallaExistenciasState extends State<PantallaExistencias> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();
  List<Map<String, dynamic>> _almacenes = const [];
  String? _almacen;

  Future<List<Map<String, dynamic>>> _cargar() async {
    final api = apiDe(context);
    if (_almacenes.isEmpty) {
      final a = (await api.get('/almacenes') as List).cast<Map<String, dynamic>>().where((x) => x['activo'] != false).toList();
      if (mounted) setState(() => _almacenes = a);
    }
    final r = await api.get('/inventario/existencias', {'almacenId': _almacen}) as List;
    return r.cast<Map<String, dynamic>>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            IconoModulo(icono: Icons.inventory_2_outlined, etiqueta: 'modulo-existencias', color: Marca.oro),
            SizedBox(width: 12),
            Flexible(child: Text('Existencias')),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_almacenes.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: DropdownButtonFormField<String?>(
                initialValue: _almacen,
                decoration: const InputDecoration(labelText: 'Almacén'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos')),
                  for (final a in _almacenes) DropdownMenuItem(value: a['id'] as String, child: Text('${a['nombre']}')),
                ],
                onChanged: (v) {
                  setState(() => _almacen = v);
                  _vista.currentState?.recargar();
                },
              ),
            ),
          Expanded(
            child: VistaAsync<List<Map<String, dynamic>>>(
              key: _vista,
              cargar: _cargar,
              builder: (context, lista, recargar) => lista.isEmpty
                  ? const Mensaje(icono: Icons.inventory_2_outlined, texto: 'No hay productos activos.')
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        for (final p in lista)
                          _TarjetaExistencia(
                            p: p,
                            onTap: () async {
                              await Navigator.push(context, MaterialPageRoute(builder: (_) => _LotesProducto(producto: p)));
                              recargar();
                            },
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaExistencia extends StatelessWidget {
  const _TarjetaExistencia({required this.p, this.onTap});

  final Map<String, dynamic> p;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final alertas = [
      if (p['stockBajo'] == true) const Etiqueta('Stock bajo', color: Marca.tomate),
      if (aInt(p['paquetesVencidos']) > 0) Etiqueta('${p['paquetesVencidos']} vencidos', color: Marca.tomate),
      if (aInt(p['paquetesPorVencer']) > 0) Etiqueta('${p['paquetesPorVencer']} por vencer', color: Etiqueta.deEstado('PENDIENTE')),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${p['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text('${p['codigo']} · ${p['categoria']}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${p['paquetes']} paq.',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Marca.verde),
                    ),
                    Text(
                      '${p['unidades']} u.${p['litros'] != null ? ' · ${litros(p['litros'])}' : ''}',
                      style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                    ),
                  ],
                ),
              ],
            ),
            if (alertas.isNotEmpty) ...[const SizedBox(height: 8), Wrap(spacing: 6, runSpacing: 6, children: alertas)],
          ],
        ),
      ),
    );
  }
}

/// Lotes de un producto con acciones de ajuste y reproceso.
class _LotesProducto extends StatelessWidget {
  const _LotesProducto({required this.producto});

  final Map<String, dynamic> producto;

  @override
  Widget build(BuildContext context) {
    final u = usuarioDe(context);
    final lotes = (producto['lotes'] as List? ?? const []).cast<Map<String, dynamic>>();
    return Scaffold(
      appBar: AppBar(title: Text('${producto['nombre']}')),
      body: lotes.isEmpty
          ? const Mensaje(icono: Icons.inventory_2_outlined, texto: 'Sin lotes con saldo.')
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final l in lotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Bloque(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('${l['codigo']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              ),
                              Text(
                                '${l['paquetes']} paq.',
                                style: const TextStyle(fontWeight: FontWeight.w800, color: Marca.verde),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text('Vence: ${dia(l['fechaVencimiento'])}', style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                              const SizedBox(width: 8),
                              if (l['vencido'] == true) const Etiqueta('Vencido', color: Marca.tomate),
                              if (l['porVencer'] == true) Etiqueta('${l['diasParaVencer']} días', color: Etiqueta.deEstado('PENDIENTE')),
                            ],
                          ),
                          if (u.puedeAlguno(const ['inventario.ajustar', 'reproceso.crear'])) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (u.puede('inventario.ajustar'))
                                  OutlinedButton.icon(
                                    onPressed: () => _ajustar(context, l),
                                    icon: const Icon(Icons.tune, size: 18),
                                    label: const Text('Ajustar'),
                                  ),
                                if (u.puede('reproceso.crear'))
                                  OutlinedButton.icon(
                                    onPressed: () => _reprocesar(context, l),
                                    icon: const Icon(Icons.recycling, size: 18),
                                    label: const Text('Reproceso'),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _ajustar(BuildContext context, Map<String, dynamic> lote) async {
    var cantidad = 0;
    var sumar = false;
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text('Ajustar ${lote['codigo']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Quitar')),
                  ButtonSegment(value: true, label: Text('Agregar')),
                ],
                selected: {sumar},
                onSelectionChanged: (s) => set(() => sumar = s.first),
              ),
              const SizedBox(height: 12),
              Center(
                child: Contador(valor: cantidad, max: sumar ? null : aInt(lote['paquetes']), onChanged: (v) => set(() => cantidad = v)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: motivo,
                decoration: const InputDecoration(labelText: 'Motivo *'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Si no puede aprobarlo usted, queda pendiente para el Administrador.',
                style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: cantidad == 0 ? null : () => Navigator.pop(c, true), child: const Text('Enviar')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await ejecutar(
      context,
      () => apiDe(context).post('/ajustes', {
        'loteId': lote['loteId'],
        'almacenId': lote['almacenId'],
        'paquetes': sumar ? cantidad : -cantidad,
        'motivo': motivo.text.trim(),
      }),
      exito: 'Ajuste registrado',
    );
  }

  Future<void> _reprocesar(BuildContext context, Map<String, dynamic> lote) async {
    var cantidad = 0;
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text('Reproceso ${lote['codigo']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Los paquetes salen del inventario para reprocesar el aceite.', style: TextStyle(color: Marca.tintaSuave)),
              const SizedBox(height: 12),
              Center(
                child: Contador(valor: cantidad, max: aInt(lote['paquetes']), onChanged: (v) => set(() => cantidad = v)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: motivo,
                decoration: const InputDecoration(labelText: 'Motivo *'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: cantidad == 0 ? null : () => Navigator.pop(c, true), child: const Text('Registrar')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await ejecutar(
      context,
      () => apiDe(
        context,
      ).post('/reprocesos', {'loteId': lote['loteId'], 'almacenId': lote['almacenId'], 'paquetes': cantidad, 'motivo': motivo.text.trim()}),
      exito: 'Reproceso registrado',
    );
  }
}

// ─── Ajustes ───

class PantallaAjustes extends StatefulWidget {
  const PantallaAjustes({super.key});

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  final _vista = GlobalKey<VistaAsyncState<List<Map<String, dynamic>>>>();
  String _estado = '';

  @override
  Widget build(BuildContext context) {
    const filtros = {'': 'Todos', 'PENDIENTE': 'Pendientes', 'APROBADO': 'Aprobados', 'RECHAZADO': 'Rechazados'};
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes de inventario')),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              children: [
                for (final f in filtros.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(f.value),
                      selected: _estado == f.key,
                      onSelected: (_) {
                        setState(() => _estado = f.key);
                        _vista.currentState?.recargar();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: VistaAsync<List<Map<String, dynamic>>>(
              key: _vista,
              cargar: () async {
                final r = await apiDe(context).get('/ajustes', {'estado': _estado, 'porPagina': 100}) as Map<String, dynamic>;
                return (r['datos'] as List).cast<Map<String, dynamic>>();
              },
              builder: (context, lista, _) => lista.isEmpty
                  ? const Mensaje(icono: Icons.rule_folder_outlined, texto: 'No hay ajustes.')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                      children: [
                        for (final a in lista)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Bloque(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${a['lote']?['producto']?['nombre']} · ${a['lote']?['codigo']}',
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        Text('${a['motivo']}', style: const TextStyle(fontSize: 13)),
                                        Text(
                                          '${a['solicitante']?['nombre'] ?? ''} · ${fechaHora(a['creadoEn'])}',
                                          style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${aInt(a['paquetes']) > 0 ? '+' : ''}${a['paquetes']} paq.',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: aInt(a['paquetes']) > 0 ? Marca.verdeVivo : Marca.tomate,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Etiqueta('${a['estado']}'.toLowerCase(), color: Etiqueta.deEstado('${a['estado']}')),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
