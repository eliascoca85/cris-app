import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

/// Error con el formato de la API: `{ error: { codigo, mensaje, detalle? } }`.
class ApiError implements Exception {
  ApiError(this.status, this.codigo, this.mensaje, [this.detalle]);

  final int status;
  final String codigo;
  final String mensaje;
  final dynamic detalle;

  /// Mensaje listo para mostrar, con los campos inválidos si los hay (400).
  String get texto {
    if (detalle is List && (detalle as List).isNotEmpty) {
      final campos = (detalle as List)
          .whereType<Map>()
          .map((d) => d['mensaje']?.toString())
          .whereType<String>()
          .toSet()
          .join('\n');
      if (campos.isNotEmpty) return campos;
    }
    return mensaje;
  }

  @override
  String toString() => texto;
}

/// Cliente de `/api/v1` para el canal APP: `Authorization: Bearer`,
/// refresh token rotativo en almacenamiento seguro y un reintento tras renovar.
class ClienteApi {
  ClienteApi();

  static const _claveRefresh = 'crisoy_refresh';

  /// Refresh que la app propone para la próxima rotación (ver [renovar]).
  static const _claveSiguiente = 'crisoy_refresh_siguiente';
  static const _espera = Duration(seconds: 30);

  final _almacen = const FlutterSecureStorage();
  final _http = http.Client();

  String? _access;
  String? _refresh;
  Future<bool>? _renovando;

  /// Claves de escrituras que quedaron sin respuesta (señal caída): si se reenvía exactamente lo mismo,
  /// se reutiliza la clave y el servidor devuelve lo ya guardado en vez de duplicar la venta o el cobro.
  final _pendientes = <String, ({String clave, DateTime hasta})>{};
  static const _clavePendiente = Duration(minutes: 15);
  final _azar = Random.secure();

  /// Se llama cuando la sesión ya no se puede renovar (expiró o fue cerrada).
  void Function()? alExpirar;

  String? get refreshToken => _refresh;

  Uri _uri(String ruta, [Map<String, dynamic>? consulta]) {
    final q = <String, String>{};
    consulta?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    return Uri.parse('$apiUrl/api/v1$ruta').replace(queryParameters: q.isEmpty ? null : q);
  }

  Map<String, String> get _cabeceras => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'x-dispositivo': 'app-${Platform.operatingSystem}',
        if (_access != null) 'Authorization': 'Bearer $_access',
      };

  // ─── Tokens ───

  Future<String?> leerRefreshGuardado() async {
    _refresh = await _almacen.read(key: _claveRefresh);
    return _refresh;
  }

  Future<void> guardarSesion({required String access, String? refresh}) async {
    _access = access;
    if (refresh != null) {
      _refresh = refresh;
      await _almacen.write(key: _claveRefresh, value: refresh);
      // Empieza una cadena nueva: el siguiente propuesto ya se usó (o era de otra sesión)
      await _almacen.delete(key: _claveSiguiente);
    }
  }

  Future<void> borrarSesion() async {
    _access = null;
    _refresh = null;
    await _almacen.delete(key: _claveRefresh);
    await _almacen.delete(key: _claveSiguiente);
  }

  /// 256 bits al azar en base64url sin relleno (43 caracteres), igual que los que genera el servidor.
  String _nuevoRefresh() => base64Url.encode(List.generate(32, (_) => _azar.nextInt(256))).replaceAll('=', '');

  /// Rota el refresh token. Varias llamadas a la vez comparten la misma renovación.
  ///
  /// La app propone el refresh siguiente y lo guarda antes de enviarlo. Si la respuesta se pierde
  /// (señal caída), el servidor ya rotó la sesión: el reintento manda el mismo par y recibe esa misma
  /// sesión, en vez de que el refresh viejo se tome como robado y se cierren todas las sesiones.
  Future<Map<String, dynamic>?> renovar() async {
    final r = _refresh;
    if (r == null) return null;
    var siguiente = await _almacen.read(key: _claveSiguiente);
    if (siguiente == null || siguiente == r) {
      siguiente = _nuevoRefresh();
      await _almacen.write(key: _claveSiguiente, value: siguiente);
    }
    try {
      final datos = await _enviar(
        'POST',
        '/auth/refresh',
        cuerpo: {'refreshToken': r, 'siguiente': siguiente},
        reintentar: false,
      );
      final m = datos as Map<String, dynamic>;
      await guardarSesion(access: m['accessToken'] as String, refresh: m['refreshToken'] as String);
      return m;
    } on ApiError catch (e) {
      if (e.status == 401) await borrarSesion();
      rethrow;
    }
  }

  Future<bool> _renovarUnaVez() {
    return _renovando ??= () async {
      try {
        return await renovar() != null;
      } on ApiError catch (e) {
        if (e.status == 401) return false;
        rethrow;
      } finally {
        _renovando = null;
      }
    }();
  }

  // ─── Pedidos ───

  Future<dynamic> get(String ruta, [Map<String, dynamic>? consulta]) => _enviar('GET', ruta, consulta: consulta);
  /// [espera]: tiempo máximo de respuesta, si la operación tarda más de lo normal (p. ej. la IA).
  Future<dynamic> post(String ruta, [Object? cuerpo, Duration? espera]) =>
      _escribir('POST', ruta, cuerpo ?? const {}, espera);
  Future<dynamic> patch(String ruta, Object cuerpo) => _escribir('PATCH', ruta, cuerpo, null);

  String _nuevaClave() => List.generate(16, (_) => _azar.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  /// Escrituras con Idempotency-Key: un reintento (automático o del usuario) nunca registra dos veces.
  Future<dynamic> _escribir(String metodo, String ruta, Object cuerpo, Duration? espera) async {
    final ahora = DateTime.now();
    _pendientes.removeWhere((_, p) => p.hasta.isBefore(ahora));
    // La ubicación no cuenta: el GPS puede llegar entre el primer envío y el reintento de la misma venta
    final base = cuerpo is Map ? (Map.of(cuerpo)..remove('latitud')..remove('longitud')) : cuerpo;
    final huella = '$metodo $ruta ${jsonEncode(base)}';
    final clave = _pendientes[huella]?.clave ?? _nuevaClave();
    try {
      for (var intento = 0;; intento++) {
        try {
          final r = await _enviar(metodo, ruta, cuerpo: cuerpo, espera: espera, clave: clave);
          _pendientes.remove(huella);
          return r;
        } on ApiError catch (e) {
          // El envío anterior con esta clave sigue procesándose en el servidor: se espera su resultado
          if (e.codigo == 'EN_PROCESO' && intento < 10) {
            await Future<void>.delayed(const Duration(milliseconds: 1500));
            continue;
          }
          rethrow;
        }
      }
    } on ApiError catch (e) {
      // Sin respuesta (o aún en proceso) no se sabe si se guardó: se recuerda la clave para el reintento
      if (e.status == 0 || e.status >= 500 || e.codigo == 'EN_PROCESO') {
        _pendientes[huella] = (clave: clave, hasta: DateTime.now().add(_clavePendiente));
      } else {
        _pendientes.remove(huella);
      }
      rethrow;
    }
  }

  Future<dynamic> _enviar(
    String metodo,
    String ruta, {
    Map<String, dynamic>? consulta,
    Object? cuerpo,
    bool reintentar = true,
    Duration? espera,
    String? clave,
  }) async {
    if (!apiConfigurada) {
      throw ApiError(0, 'SIN_CONFIGURAR', 'Falta la dirección del servidor (API_URL).');
    }
    final req = http.Request(metodo, _uri(ruta, consulta))..headers.addAll(_cabeceras);
    if (clave != null) req.headers['Idempotency-Key'] = clave;
    if (cuerpo != null && metodo != 'GET') req.body = jsonEncode(cuerpo);

    // En una escritura sin respuesta no se sabe si se guardó: reintentar es seguro (no se duplica)
    final aviso = clave != null ? ' Puede volver a intentarlo: no se registrará dos veces.' : '';
    http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(espera ?? _espera));
    } on TimeoutException {
      throw ApiError(0, 'SIN_CONEXION', 'El servidor tardó demasiado. Revise su conexión.$aviso');
    } on SocketException {
      throw ApiError(0, 'SIN_CONEXION', 'Sin conexión a internet.$aviso');
    } on http.ClientException {
      throw ApiError(0, 'SIN_CONEXION', 'No se pudo contactar al servidor.$aviso');
    }

    if (res.statusCode == 401 && reintentar && !ruta.startsWith('/auth/') && _refresh != null) {
      if (await _renovarUnaVez()) {
        return _enviar(metodo, ruta, consulta: consulta, cuerpo: cuerpo, reintentar: false, espera: espera, clave: clave);
      }
      alExpirar?.call();
    }

    final texto = utf8.decode(res.bodyBytes);
    final datos = texto.isEmpty ? null : _json(texto);
    if (res.statusCode >= 200 && res.statusCode < 300) return datos;

    final err = datos is Map ? datos['error'] : null;
    if (err is Map) {
      throw ApiError(res.statusCode, '${err['codigo'] ?? 'ERROR'}', '${err['mensaje'] ?? 'Error ${res.statusCode}'}', err['detalle']);
    }
    throw ApiError(res.statusCode, 'ERROR', 'Error del servidor (${res.statusCode}).');
  }

  dynamic _json(String t) {
    try {
      return jsonDecode(t);
    } catch (_) {
      return null;
    }
  }

  // ─── Imágenes: subida directa a Cloudinary con firma del servidor ───

  /// [tipo]: comprobante | cliente | producto | empresa. Devuelve la `secure_url`.
  Future<String> subirImagen(File archivo, String tipo) async {
    final firma = await post('/archivos/firma', {'tipo': tipo}) as Map<String, dynamic>;
    final campos = (firma['campos'] as Map).map((k, v) => MapEntry('$k', '$v'));
    final req = http.MultipartRequest('POST', Uri.parse(firma['url'] as String))
      ..fields.addAll(campos)
      ..files.add(await http.MultipartFile.fromPath('file', archivo.path));
    try {
      final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 90)));
      final datos = _json(utf8.decode(res.bodyBytes));
      if (res.statusCode == 200 && datos is Map && datos['secure_url'] is String) return datos['secure_url'] as String;
      final msg = datos is Map && datos['error'] is Map ? datos['error']['message'] : null;
      throw ApiError(res.statusCode, 'SUBIDA', 'No se pudo subir la imagen${msg != null ? ': $msg' : ''}.');
    } on TimeoutException {
      throw ApiError(0, 'SIN_CONEXION', 'La subida de la imagen tardó demasiado.');
    } on SocketException {
      throw ApiError(0, 'SIN_CONEXION', 'Sin conexión para subir la imagen.');
    }
  }
}
