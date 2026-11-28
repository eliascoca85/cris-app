import 'package:flutter/material.dart';

import '../tema.dart';
import 'comunes.dart';

/// Un producto que se puede elegir en paquetes.
class OpcionProducto {
  const OpcionProducto({required this.id, required this.nombre, this.disponible, this.detalle});

  final String id;
  final String nombre;

  /// Máximo de paquetes (null = sin límite).
  final int? disponible;
  final String? detalle;
}

/// Lista de productos con un contador de paquetes cada uno. [cantidades] se modifica en el lugar.
class ListaCantidades extends StatefulWidget {
  const ListaCantidades({
    super.key,
    required this.opciones,
    required this.cantidades,
    this.onChanged,
  });

  final List<OpcionProducto> opciones;
  final Map<String, int> cantidades;
  final VoidCallback? onChanged;

  @override
  State<ListaCantidades> createState() => _ListaCantidadesState();
}

class _ListaCantidadesState extends State<ListaCantidades> {
  @override
  Widget build(BuildContext context) {
    if (widget.opciones.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No hay productos disponibles.', style: TextStyle(color: Marca.tintaSuave)),
      );
    }
    return Column(
      children: [
        for (final o in widget.opciones)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Bloque(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final descripcion = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.nombre,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      if (o.detalle != null || o.disponible != null)
                        Text(
                          [
                            if (o.disponible != null) 'Disponible: ${o.disponible} paq.',
                            ?o.detalle,
                          ].join(' · '),
                          style: const TextStyle(fontSize: 12.5, color: Marca.tintaSuave),
                        ),
                    ],
                  );
                  final contador = Contador(
                    valor: widget.cantidades[o.id] ?? 0,
                    max: o.disponible,
                    onChanged: (v) {
                      setState(
                        () => v == 0 ? widget.cantidades.remove(o.id) : widget.cantidades[o.id] = v,
                      );
                      widget.onChanged?.call();
                    },
                  );
                  if (constraints.maxWidth < 380 ||
                      MediaQuery.textScalerOf(context).scale(14) > 20) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        descripcion,
                        const SizedBox(height: 12),
                        Align(alignment: Alignment.centerRight, child: contador),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: descripcion),
                      const SizedBox(width: 16),
                      contador,
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// `[{productoId, paquetes}]` sin ceros.
List<Map<String, dynamic>> itemsDe(Map<String, int> cantidades) => [
  for (final e in cantidades.entries)
    if (e.value > 0) {'productoId': e.key, 'paquetes': e.value},
];
