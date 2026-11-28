import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

const _mesesEs = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

const _diasSemanaEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

String _presentacionProducto(Map<String, dynamic> p) {
  final cont = aNum(p['contenidoPorUnidad']);
  final u = '${p['unidadMedida'] ?? 'U'}'.trim();
  return cont > 0 ? '${_num(cont)} $u' : u;
}

String _nombreProducto(Map<String, dynamic> p) {
  final nombre = '${p['nombre'] ?? ''}'.trim();
  final pres = _presentacionProducto(p);
  if (pres.isEmpty || nombre.toLowerCase().contains(pres.toLowerCase())) return nombre;
  return '$nombre · $pres';
}

bool _tieneReceta(Map<String, dynamic> p) => ((p['receta'] as List?) ?? const []).isNotEmpty;

/// Convierte un ISO timestamp a clave de fecha local "YYYY-MM-DD".
String _claveFechaLocal(dynamic iso) {
  final t = '${iso ?? ''}';
  final d = DateTime.tryParse(t)?.toLocal();
  if (d != null) return diaApi(d);
  return t.length >= 10 ? t.substring(0, 10) : '';
}

// ─── Historial de producciones con vista Calendario ───

class PantallaProduccion extends StatefulWidget {
  const PantallaProduccion({super.key});

  @override
  State<PantallaProduccion> createState() => _PantallaProduccionState();
}

class _PantallaProduccionState extends State<PantallaProduccion> {
  late DateTime _mes;
  String? _diaSeleccionado;
  List<Map<String, dynamic>> _listaMes = const [];
  bool _cargando = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final ahora = DateTime.now();
    _mes = DateTime(ahora.year, ahora.month);
    _diaSeleccionado = diaApi(ahora);
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargarMes(autoSeleccionarDia: true));
  }

  Future<void> _cargarMes({bool autoSeleccionarDia = false}) async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final primero = DateTime(_mes.year, _mes.month, 1);
      final ultimo = DateTime(_mes.year, _mes.month + 1, 0);
      final r = await apiDe(context).get('/producciones', {
        'desde': diaApi(primero),
        'hasta': diaApi(ultimo),
        'porPagina': 200,
      }) as Map<String, dynamic>;
      final datos = (r['datos'] as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _listaMes = datos;
        _cargando = false;
        if (autoSeleccionarDia) {
          final hoyClave = diaApi(DateTime.now());
          final esMesActual = _mes.year == DateTime.now().year && _mes.month == DateTime.now().month;
          final tieneHoy = datos.any((p) => _claveFechaLocal(p['fecha']) == hoyClave);
          if (esMesActual && tieneHoy) {
            _diaSeleccionado = hoyClave;
          } else if (datos.isNotEmpty) {
            _diaSeleccionado = _claveFechaLocal(datos.first['fecha']);
          } else if (esMesActual) {
            _diaSeleccionado = hoyClave;
          } else {
            _diaSeleccionado = null;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _cargando = false;
      });
    }
  }

  void _cambiarMes(int delta) {
    setState(() {
      _mes = DateTime(_mes.year, _mes.month + delta);
      _diaSeleccionado = null;
    });
    _cargarMes(autoSeleccionarDia: true);
  }

  /// Abre un selector de año y mes para saltar directo sin usar las flechas.
  Future<void> _elegirMesAnio() async {
    final elegido = await showDialog<DateTime>(
      context: context,
      builder: (_) => _SelectorMesAnio(inicial: _mes),
    );
    if (elegido == null || !mounted) return;
    if (elegido.year == _mes.year && elegido.month == _mes.month) return;
    setState(() {
      _mes = DateTime(elegido.year, elegido.month);
      _diaSeleccionado = null;
    });
    _cargarMes(autoSeleccionarDia: true);
  }

  void _irAHoy() {
    final ahora = DateTime.now();
    final mismoMes = _mes.year == ahora.year && _mes.month == ahora.month;
    setState(() {
      _mes = DateTime(ahora.year, ahora.month);
      _diaSeleccionado = diaApi(ahora);
    });
    if (!mismoMes) _cargarMes(autoSeleccionarDia: false);
  }

  @override
  Widget build(BuildContext context) {
    final puedeCrear = usuarioDe(context).puede('produccion.crear');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Producción'),
        actions: [
          IconButton(
            tooltip: 'Ir a hoy',
            onPressed: _irAHoy,
            icon: const Icon(Icons.today_outlined),
          ),
          IconButton(
            tooltip: 'Recargar',
            onPressed: () => _cargarMes(autoSeleccionarDia: false),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: puedeCrear
          ? FloatingActionButton.extended(
              onPressed: () async {
                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NuevaProduccion()));
                if (ok == true) _cargarMes(autoSeleccionarDia: true);
              },
              icon: const Icon(Icons.add),
              label: const Text('Nueva producción'),
            )
          : null,
      body: _cuerpo(),
    );
  }

  Widget _cuerpo() {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Mensaje(
        icono: Icons.error_outline,
        texto: '$_error',
        accion: FilledButton.tonalIcon(
          onPressed: () => _cargarMes(autoSeleccionarDia: false),
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      );
    }

    final porDia = <String, List<Map<String, dynamic>>>{};
    var totalPaqMes = 0;
    var totalLitrosMes = 0.0;
    for (final p in _listaMes) {
      final c = _claveFechaLocal(p['fecha']);
      (porDia[c] ??= []).add(p);
      if (p['estado'] != 'ANULADA') {
        totalPaqMes += aInt(p['paquetes']);
        totalLitrosMes += aNum(p['litrosEnvasados']);
      }
    }

    final visibles = _diaSeleccionado == null ? _listaMes : (porDia[_diaSeleccionado!] ?? const []);

    return RefreshIndicator(
      onRefresh: () => _cargarMes(autoSeleccionarDia: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
        children: [
          _calendario(porDia, totalPaqMes, totalLitrosMes),
          const SizedBox(height: 10),
          _barraFiltroDia(visibles),
          const SizedBox(height: 8),
          if (visibles.isEmpty)
            Bloque(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(children: [
                const Icon(Icons.event_busy_outlined, size: 34, color: Marca.tintaSuave),
                const SizedBox(height: 8),
                Text(
                  _diaSeleccionado != null
                      ? 'No hay producciones registradas el ${dia(_diaSeleccionado)}.'
                      : 'No hay producciones registradas en ${_mesesEs[_mes.month - 1]} ${_mes.year}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Marca.tintaSuave),
                ),
                if (_diaSeleccionado != null && _listaMes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _diaSeleccionado = null),
                    icon: const Icon(Icons.calendar_view_month_outlined, size: 18),
                    label: Text('Ver todas las del mes (${_listaMes.length})'),
                  ),
                ],
              ]),
            )
          else
            for (final p in visibles) _tarjetaProduccion(p),
        ],
      ),
    );
  }

  Widget _calendario(Map<String, List<Map<String, dynamic>>> porDia, int totalPaqMes, double totalLitrosMes) {
    final primerDiaSemana = DateTime(_mes.year, _mes.month, 1).weekday; // 1 = Lunes .. 7 = Domingo
    final diasEnMes = DateTime(_mes.year, _mes.month + 1, 0).day;
    final celdasVaciasInicio = primerDiaSemana - 1;
    final totalCeldas = ((celdasVaciasInicio + diasEnMes + 6) ~/ 7) * 7;
    final hoyClave = diaApi(DateTime.now());

    return Bloque(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // ── Navegación de mes ──
        Row(children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _cambiarMes(-1),
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Mes anterior',
          ),
          Expanded(
            child: Column(children: [
              Semantics(
                button: true,
                label: 'Elegir mes y año',
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _elegirMesAnio,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        '${_mesesEs[_mes.month - 1]} ${_mes.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Marca.verde),
                      ),
                      const Icon(Icons.arrow_drop_down, color: Marca.verde),
                    ]),
                  ),
                ),
              ),
              Text(
                '${_listaMes.length} reg. · $totalPaqMes paq.${totalLitrosMes > 0 ? ' · ${litros(totalLitrosMes)}' : ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Marca.tintaSuave),
              ),
            ]),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _cambiarMes(1),
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Mes siguiente',
          ),
        ]),
        const SizedBox(height: 6),
        // ── Cabecera Lun..Dom ──
        Row(children: [
          for (final d in _diasSemanaEs)
            Expanded(
              child: Text(
                d,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Marca.tintaSuave),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        // ── Cuadrícula de días ──
        for (var fila = 0; fila < totalCeldas ~/ 7; fila++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: Builder(builder: (_) {
                    final idx = fila * 7 + col;
                    final numDia = idx - celdasVaciasInicio + 1;
                    if (numDia < 1 || numDia > diasEnMes) return const SizedBox(height: 44);
                    final fecha = DateTime(_mes.year, _mes.month, numDia);
                    final clave = diaApi(fecha);
                    final regs = porDia[clave] ?? const [];
                    final tieneProd = regs.isNotEmpty;
                    final paqDia = regs.where((r) => r['estado'] != 'ANULADA').fold<int>(0, (a, r) => a + aInt(r['paquetes']));
                    final seleccionado = _diaSeleccionado == clave;
                    final esHoy = clave == hoyClave;

                    Color fondo = Colors.transparent;
                    Color colorTexto = Marca.tinta;
                    Border? borde;

                    if (seleccionado) {
                      fondo = Marca.verde;
                      colorTexto = Colors.white;
                    } else if (tieneProd) {
                      fondo = Marca.verdeSuave;
                      colorTexto = Marca.verde;
                      borde = Border.all(color: Marca.verde.withValues(alpha: 0.45));
                    } else if (esHoy) {
                      borde = Border.all(color: Marca.oro, width: 1.6);
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() {
                          _diaSeleccionado = _diaSeleccionado == clave ? null : clave;
                        }),
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: fondo,
                            borderRadius: BorderRadius.circular(10),
                            border: borde,
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(
                              '$numDia',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: tieneProd || seleccionado || esHoy ? FontWeight.w800 : FontWeight.w500,
                                color: colorTexto,
                                height: 1.1,
                              ),
                            ),
                            if (tieneProd) ...[
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: seleccionado ? Marca.oro : Marca.verde,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  paqDia > 0 ? '${paqDia}p' : '${regs.length}r',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: seleccionado ? Marca.tinta : Colors.white,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ],
                          ]),
                        ),
                      ),
                    );
                  }),
                ),
            ]),
          ),
      ]),
    );
  }

  Widget _barraFiltroDia(List<Map<String, dynamic>> visibles) {
    final paq = visibles.where((r) => r['estado'] != 'ANULADA').fold<int>(0, (a, r) => a + aInt(r['paquetes']));
    final lts = visibles.where((r) => r['estado'] != 'ANULADA').fold<double>(0, (a, r) => a + aNum(r['litrosEnvasados']));
    return Row(children: [
      const Icon(Icons.event_note_outlined, size: 18, color: Marca.verde),
      const SizedBox(width: 6),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            _diaSeleccionado != null ? 'Producción del ${dia(_diaSeleccionado)}' : 'Todo ${_mesesEs[_mes.month - 1]} ${_mes.year}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Marca.verde),
          ),
          if (visibles.isNotEmpty)
            Text(
              '${visibles.length} registro(s) · $paq paq.${lts > 0 ? ' · ${litros(lts)}' : ''}',
              style: const TextStyle(fontSize: 12, color: Marca.tintaSuave),
            ),
        ]),
      ),
      if (_diaSeleccionado != null)
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => setState(() => _diaSeleccionado = null),
          icon: const Icon(Icons.calendar_view_month_outlined, size: 16),
          label: const Text('Ver mes', style: TextStyle(fontSize: 12.5)),
        ),
    ]);
  }

  Widget _tarjetaProduccion(Map<String, dynamic> p) {
    final upp = aInt(p['producto']?['unidadesPorPaquete']);
    final paq = aInt(p['paquetes']);
    final uni = aInt(p['unidades']);
    final eti = aInt(p['etiquetadas']);
    final lts = aNum(p['litrosEnvasados']);
    final mermaLts = aNum(p['mermaLitros']);
    final danadas = aInt(p['botellasDanadas']);
    final esIngresoDirecto = lts == 0 && mermaLts == 0 && danadas == 0 && paq > 0 && upp > 0 && uni == paq * upp && eti == paq * upp;
    final h = hora(p['fecha']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloque(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${p['producto']?['nombre'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            if (p['estado'] == 'ANULADA')
              const Etiqueta('Anulada', color: Marca.tomate)
            else if (esIngresoDirecto)
              const Etiqueta('Comercializado', color: Marca.ambar),
          ]),
          Text(
            '${dia(_claveFechaLocal(p['fecha']))}${h.isNotEmpty ? ' $h' : ''} · ${p['responsable']?['nombre'] ?? ''}${p['lote'] != null ? ' · ${p['lote']['codigo']}' : ''}',
            style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          if (esIngresoDirecto)
            Wrap(spacing: 14, runSpacing: 4, children: [
              Text('$paq paq. ingresados', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('$uni unidades'),
            ])
          else
            Wrap(spacing: 14, runSpacing: 4, children: [
              if (uni > 0) Text('$uni llenadas'),
              if (eti > 0) Text('$eti etiquetadas'),
              if (paq > 0) Text('$paq paq.', style: const TextStyle(fontWeight: FontWeight.w700)),
              if (lts > 0) Text(litros(lts)),
              if (mermaLts > 0)
                Text('Merma aceite: ${litros(mermaLts)}', style: const TextStyle(color: Marca.ambar, fontSize: 13)),
              if (danadas > 0)
                Text('$danadas envases dañados', style: const TextStyle(color: Marca.tomate, fontSize: 13)),
            ]),
        ]),
      ),
    );
  }
}

// ─── Nueva producción ───

class _DatosIniciales {
  _DatosIniciales({required this.productos, required this.procesoPorProducto, required this.depositos});

  final List<Map<String, dynamic>> productos;
  final Map<String, Map<String, dynamic>> procesoPorProducto;
  final List<Map<String, dynamic>> depositos;
}

/// Pieza de la receta que puede sufrir merma (botella, tapa, argolla/collarín, etiqueta/pegatina, termo/térmico).
class _PiezaReceta {
  _PiezaReceta({required this.insumoId, required this.nombre, required this.unidad, required this.etapa});

  final String insumoId;
  final String nombre;
  final String unidad;
  final String etapa;

  bool get esEnvase {
    if (unidad != 'U') return false;
    final n = nombre.toLowerCase();
    return n.contains('botella') || n.contains('envase') || n.contains('bidón') || n.contains('bidon');
  }
}

class _Linea {
  _Linea(this.producto, Map<String, dynamic>? proceso)
      : antesSinEtiqueta = aInt(proceso?['sinEtiqueta']),
        antesEtiquetadas = aInt(proceso?['etiquetadas']),
        lotesEnProceso = ((proceso?['lotes'] as List?) ?? const []).cast<Map<String, dynamic>>(),
        esProducido = _tieneReceta(producto) {
    final receta = ((producto['receta'] as List?) ?? const []).cast<Map<String, dynamic>>();
    for (final r in receta) {
      final insumo = (r['insumo'] as Map?)?.cast<String, dynamic>();
      if (insumo == null) continue;
      if (insumo['esGranel'] == true) {
        usaAceiteGranel = true;
        continue;
      }
      piezas.add(
        _PiezaReceta(
          insumoId: '${insumo['id']}',
          nombre: '${insumo['nombre']}',
          unidad: '${insumo['unidad'] ?? 'U'}',
          etapa: '${r['etapa'] ?? 'EMBOTELLADO'}',
        ),
      );
    }
  }

  final Map<String, dynamic> producto;
  final int antesSinEtiqueta;
  final int antesEtiquetadas;
  final List<Map<String, dynamic>> lotesEnProceso;
  final bool esProducido;
  bool usaAceiteGranel = false;
  final List<_PiezaReceta> piezas = [];

  /// Mermas por `insumoId` (botellas, pegatinas/etiquetas, collarines/argollas, tapas, térmicos).
  final Map<String, int> mermasInsumo = {};

  /// Merma de aceite (en litros) anotada para esta presentación.
  final TextEditingController mermaAceiteCtrl = TextEditingController();

  bool verMermas = false;
  int unidades = 0;
  int etiquetadas = 0;
  int paquetes = 0;

  int get upp {
    final n = aInt(producto['unidadesPorPaquete']);
    return n > 0 ? n : 1;
  }

  String get nombreCategoria => '${producto['categoria']?['nombre'] ?? ''}'.trim();
  String get presentacion => _presentacionProducto(producto);
  String get tituloProducto => _nombreProducto(producto);

  double get mermaAceiteLitros => esProducido && usaAceiteGranel
      ? (double.tryParse(mermaAceiteCtrl.text.replaceAll(',', '.')) ?? 0)
      : 0;

  int get totalMermasPiezas => mermasInsumo.values.fold<int>(0, (a, b) => a + b);

  /// Para productos comercializados (no producidos, p. ej. detergentes): solo se anotan los paquetes que ingresan.
  void cambiarPaquetesComercializado(int v) {
    paquetes = v < 0 ? 0 : v;
    unidades = paquetes * upp;
    etiquetadas = unidades;
  }

  /// Al cambiar las botellas llenadas hoy: calcula automáticamente etiquetadas y divide en paquetes
  /// sumando las botellas que ya había en proceso.
  void cambiarUnidades(int v) {
    unidades = v < 0 ? 0 : v;
    etiquetadas = unidades + antesSinEtiqueta;
    paquetes = (etiquetadas + antesEtiquetadas) ~/ upp;
  }

  /// Al cambiar las botellas etiquetadas hoy: si supera las sin etiqueta disponibles, sube las llenadas;
  /// y recalcula automáticamente los paquetes armables.
  void cambiarEtiquetadas(int v) {
    etiquetadas = v < 0 ? 0 : v;
    if (etiquetadas > unidades + antesSinEtiqueta) {
      unidades = etiquetadas - antesSinEtiqueta;
    }
    paquetes = (etiquetadas + antesEtiquetadas) ~/ upp;
  }

  /// Al cambiar los paquetes armados: si se necesitan más botellas que las disponibles (incluyendo en proceso),
  /// calcula automáticamente cuántas etiquetar y llenar hoy; si son menos, el resto queda en proceso.
  void cambiarPaquetes(int v) {
    paquetes = v < 0 ? 0 : v;
    final necesariasEti = paquetes * upp;
    if (necesariasEti > etiquetadas + antesEtiquetadas) {
      etiquetadas = necesariasEti - antesEtiquetadas;
      if (etiquetadas > unidades + antesSinEtiqueta) {
        unidades = etiquetadas - antesSinEtiqueta;
      }
    }
  }

  /// Usa únicamente las botellas que ya estaban en proceso (sin llenar nuevas).
  void usarSoloEnProceso() {
    unidades = 0;
    etiquetadas = antesSinEtiqueta;
    paquetes = (etiquetadas + antesEtiquetadas) ~/ upp;
  }

  int get quedanSinEtiqueta => (unidades + antesSinEtiqueta) - etiquetadas;
  int get quedanEtiquetadas => (etiquetadas + antesEtiquetadas) - (paquetes * upp);

  String? get errorLocal {
    if (!esProducido) return null;
    if (quedanSinEtiqueta < 0) {
      return 'Faltan ${-quedanSinEtiqueta} botellas sin etiqueta (hay $antesSinEtiqueta en proceso + $unidades llenadas hoy).';
    }
    if (quedanEtiquetadas < 0) {
      return 'Para $paquetes paquetes se necesitan ${paquetes * upp} botellas etiquetadas y solo hay ${etiquetadas + antesEtiquetadas}.';
    }
    return null;
  }

  bool get vacia => unidades + etiquetadas + paquetes == 0;

  List<Map<String, dynamic>> get danos => !esProducido
      ? const []
      : [
          for (final p in piezas)
            if ((mermasInsumo[p.insumoId] ?? 0) > 0)
              {
                'insumoIds': [p.insumoId],
                'cantidad': mermasInsumo[p.insumoId]!,
                'envaseId': p.esEnvase ? p.insumoId : null,
              },
        ];

  Map<String, dynamic> get cuerpo => {
        'productoId': producto['id'],
        'unidades': unidades,
        'etiquetadas': etiquetadas,
        'paquetes': paquetes,
        if (danos.isNotEmpty) 'danos': danos,
      };

  void dispose() {
    mermaAceiteCtrl.dispose();
  }
}

class _Turril {
  _Turril(this.datos, double litros) : litros = TextEditingController(text: _num(litros));

  final Map<String, dynamic> datos;
  final TextEditingController litros;

  double get valor => double.tryParse(litros.text.replaceAll(',', '.')) ?? 0;
}

class NuevaProduccion extends StatefulWidget {
  const NuevaProduccion({super.key});

  @override
  State<NuevaProduccion> createState() => _NuevaProduccionState();
}

class _NuevaProduccionState extends State<NuevaProduccion> {
  final _lineas = <_Linea>[];
  final _obs = TextEditingController();
  final _mermaAceiteTotalCtrl = TextEditingController();
  Map<String, dynamic>? _previa;
  List<_Turril> _turriles = [];
  List<Map<String, dynamic>> _depositosDisponibles = const [];
  bool _calculando = false;

  @override
  void dispose() {
    _obs.dispose();
    _mermaAceiteTotalCtrl.dispose();
    for (final l in _lineas) {
      l.dispose();
    }
    for (final t in _turriles) {
      t.litros.dispose();
    }
    super.dispose();
  }

  Future<_DatosIniciales> _cargarInicial() async {
    final api = apiDe(context);
    final res = await Future.wait([
      api.get('/productos', {'activo': true}),
      api.get('/proceso'),
      api.get('/granel', {'estado': 'DISPONIBLES'}),
    ]);
    final productos = (res[0] as List).cast<Map<String, dynamic>>();
    final procesoLista = (res[1] as List).cast<Map<String, dynamic>>();
    final depositos = (res[2] as List).cast<Map<String, dynamic>>().where((d) => d['vencido'] != true && aNum(d['saldoLitros']) > 0).toList();
    final mapaProceso = <String, Map<String, dynamic>>{
      for (final p in procesoLista) '${p['productoId']}': p,
    };
    _depositosDisponibles = depositos;
    return _DatosIniciales(productos: productos, procesoPorProducto: mapaProceso, depositos: depositos);
  }

  void _cambio(VoidCallback f) => setState(() {
        f();
        _previa = null;
      });

  Future<void> _agregar(_DatosIniciales datos) async {
    final usados = _lineas.map((l) => l.producto['id']).toSet();
    final libres = datos.productos.where((p) => !usados.contains(p['id'])).toList();
    if (libres.isEmpty) return avisar(context, 'Ya agregó todos los productos');
    final p = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(shrinkWrap: true, children: [
        for (final p in libres)
          Builder(builder: (_) {
            final esProd = _tieneReceta(p);
            final cat = '${p['categoria']?['nombre'] ?? ''}'.trim();
            final proc = datos.procesoPorProducto['${p['id']}'];
            final sinEti = aInt(proc?['sinEtiqueta']);
            final eti = aInt(proc?['etiquetadas']);
            final enProc = esProd && (sinEti + eti > 0) ? ' · En proceso: $sinEti sin etiq., $eti etiq.' : '';
            final subtitulo = esProd
                ? '${cat.isNotEmpty ? '$cat · ' : ''}${p['unidadesPorPaquete']} botellas por paquete$enProc'
                : '${cat.isNotEmpty ? '$cat · ' : ''}${p['unidadesPorPaquete']} u. por paquete · Ingreso directo (no producido)';
            return ListTile(
              title: Text(_nombreProducto(p), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(subtitulo),
              trailing: Etiqueta(esProd ? 'Producción' : 'Comercializado', color: esProd ? Marca.verde : Marca.ambar),
              onTap: () => Navigator.pop(c, p),
            );
          }),
      ]),
    );
    if (p != null) {
      _cambio(() => _lineas.add(_Linea(p, datos.procesoPorProducto['${p['id']}'])));
    }
  }

  /// Reparte `litrosTotales` (envasado + merma de aceite) entre los turriles sugeridos / disponibles en orden FEFO.
  List<_Turril> _armarTurriles(List<Map<String, dynamic>> sugeridos, double litrosTotales) {
    final resultado = <_Turril>[];
    var falta = litrosTotales;
    final usados = <String>{};

    for (final s in sugeridos) {
      if (falta <= 0.0001) break;
      final id = '${s['depositoId']}';
      final saldo = aNum(s['saldoLitros']);
      final toma = falta < saldo ? falta : saldo;
      if (toma > 0) {
        resultado.add(_Turril(s, (toma * 100).round() / 100));
        usados.add(id);
        falta -= toma;
      }
    }

    if (falta > 0.0001) {
      for (final d in _depositosDisponibles) {
        if (falta <= 0.0001) break;
        final id = '${d['id']}';
        if (usados.contains(id)) continue;
        final saldo = aNum(d['saldoLitros']);
        final toma = falta < saldo ? falta : saldo;
        if (toma > 0) {
          resultado.add(
            _Turril({
              'depositoId': id,
              'numero': d['numero'],
              'fechaVencimiento': d['fechaVencimiento'],
              'saldoLitros': saldo,
            }, (toma * 100).round() / 100),
          );
          usados.add(id);
          falta -= toma;
        }
      }
    }
    return resultado;
  }

  /// Cuando el usuario modifica el campo de merma de aceite (L) en el resumen de aceite,
  /// ajusta los litros sacados de los turriles para que sean `litrosNecesarios + merma`.
  void _aplicarMermaAceite(double necesarios, String textoMerma) {
    final merma = double.tryParse(textoMerma.replaceAll(',', '.')) ?? 0;
    final objetivo = necesarios + (merma < 0 ? 0 : merma);
    final sugeridos = ((_previa?['turrilesSugeridos'] as List?) ?? const []).cast<Map<String, dynamic>>();
    for (final t in _turriles) {
      t.litros.dispose();
    }
    setState(() {
      _turriles = _armarTurriles(sugeridos, objetivo);
    });
  }

  Future<void> _calcular() async {
    if (_lineas.isEmpty || _lineas.any((l) => l.vacia)) {
      return avisar(context, 'Indique la cantidad de cada producto agregado', error: true);
    }
    final conErr = _lineas.where((l) => l.errorLocal != null).toList();
    if (conErr.isNotEmpty) {
      return avisar(context, '${conErr.first.tituloProducto}: ${conErr.first.errorLocal}', error: true);
    }
    setState(() => _calculando = true);
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/producciones/vista-previa', {'lineas': [for (final l in _lineas) l.cuerpo]}),
    );
    if (!mounted) return;
    setState(() {
      _calculando = false;
      if (r == null) return;
      _previa = (r as Map).cast<String, dynamic>();
      final necesarios = aNum(_previa!['litrosNecesarios']);
      final mermaLineas = _lineas.fold<double>(0, (a, l) => a + (l.unidades > 0 ? l.mermaAceiteLitros : 0));
      _mermaAceiteTotalCtrl.text = mermaLineas > 0 ? _num(mermaLineas) : '0';
      for (final t in _turriles) {
        t.litros.dispose();
      }
      final sugeridos = (_previa!['turrilesSugeridos'] as List).cast<Map<String, dynamic>>();
      _turriles = _armarTurriles(sugeridos, necesarios + mermaLineas);
    });
  }

  Future<void> _registrar() async {
    final turriles = [
      for (final t in _turriles)
        if (t.valor > 0) {'depositoId': t.datos['depositoId'], 'litros': t.valor},
    ];
    final ok = await ejecutar(
      context,
      () => apiDe(context).post('/producciones', {
        'lineas': [for (final l in _lineas) l.cuerpo],
        'turriles': turriles,
        if (_obs.text.trim().isNotEmpty) 'observacion': _obs.text.trim(),
      }),
      exito: 'Producción registrada',
    );
    if (ok != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final previa = _previa;
    final errores = previa == null
        ? const <String>[]
        : [
            for (final l in (previa['lineas'] as List).cast<Map<String, dynamic>>())
              if (l['error'] != null) '${l['producto']?['nombre']}: ${l['error']}',
          ];
    final necesarios = previa == null ? 0.0 : aNum(previa['litrosNecesarios']);
    final usados = _turriles.fold<double>(0, (a, t) => a + t.valor);
    final alcanzaTurriles = necesarios == 0 || usados + 0.001 >= necesarios;
    final listo = previa != null &&
        errores.isEmpty &&
        previa['alcanzaInsumos'] == true &&
        previa['alcanzaGranel'] == true &&
        alcanzaTurriles;
    final hayProducidos = _lineas.isEmpty || _lineas.any((l) => l.esProducido);

    return Scaffold(
      appBar: AppBar(title: const Text('Nueva producción')),
      body: VistaAsync<_DatosIniciales>(
        cargar: _cargarInicial,
        builder: (context, datos, _) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
          const Text(
            'Agregue los productos a registrar. Los productos de planta muestran sus botellas en proceso y mermas; los productos comercializados (como detergentes) solo piden los paquetes que ingresan.',
            style: TextStyle(color: Marca.tintaSuave, fontSize: 13),
          ),
          const SizedBox(height: 10),
          for (final l in _lineas) l.esProducido ? _tarjetaLineaProducida(l) : _tarjetaLineaComercializada(l),
          if (_lineas.length < 10)
            OutlinedButton.icon(
              onPressed: () => _agregar(datos),
              icon: const Icon(Icons.add),
              label: const Text('Agregar producto'),
            ),
          if (previa != null) ..._resultado(previa, errores),
          const SizedBox(height: 12),
          TextField(controller: _obs, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
        ]),
      ),
      bottomNavigationBar: previa == null
          ? BarraAccion(
              texto: _calculando
                  ? 'Calculando…'
                  : hayProducidos
                      ? 'Calcular consumo y mermas'
                      : 'Verificar ingreso de paquetes',
              icono: Icons.calculate_outlined,
              onPressed: _lineas.isEmpty || _calculando ? null : _calcular,
            )
          : BarraAccion(texto: 'Registrar producción', icono: Icons.check, onPressed: listo ? _registrar : null),
    );
  }

  /// Tarjeta simple para productos que NO se producen en planta (p. ej. Detergentes).
  Widget _tarjetaLineaComercializada(_Linea l) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Bloque(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(
                      l.tituloProducto,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Marca.verde),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Etiqueta('Comercializado', color: Marca.ambar),
                ]),
                Text(
                  '${l.nombreCategoria.isNotEmpty ? '${l.nombreCategoria} · ' : ''}${l.upp} unidades de ${l.presentacion} por paquete',
                  style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                ),
              ]),
            ),
            IconButton(
              tooltip: 'Quitar',
              onPressed: () => _cambio(() {
                l.dispose();
                _lineas.remove(l);
              }),
              icon: const Icon(Icons.delete_outline, color: Marca.tomate),
            ),
          ]),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Marca.crema,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Marca.borde),
            ),
            child: const Row(children: [
              Icon(Icons.inventory_2_outlined, size: 17, color: Marca.ambar),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Producto no producido en planta: registre directamente los paquetes que ingresan al almacén (sin embotellado ni consumo de aceite).',
                  style: TextStyle(fontSize: 12, color: Marca.tinta),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 6),
          _FilaCantidad(
            'Paquetes a ingresar (${l.upp} u/paq.)',
            l.paquetes,
            (v) => _cambio(() => l.cambiarPaquetesComercializado(v)),
            subtitulo: l.paquetes > 0
                ? 'Ingresarán ${l.paquetes} paquetes (${l.unidades} unidades de ${l.presentacion})'
                : 'Indique la cantidad de paquetes cerrados',
          ),
        ]),
      ),
    );
  }

  /// Tarjeta completa para productos que SÍ se producen/envasan en planta (Aceite).
  Widget _tarjetaLineaProducida(_Linea l) {
    final tieneEnProceso = l.antesSinEtiqueta > 0 || l.antesEtiquetadas > 0;
    final err = l.errorLocal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Bloque(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.tituloProducto, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Marca.verde)),
                Text(
                  '${l.nombreCategoria.isNotEmpty ? '${l.nombreCategoria} · ' : ''}${l.upp} botellas por paquete',
                  style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                ),
              ]),
            ),
            IconButton(
              tooltip: 'Quitar',
              onPressed: () => _cambio(() {
                l.dispose();
                _lineas.remove(l);
              }),
              icon: const Icon(Icons.delete_outline, color: Marca.tomate),
            ),
          ]),
          const SizedBox(height: 8),
          // ── Botellas en proceso disponibles antes de hoy ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: tieneEnProceso ? Marca.oro.withValues(alpha: 0.18) : Marca.fondo,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tieneEnProceso ? Marca.oro : Marca.borde),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.liquor_outlined, size: 17, color: tieneEnProceso ? Marca.ambar : Marca.tintaSuave),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tieneEnProceso
                        ? 'En proceso: ${l.antesSinEtiqueta} sin etiqueta · ${l.antesEtiquetadas} etiquetadas'
                        : 'Sin botellas en proceso anteriores (0 sin etiqueta · 0 etiquetadas)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: tieneEnProceso ? Marca.tinta : Marca.tintaSuave,
                    ),
                  ),
                ),
                if (tieneEnProceso)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _cambio(l.usarSoloEnProceso),
                    child: const Text('Empaquetar esto', style: TextStyle(fontSize: 12)),
                  ),
              ]),
              if (l.lotesEnProceso.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  l.lotesEnProceso
                      .map((x) => '${x['codigo']}: ${x['sinEtiqueta']} sin etiq. / ${x['etiquetadas']} etiq.')
                      .join(' · '),
                  style: const TextStyle(fontSize: 11.5, color: Marca.tintaSuave),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 8),
          // ── Cantidades de producción con cálculo automático de paquetes ──
          _FilaCantidad(
            'Llenadas hoy (botellas)',
            l.unidades,
            (v) => _cambio(() => l.cambiarUnidades(v)),
            subtitulo: l.antesSinEtiqueta > 0 ? '+ ${l.antesSinEtiqueta} sin etiqueta en proceso = ${l.unidades + l.antesSinEtiqueta} disp.' : null,
          ),
          _FilaCantidad(
            'Etiquetadas hoy (botellas)',
            l.etiquetadas,
            (v) => _cambio(() => l.cambiarEtiquetadas(v)),
            subtitulo: l.antesEtiquetadas > 0 ? '+ ${l.antesEtiquetadas} etiquetadas en proceso = ${l.etiquetadas + l.antesEtiquetadas} disp.' : null,
          ),
          _FilaCantidad(
            'Paquetes armados (${l.upp} u/paq.)',
            l.paquetes,
            (v) => _cambio(() => l.cambiarPaquetes(v)),
            subtitulo: l.paquetes > 0 ? 'Equivale a ${l.paquetes * l.upp} botellas empaquetadas' : 'Se calcula automático al llenar o etiquetar',
          ),
          const SizedBox(height: 8),
          // ── Balance de cómo quedan las botellas en proceso ──
          if (err != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Marca.tomate.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
              child: Text(err, style: const TextStyle(color: Marca.tomate, fontSize: 12.5, fontWeight: FontWeight.w600)),
            )
          else if (!l.vacia)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: Marca.verdeSuave.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(6)),
              child: Text(
                'Quedan en proceso al terminar: ${l.quedanSinEtiqueta} sin etiqueta · ${l.quedanEtiquetadas} etiquetadas sueltas',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Marca.verde),
              ),
            ),
          const SizedBox(height: 8),
          // ── Mermas de insumos (botellas, pegatinas, collarines, térmicos) y aceite (L) ──
          if (l.piezas.isNotEmpty || l.usaAceiteGranel) ...[
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => l.verMermas = !l.verMermas),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Icon(
                    l.totalMermasPiezas > 0 || l.mermaAceiteLitros > 0 ? Icons.warning_amber_rounded : Icons.build_circle_outlined,
                    size: 18,
                    color: l.totalMermasPiezas > 0 || l.mermaAceiteLitros > 0 ? Marca.tomate : Marca.verde,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l.totalMermasPiezas > 0 || l.mermaAceiteLitros > 0
                          ? 'Mermas registradas (${l.totalMermasPiezas} pzas${l.mermaAceiteLitros > 0 ? ' · ${_num(l.mermaAceiteLitros)} L aceite' : ''})'
                          : 'Registrar mermas (pegatinas, collarines, botellas, térmicos${l.usaAceiteGranel ? ', aceite' : ''})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: l.totalMermasPiezas > 0 || l.mermaAceiteLitros > 0 ? Marca.tomate : Marca.verde,
                      ),
                    ),
                  ),
                  Icon(l.verMermas ? Icons.expand_less : Icons.expand_more, color: Marca.tintaSuave),
                ]),
              ),
            ),
            if (l.verMermas) ...[
              const Divider(height: 12),
              const Text(
                'Anote las piezas dañadas o perdidas durante la producción (se descuentan del inventario como merma):',
                style: TextStyle(fontSize: 12, color: Marca.tintaSuave),
              ),
              const SizedBox(height: 4),
              for (final p in l.piezas)
                _FilaCantidad(
                  'Merma · ${p.nombre}',
                  l.mermasInsumo[p.insumoId] ?? 0,
                  (v) => _cambio(() {
                    if (v <= 0) {
                      l.mermasInsumo.remove(p.insumoId);
                    } else {
                      l.mermasInsumo[p.insumoId] = v;
                    }
                  }),
                ),
              if (l.usaAceiteGranel)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Merma · Aceite (litros)'),
                        Text('Derrames o pérdida al embotellar', style: TextStyle(fontSize: 11.5, color: Marca.tintaSuave)),
                      ]),
                    ),
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: l.mermaAceiteCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(hintText: '0', suffixText: 'L', isDense: true),
                        onChanged: (_) => _cambio(() {}),
                      ),
                    ),
                  ]),
                ),
            ],
          ],
        ]),
      ),
    );
  }

  List<Widget> _resultado(Map<String, dynamic> p, List<String> errores) {
    final necesarios = aNum(p['litrosNecesarios']);
    final insumos = (p['insumos'] as List).cast<Map<String, dynamic>>();
    final lineasPrevia = (p['lineas'] as List).cast<Map<String, dynamic>>();
    final usados = _turriles.fold<double>(0, (a, t) => a + t.valor);
    final mermaAceite = ((usados - necesarios) * 100).round() / 100;
    final mapaEsProducido = {
      for (final l in _lineas) '${l.producto['id']}': l.esProducido,
    };

    return [
      for (final e in errores)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(e, style: const TextStyle(color: Marca.tomate, fontWeight: FontWeight.w600)),
        ),
      const Titulo('Resumen de lotes e ingreso al almacén'),
      Bloque(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final l in lineasPrevia) ...[
            Builder(builder: (_) {
              final idProd = '${l['producto']?['id'] ?? ''}';
              final esProd = mapaEsProducido[idProd] ?? true;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${l['producto']?['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                if (!esProd)
                  Text(
                    'Ingreso directo al almacén: ${l['paquetes']} paquetes (${l['unidades']} unidades)',
                    style: const TextStyle(fontSize: 12.5, color: Marca.verde, fontWeight: FontWeight.w600),
                  )
                else ...[
                  Text(
                    'Llenadas hoy: ${l['unidades']} u. · Etiquetadas hoy: ${l['etiquetadas']} u. · Empaquetadas: ${l['paquetes']} paq.',
                    style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                  ),
                  if (l['plan'] != null)
                    Text(
                      'En proceso antes: ${l['plan']['antes']['sinEtiqueta']} sin etiq. / ${l['plan']['antes']['etiquetadas']} etiq.  →  '
                      'Quedan: ${l['plan']['despues']['sinEtiqueta']} sin etiq. / ${l['plan']['despues']['etiquetadas']} etiq.',
                      style: const TextStyle(fontSize: 12.5, color: Marca.verde, fontWeight: FontWeight.w600),
                    ),
                ],
                const SizedBox(height: 6),
              ]);
            }),
          ],
        ]),
      ),
      if (necesarios > 0) ...[
        const Titulo('Aceite y merma (litros)'),
        Bloque(
          child: Column(children: [
            Dato('Aceite en botellas (envasado)', '${litros(necesarios)} · ${p['vistaNecesaria']?['texto'] ?? ''}', fuerte: true),
            Dato('Disponible en turriles', litros(p['litrosDisponibles']),
                color: p['alcanzaGranel'] == true ? null : Marca.tomate),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                const Expanded(
                  child: Text('Merma de aceite (litros)', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _mermaAceiteTotalCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    textAlign: TextAlign.right,
                    decoration: const InputDecoration(suffixText: 'L', isDense: true),
                    onChanged: (v) => _aplicarMermaAceite(necesarios, v),
                  ),
                ),
              ]),
            ),
            Dato(
              'Total sacado de turriles',
              litros(usados),
              fuerte: true,
              color: usados + 0.001 < necesarios ? Marca.tomate : Marca.verde,
            ),
            if (mermaAceite < 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Faltan ${litros(-mermaAceite)} por asignar desde los turriles.',
                  style: const TextStyle(color: Marca.tomate, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              )
            else if (mermaAceite > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Se registrará una merma de aceite de ${litros(mermaAceite)}.',
                  style: const TextStyle(color: Marca.ambar, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            if (_turriles.isNotEmpty) const Divider(height: 20),
            for (final t in _turriles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Turril ${t.datos['numero']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('Saldo ${litros(t.datos['saldoLitros'])} · vence ${dia(t.datos['fechaVencimiento'])}',
                          style: const TextStyle(color: Marca.tintaSuave, fontSize: 12.5)),
                    ]),
                  ),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: t.litros,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(suffixText: 'L', isDense: true),
                      onChanged: (_) => setState(() {
                        final nuevoUsado = _turriles.fold<double>(0, (a, x) => a + x.valor);
                        final nuevaMerma = ((nuevoUsado - necesarios) * 100).round() / 100;
                        _mermaAceiteTotalCtrl.text = nuevaMerma > 0 ? _num(nuevaMerma) : '0';
                      }),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
      ],
      if (insumos.isNotEmpty) ...[
        const Titulo('Insumos y mermas a descontar'),
        Bloque(
          child: Column(children: [
            for (final l in lineasPrevia)
              for (final i in ((l['insumos'] as List?) ?? const []).cast<Map<String, dynamic>>())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                          '${l['producto']?['nombre']} · Uso: ${_num(aNum(i['cantidadTeorica']))}'
                          '${aNum(i['cantidadDanada']) > 0 ? ' + Merma: ${_num(aNum(i['cantidadDanada']))}' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: aNum(i['cantidadDanada']) > 0 ? Marca.tomate : Marca.tintaSuave,
                          ),
                        ),
                      ]),
                    ),
                    Text(
                      '${_num(aNum(i['cantidadTeorica']) + aNum(i['cantidadDanada']))} ${i['unidad']}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ]),
                ),
            const Divider(height: 16),
            for (final i in insumos)
              Dato(
                'Total ${i['nombre']}',
                '${_num(aNum(i['cantidad']))} de ${_num(aNum(i['disponible']))} ${i['unidad']}',
                color: i['alcanza'] == true ? null : Marca.tomate,
                fuerte: true,
              ),
          ]),
        ),
        if (p['alcanzaInsumos'] != true)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('No alcanzan los insumos marcados en rojo.', style: TextStyle(color: Marca.tomate)),
          ),
      ],
    ];
  }
}

class _FilaCantidad extends StatelessWidget {
  const _FilaCantidad(this.etiqueta, this.valor, this.onChanged, {this.subtitulo});

  final String etiqueta;
  final int valor;
  final ValueChanged<int> onChanged;
  final String? subtitulo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(etiqueta, style: const TextStyle(fontWeight: FontWeight.w500)),
              if (subtitulo != null)
                Text(subtitulo!, style: const TextStyle(fontSize: 11.5, color: Marca.tintaSuave)),
            ]),
          ),
          Contador(valor: valor, onChanged: onChanged),
        ]),
      );
}

// ─── Botellas en proceso ───

class PantallaProceso extends StatelessWidget {
  const PantallaProceso({super.key});

  @override
  Widget build(BuildContext context) {
    final puedeBaja = usuarioDe(context).puede('produccion.crear');
    return Scaffold(
      appBar: AppBar(title: const Text('Botellas en proceso')),
      body: VistaAsync<List<Map<String, dynamic>>>(
        cargar: () async => ((await apiDe(context).get('/proceso')) as List).cast<Map<String, dynamic>>(),
        builder: (context, lista, recargar) {
          final conSaldo = lista.where((p) => aInt(p['sinEtiqueta']) + aInt(p['etiquetadas']) > 0).toList();
          if (conSaldo.isEmpty) return const Mensaje(icono: Icons.liquor_outlined, texto: 'No hay botellas en proceso.');
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final p in conSaldo) ...[
              Titulo('${p['nombre']}'),
              for (final l in (p['lotes'] as List).cast<Map<String, dynamic>>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Bloque(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${l['codigo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${l['sinEtiqueta']} sin etiqueta · ${l['etiquetadas']} etiquetadas',
                              style: const TextStyle(color: Marca.tintaSuave, fontSize: 13)),
                        ]),
                      ),
                      if (puedeBaja)
                        TextButton(
                          onPressed: () async {
                            if (await _baja(context, l)) recargar();
                          },
                          child: const Text('Dar de baja'),
                        ),
                    ]),
                  ),
                ),
            ],
          ]);
        },
      ),
    );
  }

  Future<bool> _baja(BuildContext context, Map<String, dynamic> lote) async {
    var estado = aInt(lote['sinEtiqueta']) > 0 ? 'SIN_ETIQUETA' : 'ETIQUETADA';
    var unidades = 0;
    final motivo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final max = aInt(estado == 'SIN_ETIQUETA' ? lote['sinEtiqueta'] : lote['etiquetadas']);
        return AlertDialog(
          title: Text('Baja · ${lote['codigo']}'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'SIN_ETIQUETA', label: Text('Sin etiqueta')),
                ButtonSegment(value: 'ETIQUETADA', label: Text('Etiquetadas')),
              ],
              selected: {estado},
              onSelectionChanged: (s) => set(() {
                estado = s.first;
                unidades = 0;
              }),
            ),
            const SizedBox(height: 12),
            Center(child: Contador(valor: unidades, max: max, onChanged: (v) => set(() => unidades = v))),
            const SizedBox(height: 12),
            TextField(controller: motivo, decoration: const InputDecoration(labelText: 'Motivo * (rota, derramada…)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: unidades == 0 ? null : () => Navigator.pop(c, true), child: const Text('Dar de baja')),
          ],
        );
      }),
    );
    if (ok != true || !context.mounted) return false;
    final r = await ejecutar(
      context,
      () => apiDe(context).post('/proceso/bajas', {
        'loteId': lote['loteId'],
        'estado': estado,
        'unidades': unidades,
        'motivo': motivo.text.trim(),
      }),
      exito: 'Baja registrada',
    );
    return r != null;
  }
}

/// Diálogo para elegir año (flechas) y mes (cuadrícula). Devuelve el primer día del mes elegido.
class _SelectorMesAnio extends StatefulWidget {
  const _SelectorMesAnio({required this.inicial});

  final DateTime inicial;

  @override
  State<_SelectorMesAnio> createState() => _SelectorMesAnioState();
}

class _SelectorMesAnioState extends State<_SelectorMesAnio> {
  late int _anio = widget.inicial.year;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      title: Row(children: [
        IconButton(
          onPressed: () => setState(() => _anio--),
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Año anterior',
        ),
        Expanded(
          child: Text(
            '$_anio',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, color: Marca.verde),
          ),
        ),
        IconButton(
          onPressed: _anio >= hoy.year + 1 ? null : () => setState(() => _anio++),
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Año siguiente',
        ),
      ]),
      content: SizedBox(
        width: 320,
        child: GridView.count(
          shrinkWrap: true,
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.2,
          children: [
            for (var m = 1; m <= 12; m++)
              Builder(builder: (_) {
                final actual = _anio == widget.inicial.year && m == widget.inicial.month;
                final esHoy = _anio == hoy.year && m == hoy.month;
                final nombre = _mesesEs[m - 1];
                return actual
                    ? FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Marca.verde, padding: EdgeInsets.zero),
                        onPressed: () => Navigator.pop(context, DateTime(_anio, m)),
                        child: Text(nombre.substring(0, 3)),
                      )
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: Marca.verde,
                          side: BorderSide(
                            color: esHoy ? Marca.oro : Marca.verde.withValues(alpha: 0.3),
                            width: esHoy ? 1.6 : 1,
                          ),
                        ),
                        onPressed: () => Navigator.pop(context, DateTime(_anio, m)),
                        child: Text(nombre.substring(0, 3), semanticsLabel: '$nombre $_anio'),
                      );
              }),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, DateTime(hoy.year, hoy.month)),
          child: const Text('Mes actual'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      ],
    );
  }
}
