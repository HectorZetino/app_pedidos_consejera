# Mis pedidos

- Lee `PLANO.md` (reglas) y `README.md` (estado y decisiones) antes de cambiar algo.
- Los datos viven en el equipo (`lib/datos/local`). La versión con Supabase está
  apagada en `lib/datos/supabase`; las dos cumplen la interfaz `Repositorio`.
- Las cuentas de saldos están solo en `lib/datos/local/calculos.dart`, iguales a las
  vistas SQL. Si cambia una regla: ahí, en una migración nueva y en las pruebas.
- El dinero se maneja en centavos enteros (`lib/nucleo/formatos.dart`).
- Si cambian las columnas guardadas, sube la versión del respaldo y sigue leyendo la anterior.
- Lo que crea registros recibe el `id` ya hecho, para que un reintento no duplique.
- El repositorio es público: nada de llaves, contraseñas ni datos de personas reales.
- Textos en español sencillo. Los errores dicen qué pasó y qué hacer.
- Antes de terminar: `flutter analyze` y `flutter test`.
