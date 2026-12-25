import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un error que ya trae escrito qué pasó y qué hacer.
class ErrorParaMostrar implements Exception {
  const ErrorParaMostrar(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

const mensajeSinConexion =
    'No hay conexión con internet. Revisa tu señal e inténtalo de nuevo.';

bool esFalloDeConexion(Object error) =>
    error is TimeoutException ||
    error is http.ClientException ||
    error is AuthRetryableFetchException ||
    // SocketException y HandshakeException son de dart:io, que no existe en web
    error.runtimeType.toString().contains('SocketException') ||
    error.runtimeType.toString().contains('HandshakeException');

/// Convierte cualquier error en una frase sencilla.
String mensajeDeError(Object error) {
  if (error is ErrorParaMostrar) return error.mensaje;
  if (esFalloDeConexion(error)) return mensajeSinConexion;

  if (error is AuthException) {
    if (error.code == 'invalid_credentials' ||
        error.message.toLowerCase().contains('invalid login')) {
      return 'El correo o la contraseña no coinciden. Revísalos e inténtalo de nuevo.';
    }
    if (error.code == 'over_request_rate_limit' || error.statusCode == '429') {
      return 'Hubo muchos intentos seguidos. Espera un momento e inténtalo de nuevo.';
    }
    if (error is AuthSessionMissingException) return _sesionVencida;
    return 'No se pudo entrar. Inténtalo de nuevo en un momento.';
  }

  if (error is PostgrestException) {
    switch (error.code) {
      case '23505':
        return 'Ya existe uno igual. Usa otro nombre.';
      case '42501':
        return 'Tu cuenta no tiene permiso para esto. Cierra sesión y vuelve a '
            'entrar; si sigue igual, falta correr la migración 0002 en Supabase.';
      case 'PGRST301' || 'PGRST303' || '401':
        return _sesionVencida;
      case 'PGRST202' || 'PGRST205' || '42P01' || '42883':
        return 'La base de datos está incompleta. Corre las migraciones 0001 y '
            '0002 en Supabase.';
      case 'P0001':
        return error.message;
    }
    return 'No se pudo completar. Inténtalo de nuevo. (Detalle: ${error.message})';
  }
  return 'Algo salió mal. Inténtalo de nuevo.';
}

const _sesionVencida =
    'Tu sesión venció. Cierra sesión en Ajustes y vuelve a entrar.';
