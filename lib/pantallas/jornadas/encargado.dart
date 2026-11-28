import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../widgets/comunes.dart';

/// El almacenero elige al encargado de aperturas: el único vendedor que abre jornadas (la suya y las de los demás)
/// sin esperar al almacén. Elegir a otro le quita el permiso al anterior.
class PantallaEncargado extends StatefulWidget {
  const PantallaEncargado({super.key});

  @override
  State<PantallaEncargado> createState() => _PantallaEncargadoState();
}

class _PantallaEncargadoState extends State<PantallaEncargado> {
  final _vista = GlobalKey<VistaAsyncState<Map<String, dynamic>>>();
  String? _elegido;
  bool _cargado = false;

  Future<Map<String, dynamic>> _cargar() async {
    final r = await apiDe(context).get('/jornadas/encargado') as Map<String, dynamic>;
    if (!_cargado) {
      _elegido = (r['encargado'] as Map?)?['id'] as String?;
      _cargado = true;
    }
    return r;
  }

  Future<void> _guardar(Map<String, dynamic> datos, String? usuarioId) async {
    final actual = datos['encargado'] as Map?;
    final candidatos = (datos['candidatos'] as List).cast<Map<String, dynamic>>();
    final nombre = candidatos.where((c) => c['id'] == usuarioId).firstOrNull?['nombre'];
    final ok = await confirmar(
      context,
      usuarioId == null ? 'Quitar encargado' : 'Nombrar encargado',
      usuarioId == null
          ? 'Nadie podrá abrir jornadas sin el almacén.'
          : '$nombre podrá abrir las jornadas de todos los vendedores.'
                '${actual != null ? '\n${actual['nombre']} deja de ser encargado.' : ''}\n'
                'Los dos deben volver a iniciar sesión.',
      si: usuarioId == null ? 'Quitar' : 'Nombrar',
    );
    if (!ok || !mounted) return;
    final r = await ejecutar(
      context,
      () => apiDe(context).patch('/jornadas/encargado', {'usuarioId': usuarioId}),
      exito: usuarioId == null ? 'Ya no hay encargado' : '$nombre es el encargado',
    );
    if (r == null || !mounted) return;
    setState(() => _elegido = usuarioId);
    _vista.currentState?.recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Encargado de aperturas')),
      body: VistaAsync<Map<String, dynamic>>(
        key: _vista,
        cargar: _cargar,
        builder: (context, d, _) {
          final actual = d['encargado'] as Map?;
          final candidatos = (d['candidatos'] as List).cast<Map<String, dynamic>>();
          final cambia = _elegido != null && _elegido != actual?['id'];
          return Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Bloque(
                  child: Row(
                    children: [
                      Icon(
                        actual != null ? Icons.verified_user_outlined : Icons.person_off_outlined,
                        color: actual != null ? Marca.verde : Marca.tintaSuave,
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              actual != null ? '${actual['nombre']}' : 'Sin encargado',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Abre las jornadas de los vendedores y saca su producto. '
                              'Usted confirma después lo que sacó.',
                              style: TextStyle(color: Marca.tintaSuave, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Titulo('Elegir encargado'),
                if (candidatos.isEmpty)
                  const Bloque(
                    child: Text('No hay vendedores activos.', style: TextStyle(color: Marca.tintaSuave)),
                  )
                else
                  RadioGroup<String>(
                    groupValue: _elegido,
                    onChanged: (v) => setState(() => _elegido = v),
                    child: Bloque(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final c in candidatos)
                            RadioListTile<String>(
                              value: c['id'] as String,
                              title: Text('${c['nombre']}'),
                              subtitle: c['id'] == actual?['id'] ? const Text('Encargado actual') : null,
                            ),
                        ],
                      ),
                    ),
                  ),
                if (actual != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextButton.icon(
                      onPressed: () => _guardar(d, null),
                      icon: const Icon(Icons.person_remove_outlined, color: Marca.tomate),
                      label: const Text('Quitar encargado', style: TextStyle(color: Marca.tomate)),
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: BarraAccion(
              texto: 'Nombrar encargado',
              icono: Icons.check_rounded,
              onPressed: cambia ? () => _guardar(d, _elegido) : null,
            ),
          );
        },
      ),
    );
  }
}
