# CLAUDE.md: TriviaApp

Contexto para cualquier sesión de Claude que trabaje en este repositorio (por ejemplo, Claude Code o Claude en un editor).

## Forma de trabajo
- Todo se escribe en **español**, con un tono sencillo y directo.
- Se trabaja en iteraciones pequeñas: las reglas y los tipos de pregunta se van agregando con el tiempo. Cuando una regla no quede clara, pregunta antes de inventarla.
- **El repositorio es público.** No escribas nombres, correos, datos personales ni detalles de los aparatos o del trabajo de nadie, y tampoco notas sobre quién pidió qué. Aplica a código, documentación, archivos de ejemplo, commits y pull requests. Documenta la regla o la decisión, no la conversación.
- **Sin emojis ni emoticones** en la interfaz, el código, la documentación y los commits. Usa texto; si hace falta un ícono, que sea un SVG propio.
- El diseño visual es **original**. No copies el look de ningún programa de TV (nada de tablero azul con números dorados de Jeopardy). El estilo es de cartel de los 60 y 70, con arcos de colores (ver "Paletas").
- Aparatos: un iPad (presentador) y la tele (iPhone con AirPlay al Apple TV). No hay servidor propio.

## Estado actual (importante)
- **La app actual es la versión web, en `web/`.** Se desarrolla sin Mac, sin Swift Playgrounds (falla incluso con una app vacía: "Prewarm failed") y sin cuenta de desarrollador de pago. Todo tiene que ser **gratis**.
- La versión nativa (`Trivia.swiftpm/` y `docs/TriviaTodoEnUno.swift`) está en pausa y nunca ha corrido. No la mantengas en paralelo a menos que se pida.
- Las preguntas con imagen todavía **no están implementadas**: al cargar el Excel esas filas se omiten.

## App web: cómo funciona
- No hay paso de compilación: son HTML, CSS y JS sueltos. Las librerías vienen de CDN: PeerJS (conexión) y SheetJS (leer Excel).
- Se publica en GitHub Pages con `.github/workflows/pages.yml` (sube la carpeta `web/`). La dirección está en Settings > Pages del repositorio.
- **iPad:** `index.html` es el presentador. Se agrega a la pantalla de inicio.
- **Tele:** `tele.html?c=CÓDIGO` se abre en el iPhone, y el iPhone se duplica por AirPlay al Apple TV. Un navegador en la tele también sirve.
- **Conexión:** PeerJS/WebRTC. El presentador registra el id `trivia-tv-v1-<CÓDIGO>`, y la tele se conecta y recibe `audienceView()` en cada cambio y cada 3 s. Para probar en un mismo aparato también se usa BroadcastChannel. El servidor gratuito de PeerJS solo sirve para que los aparatos se encuentren.
- **Archivos:**
  - `store.js`: toda la lógica y las reglas; no dibuja nada. `audienceView()` arma lo que ve el público y **nunca incluye respuestas que no se hayan revelado**.
  - `audience.js`: dibuja la vista del público. La usan la tele y la miniatura del iPad, y escala con unidades `cqh`.
  - `host.js`: la vista del presentador y el panel del banco.
  - `bank.js`: lee el Excel.
  - `sync.js`: la conexión.
  - `fonts.js`: las fuentes de la tele (ver abajo).
  - `sample.js`: el juego de ejemplo.
- **Fuentes:** la combinación elegida es **Nomza** (títulos, categorías, números y respuesta revelada) con **Matuwa** (preguntas y nombres). Sus licencias no permiten publicar los archivos, así que **nunca los subas al repositorio** (`.gitignore` los excluye). Se escogen en el iPad con "Fuentes", se guardan en IndexedDB y viajan a la tele por PeerJS. `fonts.js` detecta los caracteres que faltan o que la demo sustituye por un aviso (en Matuwa, los números, ? y !), y esos se dibujan con la otra fuente.
- **Paletas:** son tres, `marino` (azul marino, rojo, naranja y mostaza), `verde-azulado` y `verde-hueso`, y se van turnando: cada juego nuevo (armar juego, juego de ejemplo o Reiniciar) usa la siguiente. También se pueden cambiar a mano en el iPad con "Colores". La paleta en uso viaja a la tele en `view.theme`. Los colores están en variables al inicio de `style.css`, y la lista y los arcos en `audience.js`. Reglas:
  - Números y texto claros sobre los colores vivos u oscuros; oscuros solo sobre mostaza, crema y hueso.
  - El tablero lleva un color por columna, igual en la tele y en el iPad. Las demás pantallas van limpias: fondo liso, tono neutro en las respuestas y un solo acento para el turno o el primer lugar.
  - Los arcos llevan un tono crema o neutro para que contrasten, y no estorban al texto (se achican en preguntas largas o con opciones).
- **Persistencia:** el estado del juego, el banco y el historial de preguntas usadas se guardan en `localStorage` del iPad.
- **Pruebas:** `node tests/store.test.js`. Córrelas después de cambiar reglas. El workflow también las corre antes de publicar.
- **Para probar la interfaz:** `python3 -m http.server` dentro de `web/` y abre `index.html`.
- **Botones físicos (futuro):** una placa ESP32 con 6 botones. Como Safari en iPad no tiene Web Bluetooth, lo más probable es que la ESP32 mande el orden por wifi (WebSocket). Esa entrada debe llegar a `store.enqueue(id)`.

## Reglas del juego
**Tablero**
- Son 5 categorías (columnas) por 5 niveles (filas). El nivel es la dificultad, y cada pregunta vale tantos puntos como su nivel (1 a 5).
- Todas las preguntas empiezan ocultas. Se abre una cuando un jugador dice la categoría y el nivel. En la tele la pregunta aparece a pantalla completa.
- **Toda pregunta se abre oculta** (normal, pistas y Ronda rápida): el presentador la lee en el iPad mientras la tele dice "Escuchen la pregunta…". Al tocar "Mostrar la pregunta en la tele" (`showQuestion`) aparece, arranca el reloj y ya se puede contestar. Antes de eso no se acepta a nadie en la fila, y `audienceView()` no manda ni la pregunta, ni las opciones, ni las pistas.
- Debajo del tablero hay una fila de **Ronda rápida**, una por categoría, así que son 5 por juego.
- Juegan de 1 a 6 jugadores (la Ronda rápida necesita al menos 2). Botones: Reiniciar, Terminar juego (muestra los resultados en la tele) y Volver a tabla.

**Turnos en una pregunta normal**
- Contesta el primero que presiona el botón. Si falla, sigue el segundo, y así hasta **5 personas en fila**.
- Cada turno tiene **30 segundos**. Si se acaba el tiempo, esa persona pierde el turno, pasa la siguiente y el reloj se reinicia. El reloj se ve en la tele.
- **Fallar no resta puntos**, solo pierdes el turno. Si nadie acierta, se muestra la respuesta y nadie gana puntos.
- Por ahora el presentador toca a los jugadores en el orden en que presionaron (`enqueue`) y luego marca Correcto o Incorrecto.
- En el iPad hay botones de Mostrar/Ocultar respuesta, Reiniciar tiempo y Volver a tabla.

**Ronda rápida (eliminación)**
- La pregunta siempre es del tipo "Menciona un (personaje, lugar, arma, cosa…) de X". Por ejemplo: "Menciona una habilidad de Kirby". La cantidad va con palabra, no con el número 1.
- Los jugadores van por turnos y cada uno dice una respuesta de la lista válida. **No se vale repetir.** Repetir, **pasar** o quedarse sin tiempo elimina al jugador.
- Puntos: el 1er eliminado gana 0, el 2do gana 1, y así sucesivamente. **El ganador se lleva tantos puntos como jugadores haya** (con 6 jugadores: 0, 1, 2, 3, 4 y 6; con 3 jugadores: 0, 1 y 3). La variante "siempre de 0 a 5" queda como posible ajuste opcional.
- En el iPad se ve la lista completa y se toca la respuesta que dijo el jugador. En la tele se ven solo las respuestas ya dichas, de quién es el turno, el reloj y los jugadores que siguen en juego.
- Cada ronda la empieza un jugador distinto (se rota según el número de categoría).

## Tipos de pregunta
1. **Abierta** (`open`): pregunta y respuesta.
2. **Opción múltiple** (`mc`): de 2 a 4 opciones. Al revelar, la tele resalta la correcta.
3. **Pistas, especial** (`clues`, ya implementada): el presentador lee una oración que empieza muy vaga y las pistas aparecen una por una en la tele con "Siguiente pista". Por ejemplo, para "Lestat": "Soy un personaje vampírico de un libro…", luego "vivo en América…", luego "mi libro lo escribió una novelista". **Aquí no hay fila:** cualquiera grita su respuesta, el presentador marca quién atinó y esa persona gana el valor del nivel. Son **30 segundos en total**, y si se acaban, nadie gana. Lo ideal es que haya una por categoría, en cualquier nivel. En la tele no se distingue de las demás celdas; en el iPad lleva la etiqueta "Especial".
4. **Imagen: "¿Qué le quité?", especial (pendiente):** la tele muestra una imagen alterada a la que le falta algo y los jugadores dicen qué falta. Al revelar, se muestra la imagen original (puede ser lado a lado). Imagen 1 es la alterada e Imagen 2 la original. Usa las reglas normales de fila y reloj.
5. **Imágenes pista, especial (pendiente):** de 1 a 4 imágenes que representan la respuesta. Por ejemplo, azul eléctrico, chili dogs y tenis de correr para "Sonic el Erizo". Se muestran una por una con "Siguiente imagen" o todas juntas, y usan las reglas normales de fila y reloj.

## Banco de preguntas (Excel)
La plantilla está en `docs/Banco_de_preguntas.xlsx`. La idea es ir creando una base grande de preguntas y categorías.

- **Hoja "Preguntas"**, una fila por pregunta. Columnas: ID, Categoría, Nivel (1-5), Pregunta, Tipo (`Abierta` | `Opción múltiple` | `Pistas` | `Imagen: qué falta` | `Imágenes pista`), Opción A-D, Respuesta, Notas del presentador (solo en el iPad), Especial (Sí/No), Etiquetas, Última vez usada, Pistas (separadas por `;`), Imagen 1-4 (solo el nombre del archivo).
- **Hoja "Rondas rápidas"**: ID, Categoría, Pregunta ("Menciona un…"), Respuestas válidas (separadas por `;`), Notas, Última vez usada.
- **Imágenes (pendiente):** el plan original era una carpeta en iCloud Drive. En la versión web probablemente se elijan desde Fotos o Archivos y se guarden en el iPad. Falta confirmarlo.
- **Armar un juego:** se escogen 5 categorías y la app toma una pregunta por nivel de cada una, prefiriendo las que no se han usado ("Última vez usada"). También se pueden fijar preguntas a mano. Cada categoría trae su Ronda rápida.
- La app web lee el `.xlsx` directo con SheetJS (`web/bank.js`): busca las columnas por el inicio de su nombre, sin importar acentos ni mayúsculas.

## Siguientes pasos sugeridos (en orden)
1. Probar la versión web en el iPad y el iPhone con el Apple TV, y corregir lo que se encuentre.
2. Agregar los tipos con imagen ("¿Qué le quité?" e "Imágenes pista"). En web, las imágenes se pueden elegir desde Fotos/Archivos y guardarse en IndexedDB.
3. Agregar ajustes (la regla alternativa de puntos de la Ronda rápida, la duración del reloj), sonidos y animaciones.
4. Agregar un editor de preguntas dentro de la app.
5. Más adelante: los botones físicos.

## Convenciones
- JavaScript sin frameworks ni paso de compilación. La lógica va en `store.js` y las vistas solo leen el estado y llaman métodos.
- Los textos de la interfaz y los comentarios van en español.
- Commits pequeños y descriptivos, en español.
