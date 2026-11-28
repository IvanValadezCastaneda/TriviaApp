# CLAUDE.md: TriviaApp

Contexto para cualquier sesión de Claude que trabaje en este repositorio (por ejemplo, Claude en Xcode).

## Cómo trabajar con Ivan
- Ivan es el dueño del proyecto y el presentador del juego. Escríbele siempre en **español**, con un tono sencillo y directo.
- Se trabaja en iteraciones pequeñas: él va agregando reglas y tipos de pregunta con el tiempo. Cuando una regla no quede clara, pregúntale antes de inventarla.
- El diseño visual es **original**. No copies el look de ningún programa de TV (nada de tablero azul con números dorados de Jeopardy). Mantén la paleta que está en `Theme.swift`.
- La app se usa solo en casa: un iPad y un Apple TV por AirPlay. No hay servidor y todo funciona sin internet.

## Estado actual (importante)
- **El prototipo 0.1 nunca se ha compilado con éxito.** Se escribió sin Xcode. En el primer intento en Swift Playgrounds para iPad marcó un error de "faltan servicios". Después se cambió `Package.swift` al formato de Playgrounds y se movieron los archivos a la raíz del paquete. Con ese cambio ya compiló, pero falló al arrancar con "Prewarm failed: no permission to save CurrentUser.txt in Documents". Ese error es de Playgrounds, no del código: pasa cuando el proyecto se abre desde Descargas, y se resuelve moviéndolo a la carpeta de Playgrounds o con "Delete App Data & Restart". Después de reiniciar el iPad siguió fallando igual. El plan es crear una app nueva en Playgrounds y pegar `docs/TriviaTodoEnUno.swift`, que es todo el código en un solo archivo. **Si cambias algún `.swift`, regenera ese archivo.** El código se hizo compatible con iOS 16, porque la plantilla de Playgrounds puede tener un mínimo de iOS 16. Falta confirmar que corre y probarlo con el Apple TV.
- Lo que más hay que verificar: que al hacer AirPlay la tele muestre la **vista del público** y no el iPad duplicado (ver "Arquitectura"). Si no funciona, revisa `AppDelegate.application(_:configurationForConnecting:options:)`. Quizá haga falta declarar el rol `UIWindowSceneSessionRoleExternalDisplayNonInteractive` en el manifiesto de escenas del Info.plist. En un `.swiftpm` eso se hace con `additionalInfoPlistContentFilePath` o convirtiendo el proyecto a `.xcodeproj`.
- Las preguntas vienen de un juego de ejemplo escrito en código (`SampleData.swift`). Todavía no se importan desde Excel.
- Los tipos de pregunta con imagen todavía **no están implementados**.

## Compilar y correr
- **Ivan corre la app solo en el iPad con Swift Playgrounds.** Dejó de usar la Mac del trabajo porque las restricciones de USB/MDM no le permitieron activar el Modo de desarrollador. Todo cambio tiene que funcionar en Swift Playgrounds para iPad.
- El proyecto es un paquete de app de Swift Playgrounds: `Trivia.swiftpm`, con los archivos `.swift` en la raíz del paquete (`path: "."`). Requiere iOS 17 o más.
- No metas archivos que no sean `.swift` dentro de `Trivia.swiftpm`, no uses capacidades ni entitlements, y no uses dependencias de SPM sin confirmarlo. Si cambias `Package.swift`, conserva la forma que genera Playgrounds.
- Falta confirmar si la escena de pantalla externa (la vista del público por AirPlay) funciona dentro de Playgrounds. Si no funciona, el plan B es publicar desde Playgrounds a TestFlight, lo que requiere la cuenta de desarrollador de 99 USD.
- Pasos para Ivan (bajar el zip de GitHub en el iPad y abrirlo en Playgrounds): `LEEME.md` en la raíz del repo. Si cambian, actualízalos.
- Para probar sin tele: la barra lateral del iPad muestra una miniatura de la vista del público.

## Arquitectura
Una sola app y un solo estado compartido, que se ve en dos pantallas:

- `GameStore` (`Model.swift`) es un `ObservableObject` con `@MainActor` y un singleton `GameStore.shared`. Guarda los jugadores, los puntajes, las preguntas usadas, la pantalla actual (`Screen`), la fila de turnos, el reloj y el estado de la Ronda rápida. Toda la lógica de reglas vive aquí, no en las vistas.
- **Vista del presentador** (`HostViews.swift`, en el iPad): lo ve todo, incluidas las respuestas, y controla el juego.
- **Vista del público** (`AudienceViews.swift`, en la tele): el tablero y la pregunta seleccionada. **Nunca debe mostrar una respuesta que no se haya revelado** ni la lista de respuestas que faltan en la Ronda rápida.
- `TriviaApp.swift`: el `AppDelegate` regresa `AudienceSceneDelegate` cuando la sesión es `.windowExternalDisplayNonInteractive`. Esa escena dibuja `AudienceRootView` con el mismo `GameStore.shared`.
- `Theme.swift`: los colores, el componente `Tile`, `BoardGrid` (lo usan las dos vistas) y `TimerBadge`.
- Las vistas del público escalan con un factor `s` relativo a 1920×1080.
- Más adelante se van a agregar botones físicos: una placa ESP32 con 6 botones arcade que manda el orden por Bluetooth (CoreBluetooth). La entrada debe llegar a `GameStore.enqueue(_:)`, igual que cuando el presentador toca a un jugador.

## Reglas del juego (de Ivan)
**Tablero**
- Son 5 categorías (columnas) por 5 niveles (filas). El nivel es la dificultad, y cada pregunta vale tantos puntos como su nivel (1 a 5).
- Todas las preguntas empiezan ocultas. Se abre una cuando un jugador dice la categoría y el nivel. En la tele la pregunta aparece a pantalla completa.
- Debajo del tablero hay una fila de **Ronda rápida**, una por categoría, así que son 5 por juego.
- Juegan de 1 a 6 jugadores (la Ronda rápida necesita al menos 2). Botones: Reiniciar, Terminar juego (muestra los resultados en la tele) y Volver a tabla.

**Turnos en una pregunta normal**
- Contesta el primero que presiona el botón. Si falla, sigue el segundo, y así hasta **5 personas en fila**.
- Cada turno tiene **30 segundos**. Si se acaba el tiempo, esa persona pierde el turno, pasa la siguiente y el reloj se reinicia. El reloj se ve en la tele.
- **Fallar no resta puntos**, solo pierdes el turno. Si nadie acierta, se muestra la respuesta y nadie gana puntos.
- Por ahora el presentador toca a los jugadores en el orden en que presionaron (`enqueue`) y luego marca Correcto o Incorrecto.
- En el iPad hay botones de Mostrar/Ocultar respuesta, Reiniciar tiempo y Volver a tabla.

**Ronda rápida (eliminación)**
- La pregunta siempre es del tipo "Menciona 1 (personaje, lugar, arma, cosa…) de X". Por ejemplo: "Menciona 1 habilidad de Kirby".
- Los jugadores van por turnos y cada uno dice una respuesta de la lista válida. **No se vale repetir.** Repetir, **pasar** o quedarse sin tiempo elimina al jugador.
- Puntos: el 1er eliminado gana 0, el 2do gana 1, y así sucesivamente. **El ganador se lleva tantos puntos como jugadores haya** (con 6 jugadores: 0, 1, 2, 3, 4 y 6; con 3 jugadores: 0, 1 y 3). Ivan escogió esta regla. Se discutió la opción de "siempre de 0 a 5" y la idea es dejarla como ajuste opcional.
- En el iPad se ve la lista completa y se toca la respuesta que dijo el jugador. En la tele se ven solo las respuestas ya dichas, de quién es el turno, el reloj y los jugadores que siguen en juego.
- Cada ronda la empieza un jugador distinto (se rota según el número de categoría).

## Tipos de pregunta
1. **Abierta** (`.open`): pregunta y respuesta.
2. **Opción múltiple** (`.multipleChoice`): de 2 a 4 opciones. Al revelar, la tele resalta la correcta.
3. **Pistas, especial** (`.clues`, ya implementada): Ivan lee una oración que empieza muy vaga y las pistas aparecen una por una en la tele con "Siguiente pista". Por ejemplo, para "Lestat": "Soy un personaje vampírico de un libro…", luego "vivo en América…", luego "mi libro lo escribió una novelista". **Aquí no hay fila:** cualquiera grita su respuesta, el presentador marca quién atinó y esa persona gana el valor del nivel. Son **30 segundos en total**, y si se acaban, nadie gana. Lo ideal es que haya una por categoría, en cualquier nivel. En la tele no se distingue de las demás celdas; en el iPad lleva el ícono `sparkles`.
4. **Imagen: "¿Qué le quité?", especial (pendiente):** la tele muestra una imagen alterada a la que le falta algo y los jugadores dicen qué falta. Al revelar, se muestra la imagen original (puede ser lado a lado). Imagen 1 es la alterada e Imagen 2 la original. Usa las reglas normales de fila y reloj.
5. **Imágenes pista, especial (pendiente):** de 1 a 4 imágenes que representan la respuesta. Por ejemplo, azul eléctrico, chili dogs y tenis de correr para "Sonic el Erizo". Se muestran una por una con "Siguiente imagen" o todas juntas, y usan las reglas normales de fila y reloj.

## Banco de preguntas (Excel)
La plantilla está en `docs/Banco_de_preguntas.xlsx`. Ivan quiere ir creando una base grande de preguntas y categorías.

- **Hoja "Preguntas"**, una fila por pregunta. Columnas: ID, Categoría, Nivel (1-5), Pregunta, Tipo (`Abierta` | `Opción múltiple` | `Pistas` | `Imagen: qué falta` | `Imágenes pista`), Opción A-D, Respuesta, Notas del presentador (solo en el iPad), Especial (Sí/No), Etiquetas, Última vez usada, Pistas (separadas por `;`), Imagen 1-4 (solo el nombre del archivo).
- **Hoja "Rondas rápidas"**: ID, Categoría, Pregunta ("Menciona 1…"), Respuestas válidas (separadas por `;`), Notas, Última vez usada.
- **Imágenes:** los archivos van en una carpeta de iCloud Drive (por ejemplo `Trivia/Imagenes`). Al importar, la app pide la carpeta y copia las imágenes al almacenamiento local del iPad.
- **Armar un juego:** se escogen 5 categorías y la app toma una pregunta por nivel de cada una, prefiriendo las que no se han usado ("Última vez usada"). También se pueden fijar preguntas a mano. Cada categoría trae su Ronda rápida.
- Leer `.xlsx` directo en Swift es complicado. Opciones: que Ivan exporte a CSV, usar una librería como CoreXLSX (SPM), o un script que convierta a JSON. Consulta con Ivan antes de decidir.

## Siguientes pasos sugeridos (en orden)
1. Compilar, corregir y probar en el iPad con el Apple TV (vista del público por AirPlay).
2. Importar el banco desde Excel o CSV y armar el juego eligiendo 5 categorías.
3. Agregar los tipos con imagen ("¿Qué le quité?" e "Imágenes pista").
4. Guardar el estado del juego para que no se pierda si se cierra la app. También guardar el banco y las preguntas usadas.
5. Agregar ajustes (por ejemplo, la regla alternativa de puntos de la Ronda rápida y la duración del reloj), sonidos y animaciones.
6. Más adelante: los botones físicos con ESP32 por Bluetooth.

## Convenciones
- Usa SwiftUI con iOS 17 o más. La lógica va en `GameStore` y las vistas solo leen el estado y llaman métodos.
- Los textos de la interfaz y los comentarios van en español.
- Commits pequeños y descriptivos, en español.
