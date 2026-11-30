import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comunes.dart';

/// Lo que el usuario llenó en [FormCobro].
class DatosCobro {
  String metodo = 'EFECTIVO';
  final monto = TextEditingController();
  final observacion = TextEditingController();

  /// QR: nombre de quien hizo el depósito; el Administrador lo busca en el extracto.
  final titular = TextEditingController();

  double? get montoNum => double.tryParse(monto.text.replaceAll(',', '.'));

  void dispose() {
    monto.dispose();
    observacion.dispose();
    titular.dispose();
  }

  /// Valida y arma el cuerpo para la API. Devuelve null y avisa si falta algo.
  Map<String, dynamic>? armar(BuildContext context, {required double maximo}) {
    // A centavos, como lo guarda el servidor: 0,004 no es un cobro y 30,004 no supera un saldo de 30
    final crudo = montoNum;
    final m = crudo == null ? null : double.parse(crudo.toStringAsFixed(2));
    if (m == null || m <= 0) {
      avisar(context, 'Indique el monto cobrado', error: true);
      return null;
    }
    if (m > maximo + 0.001) {
      avisar(context, 'El monto supera el saldo (${bs(maximo)})', error: true);
      return null;
    }
    final qr = metodo == 'QR';
    if (qr && titular.text.trim().length < 3) {
      avisar(context, 'Escriba el nombre del titular del depósito QR', error: true);
      return null;
    }
    return {
      'metodo': metodo,
      'monto': m,
      if (qr) 'titularPago': titular.text.trim(),
      if (!qr && observacion.text.trim().isNotEmpty) 'observacion': observacion.text.trim(),
    };
  }
}

/// Método (efectivo / QR), monto y, para QR, el QR de la empresa y el titular del depósito.
class FormCobro extends StatefulWidget {
  const FormCobro({super.key, required this.datos, this.onChanged});

  final DatosCobro datos;
  final VoidCallback? onChanged;

  @override
  State<FormCobro> createState() => _FormCobroState();
}

class _FormCobroState extends State<FormCobro> {
  static Future<Map<String, dynamic>>? _config;
  static DateTime? _configHasta;

  @override
  void initState() {
    super.initState();
    // El QR de pago se renueva cada pocos minutos: si el administrador lo cambia, el vendedor no debe
    // seguir mostrando el de la cuenta anterior hasta reiniciar la app
    final ahora = DateTime.now();
    if (_config == null || _configHasta == null || ahora.isAfter(_configHasta!)) {
      _configHasta = ahora.add(const Duration(minutes: 5));
      _config = apiDe(context).get('/configuracion').then((r) => (r as Map).cast<String, dynamic>()).catchError((_) {
        _config = null;
        return <String, dynamic>{};
      });
    }
  }

  void _cambio(VoidCallback f) {
    setState(f);
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.datos;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'EFECTIVO', label: Text('Efectivo'), icon: Icon(Icons.payments_outlined)),
          ButtonSegment(value: 'QR', label: Text('QR'), icon: Icon(Icons.qr_code_2)),
        ],
        selected: {d.metodo},
        onSelectionChanged: (s) => _cambio(() => d.metodo = s.first),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: d.monto,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: const InputDecoration(labelText: 'Monto (Bs)', prefixText: 'Bs '),
        onChanged: (_) => widget.onChanged?.call(),
      ),
      if (d.metodo == 'QR') ...[
        const SizedBox(height: 12),
        FutureBuilder<Map<String, dynamic>>(
          future: _config,
          builder: (context, s) {
            final url = s.data?['qrPagoUrl'] as String?;
            if (url == null || url.isEmpty) return const SizedBox.shrink();
            return OutlinedButton.icon(
              onPressed: () => _mostrarQr(context, url, s.data?['qrPagoTitular'] as String?),
              icon: const Icon(Icons.qr_code_2),
              label: const Text('Mostrar QR de pago al cliente'),
            );
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: d.titular,
          maxLength: 120,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Titular del depósito *',
            helperText: 'Nombre de la persona que pagó, como figura en su banco',
            counterText: '',
          ),
          onChanged: (_) => widget.onChanged?.call(),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('El pago QR queda por verificar hasta que el Administrador lo confirme.',
              style: TextStyle(fontSize: 12.5, color: Marca.tintaSuave)),
        ),
      ],
    ]);
  }
}

void _mostrarQr(BuildContext context, String url, String? titular) {
  showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Pagar con QR'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.network(
          url,
          width: 280,
          errorBuilder: (_, _, _) => const Text('No se pudo cargar el QR.'),
          loadingBuilder: (_, w, p) => p == null ? w : const SizedBox(height: 280, child: Center(child: CircularProgressIndicator())),
        ),
        if (titular != null && titular.isNotEmpty) ...[const SizedBox(height: 8), Text(titular, textAlign: TextAlign.center)],
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Listo'))],
    ),
  );
}

/// Hoja para cobrar el saldo de una venta. Devuelve true si se registró.
Future<bool> cobrarVenta(BuildContext context, {required String ventaId, required double saldo}) async {
  final datos = DatosCobro()..monto.text = saldo.toStringAsFixed(2);
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(c).bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Cobrar · saldo ${bs(saldo)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          FormCobro(datos: datos),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              final cuerpo = datos.armar(c, maximo: saldo);
              if (cuerpo == null) return;
              final r = await ejecutar(c, () => apiDe(c).post('/ventas/$ventaId/cobros', cuerpo));
              if (r != null && c.mounted) Navigator.pop(c, true);
            },
            icon: const Icon(Icons.check),
            label: const Text('Registrar cobro'),
          ),
        ]),
      ),
    ),
  );
  if (ok == true && context.mounted) avisar(context, 'Cobro registrado');
  return ok == true;
}
