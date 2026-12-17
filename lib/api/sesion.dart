import 'package:flutter/foundation.dart';

import 'cliente_api.dart';

/// [sinConexion]: hay sesión guardada pero no se pudo renovar (sin red o servidor caído).
enum EstadoSesion { cargando, fuera, sinConexion, dentro }

class Usuario {
  Usuario.desde(Map<String, dynamic> m)
      : id = m['id'] as String,
        nombre = (m['nombre'] ?? '') as String,
        roles = List<String>.from(m['roles'] as List? ?? const []),
        permisos = Set<String>.from(m['permisos'] as List? ?? const []),
        debeCambiarPassword = m['debeCambiarPassword'] == true;

  final String id;
  final String nombre;
  final List<String> roles;
  final Set<String> permisos;
  final bool debeCambiarPassword;

  bool puede(String permiso) => permisos.contains(permiso);
  bool puedeAlguno(Iterable<String> p) => p.any(permisos.contains);

  /// Vendedor o distribuidor sin permiso de operar a nombre de otros:
  /// la API solo le devuelve sus propias jornadas y ventas.
  bool get esVendedor =>
      roles.isNotEmpty &&
      roles.every((r) => r == 'VENDEDOR' || r == 'DISTRIBUIDOR' || r == 'ENCARGADO') &&
      !puede('operaciones.a_nombre_de');

  /// Encargado de aperturas: abre jornadas de los vendedores sin el almacén; el almacén lo confirma después.
  bool get autoservicio => puede('jornadas.autoabrir') && !puede('jornadas.gestionar');

  String get rolPrincipal {
    const nombres = {
      'ADMINISTRADOR': 'Administrador',
      'SOCIO': 'Socio',
      'ALMACENERO': 'Almacenero',
      'VENDEDOR': 'Vendedor',
      'DISTRIBUIDOR': 'Distribuidor',
      'ENCARGADO': 'Encargado',
    };
    return roles.map((r) => nombres[r] ?? r).join(' · ');
  }
}

/// Estado de la sesión: login (canal APP), renovación al abrir la app,
/// cambio obligatorio de contraseña y cierre.
class Sesion extends ChangeNotifier {
  Sesion(this.api) {
    api.alExpirar = () {
      if (estado == EstadoSesion.dentro) _salir('Su sesión expiró. Ingrese nuevamente.');
    };
  }

  final ClienteApi api;
  EstadoSesion estado = EstadoSesion.cargando;
  Usuario? usuario;
  String? aviso;

  bool puede(String permiso) => usuario?.puede(permiso) ?? false;

  /// Al abrir la app: si hay refresh guardado, se renueva la sesión.
  Future<void> iniciar() async {
    if (estado == EstadoSesion.sinConexion) _set(EstadoSesion.cargando);
    if (await api.leerRefreshGuardado() == null) return _set(EstadoSesion.fuera);
    try {
      final r = await api.renovar();
      if (r == null) return _set(EstadoSesion.fuera);
      usuario = Usuario.desde(r['usuario'] as Map<String, dynamic>);
      _set(EstadoSesion.dentro);
    } on ApiError catch (e) {
      if (e.status == 401) {
        // La sesión venció o la cerraron: el token ya se borró
        aviso = null;
        return _set(EstadoSesion.fuera);
      }
      // Sin red se conserva la sesión y se ofrece reintentar, en vez de pedir la contraseña
      aviso = e.texto;
      _set(EstadoSesion.sinConexion);
    }
  }

  /// Desde la pantalla sin conexión: entrar con otro usuario (descarta la sesión guardada).
  Future<void> usarOtroUsuario() => _salir(null);

  Future<void> ingresar(String usuarioTexto, String password) async {
    final r = await api.post('/auth/login', {'usuario': usuarioTexto.trim(), 'password': password, 'canal': 'APP'})
        as Map<String, dynamic>;
    await api.guardarSesion(access: r['accessToken'] as String, refresh: r['refreshToken'] as String);
    usuario = Usuario.desde(r['usuario'] as Map<String, dynamic>);
    aviso = null;
    _set(EstadoSesion.dentro);
  }

  /// Pide el correo con el enlace para crear una nueva contraseña. Devuelve el mensaje
  /// del servidor, que no revela si la cuenta existe.
  Future<String> solicitarRecuperacion(String identificador) async {
    final r = await api.post('/auth/recuperar', {'identificador': identificador.trim()}) as Map<String, dynamic>;
    return r['mensaje'] as String;
  }

  Future<void> cambiarPassword(String actual, String nueva) async {
    final r = await api.post('/auth/cambiar-password', {
      'actual': actual,
      'nueva': nueva,
      if (api.refreshToken != null) 'refreshToken': api.refreshToken,
    }) as Map<String, dynamic>;
    await api.guardarSesion(access: r['accessToken'] as String);
    usuario = Usuario.desde(r['usuario'] as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> cerrar() async {
    try {
      await api.post('/auth/logout', {'refreshToken': api.refreshToken});
    } catch (_) {
      // Aunque falle la red, la sesión local se borra igual
    }
    await _salir(null);
  }

  Future<void> _salir(String? mensaje) async {
    await api.borrarSesion();
    usuario = null;
    aviso = mensaje;
    _set(EstadoSesion.fuera);
  }

  void _set(EstadoSesion e) {
    estado = e;
    notifyListeners();
  }
}
