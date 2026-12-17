# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

Flutter (móvil primero; también compila para Windows/Linux/macOS/web). Confirmado por el usuario: el personal interno usa la app principalmente en teléfonos.

## Users

Personal interno de CRISOY en Bolivia: vendedores, repartidores y personal de almacén. Ingresan desde un teléfono durante su jornada en terreno.

## Product Purpose

CRISOY es la app interna de ventas, reparto (distribución) y almacén. Se autentica contra la API del backend CRISOY (`API_URL` vía `--dart-define`). El éxito es completar la tarea del día rápido y sin fricción: cobrar, repartir, mover stock.

## Operating Context

Flujo real: login con usuario/contraseña → si la contraseña es temporal, cambio obligatorio de contraseña → pantalla de inicio con las operaciones. Idioma español (es-BO). Sesión persistida con `flutter_secure_storage`.

## Capabilities and Constraints

- Login con usuario y contraseña; opción "ver contraseña".
- Cambio de contraseña con validación (mín. 8 caracteres, letras y números, distinta de la actual).
- Requiere compilar con `--dart-define=API_URL=https://…`; sin eso la app lo advierte en el login.
- Sin API no hay funcionalidad; el diseño no debe inventar pantallas que dependan de datos inexistentes.

## Brand Commitments

- Nombre: CRISOY.
- Paleta fijada por el usuario para la interfaz de autenticación: verde, blanco, amarillo y negro (constantes en `lib/tema.dart`: `verde 0xFF0D3B23`, `verdeVivo 0xFF17573A`, `oro 0xFFF5C211`, `tinta 0xFF1D2A20`, `crema`, `tomate` para errores).
- Logo existente: `assets/logo.webp` (usar tal cual).
- Estilo fijado por el usuario para el login: minimalista con neomorfismo elegante; fondo blanco claro (confirmado).

## Evidence on Hand

- Logo: `assets/logo.webp`.
- No hay otros assets gráficos ni testimonios; no fabricarlos.

## Product Principles

- La tarea primero: cada pantalla se diseña para completarse rápido con un pulgar en un teléfono.
- Estados claros sobre elegante: la belleza jamás esconde el foco, el error o la acción principal.
- La marca vive en detalles precisos: verde profundo, acentos oro discretos, negro como tinta.
- Español natural y directo, sin tecnicismos innecesarios.
