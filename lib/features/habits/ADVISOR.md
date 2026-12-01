# Base del asesor de hábitos

## Alcance

- Chat de orientación general, sin acceso al perfil ni a los hábitos registrados.
- Sin herramientas para modificar hábitos, puntos o rachas.
- Los mensajes existen solo en el estado del modal. Cerrar el modal o terminar
  la aplicación descarta la conversación.
- Se envían la pregunta y como máximo los tres intercambios anteriores.
- No se guardan conversaciones en PostgreSQL, preferencias ni registros del
  servicio. OpenRouter puede aplicar su propia política de retención.

## Contrato

`POST /api/habits/advisor`

```json
{
  "question": "¿Cómo retomo mi rutina?",
  "history": [
    {"role": "user", "content": "Quiero empezar el hábito de leer"},
    {"role": "assistant", "content": "Empieza con un párrafo después de cenar"}
  ]
}
```

La pregunta admite hasta 800 caracteres. `history` es opcional y contiene como
máximo seis mensajes alternados, empezando por `user` y terminando en `assistant`.
Solo se aceptan esos dos roles; los campos adicionales no se reenvían al modelo.
La respuesta contiene `reply` (hasta 1200 caracteres) y `source`:

- `openrouter_habits`: respuesta generada mediante OpenRouter.
- `habits_local_guidance`: guía de texto predefinida, sin generación de IA.
- `habits_scope_redirect`: orientación para volver al ámbito del asesor.

Las guías sin IA incluyen `fallback_reason`: `not_configured` si no se configuró
una clave (o se desactivó la IA) y `provider_unavailable` si el proveedor falló
o devolvió una respuesta inválida. El cliente diferencia ambas situaciones.

## Prueba local sin servicios externos

Desde la raíz, iniciar el backend en modo demostración:

```bash
npm --prefix backend run habits:demo
```

En otra terminal, ejecutar Flutter apuntando solo este asesor al backend local:

```bash
flutter run -d linux --dart-define=HABITS_ADVISOR_BASE_URL=http://127.0.0.1:3000/api
```

En el emulador Android se utiliza `10.0.2.2` en lugar de `127.0.0.1`. Un dispositivo
físico necesita una dirección accesible de la computadora y la configuración de
red de su plataforma. Los demás módulos conservan sus direcciones actuales.

El modo demostración desactiva toda llamada a OpenRouter y usa datos en memoria,
aunque existan claves o una dirección de PostgreSQL en el entorno. No hace falta
una cuenta de IA para probar apertura, consultas, seguimiento y cierre.

## Preparado para añadir la clave después

1. Utilizar `backend/.env`, que está excluido de Git. Si no existe en otra
   computadora, crearlo tomando `backend/.env.example` como referencia.
2. Añadir la clave real a `HABITS_OPENROUTER_API_KEY`. No incluirla en Flutter,
   commits ni documentación.
3. Opcionalmente, indicar el modelo en `HABITS_OPENROUTER_MODEL`.
4. Detener el backend anterior y arrancar desde la raíz:

   ```bash
   npm --prefix backend run habits:dev
   ```

5. Ejecutar Flutter con la dirección local indicada arriba.

`habits:dev` sigue sin conectar a PostgreSQL. Solo consulta la IA si hay una
clave configurada. Cambiar `.env` requiere reiniciar el backend; no hay que
modificar el código del chat.

Hábitos puede usar variables propias sin alterar el asesor financiero. Si
`HABITS_OPENROUTER_API_KEY` no existe, se usa `OPENROUTER_API_KEY`. Si existe
pero está vacía, no se usa la clave compartida. El modelo usa primero
`HABITS_OPENROUTER_MODEL`, después `OPENROUTER_MODEL` y por último el modelo
predeterminado del servicio existente. `HABITS_AI_ENABLED=false` desactiva la IA.
Las claves de ejemplo que empiezan por `your_`, `replace_`, `tu_` o `pega_` no
se consideran configuradas.

En Vercel o Render, configurar esas mismas variables en el servicio del backend
y desplegar el endpoint nuevo. Se mantiene `node server.js` como arranque de
producción; los scripts `habits:demo` y `habits:dev` son solo para pruebas locales.
Sin `HABITS_ADVISOR_BASE_URL`, Flutter conserva la URL de producción de la app.

## Límites iniciales

La llamada al proveedor tiene un límite de ocho segundos; el cliente espera
hasta doce segundos.

Esta base limita la concurrencia a cuatro consultas por instancia del servidor;
no equivale a una cuota por usuario ni a un limitador distribuido. Antes de
publicarla se deben revisar controles de abuso, costes, respuestas fuera de tema
y el comportamiento real del modelo. Las instrucciones del sistema no garantizan
por sí solas que una IA nunca responda fuera de ámbito.

El endpoint nuevo debe desplegarse para utilizar la dirección de producción.
Hasta entonces, el cliente informa si el servidor todavía no lo ofrece.
