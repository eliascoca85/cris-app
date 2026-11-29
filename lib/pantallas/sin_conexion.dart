import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/sesion.dart';
import '../tema.dart';

/// Al abrir la app sin red: la sesión sigue guardada, solo falta conexión para renovarla.
class PantallaSinConexion extends StatelessWidget {
  const PantallaSinConexion({super.key});

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 56, color: Marca.verde),
                  const SizedBox(height: 16),
                  Text(
                    'Sin conexión',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Marca.tinta, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Su sesión sigue guardada. Revise los datos móviles o el wifi y vuelva a intentar; '
                    'no hace falta ingresar la contraseña.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Marca.tintaSuave),
                  ),
                  if (sesion.aviso != null) ...[
                    const SizedBox(height: 8),
                    Text(sesion.aviso!, textAlign: TextAlign.center, style: const TextStyle(color: Marca.ambar, fontSize: 13)),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: sesion.iniciar,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: sesion.usarOtroUsuario, child: const Text('Ingresar con otro usuario')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
