# Mis pedidos

- Lee `PLANO.md` (reglas) y `README.md` (estado y decisiones) antes de cambiar algo.
- Etapas 1 a 5 hechas. Falta la 6: APK firmado y web en GitHub Pages.
- Los saldos no se calculan en Flutter: salen de `v_pedidos`, `v_saldos` y `v_resumen`.
- El dinero se maneja en centavos enteros (`lib/nucleo/formatos.dart`).
- Cambios a la base: siempre en una migración nueva. Toda tabla, vista o función
  nueva necesita su `grant` a `authenticated`.
- Lo que crea registros recibe el `id` ya hecho, para que un reintento no duplique.
- Textos en español sencillo. Los errores dicen qué pasó y qué hacer.
- Antes de terminar: `flutter analyze` y `flutter test`.
