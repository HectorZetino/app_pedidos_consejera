# Usar Supabase más adelante

Sirve si algún día el teléfono y la web deben ver los mismos datos. El código
sigue en la app, apagado: se enciende al compilar con `config.json`. Pide correo y
contraseña y necesita internet.

1. Crea un proyecto en supabase.com.
2. En **SQL Editor**, ejecuta en orden los tres archivos de `supabase/migrations`:
   `0001_inicial.sql`, `0002_permisos_y_ajustes.sql` y `0003_fechas_previstas.sql`. No ejecutes ahí nada de
   `supabase/pruebas/`.
3. En **Authentication > Users**, crea los usuarios. Cada cuenta ve solo sus datos.
   Desactiva el registro de cuentas nuevas.
4. Copia `config.example.json` como `config.json` y pon la URL y la clave
   **publishable** (o anon). Nunca la `service_role`: la app la rechaza.
5. Corre con:

   ```bash
   flutter run -d chrome --dart-define-from-file=config.json
   ```

El respaldo de la versión local usa las mismas columnas que estas tablas, así que
los datos se podrían pasar, pero ese traslado no está programado.

La migración 0001 es la del plano sin cambios. La 0002 agrega los permisos que
Supabase exige desde 2026 para que la app lea las tablas, y hace que guardar un
pedido dos veces no lo duplique. La 0003 agrega las fechas previstas de llegada y
entrega.

## Probar las cuentas en un Postgres local vacío

```bash
createdb prueba_pedidos
psql -d prueba_pedidos -f supabase/pruebas/00_supabase_simulado.sql
psql -d prueba_pedidos -f supabase/migrations/0001_inicial.sql
psql -d prueba_pedidos -f supabase/migrations/0002_permisos_y_ajustes.sql
psql -d prueba_pedidos -f supabase/migrations/0003_fechas_previstas.sql
psql -d prueba_pedidos -f supabase/pruebas/casos_saldos.sql
```
