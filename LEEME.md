# Trivia: cómo correrla en el iPad (sin Mac)

## Bajar el proyecto al iPad
1. Instala **Swift Playgrounds** desde la App Store del iPad.
2. En Safari, entra a github.com/IvanValadezCastaneda/TriviaApp con tu sesión de GitHub iniciada.
3. Toca el botón verde **Code** y luego **Download ZIP**.
4. Abre la app **Archivos**, ve a Descargas y toca el zip para descomprimirlo.
5. Mueve **Trivia.swiftpm** a la carpeta de Playgrounds (iCloud Drive > Playgrounds, o En mi iPad > Playgrounds). No lo abras desde Descargas: Playgrounds falla con "Prewarm failed… CurrentUser.txt".
6. Abre Playgrounds, toca Trivia y luego ▶︎. Si falla, toca "Delete App Data & Restart".

Si ya tenías una copia vieja en Playgrounds, bórrala primero para que no se confunda con la nueva.

## Probar la tele
1. Con la app corriendo, abre el Centro de control, toca Duplicar pantalla y escoge tu Apple TV.
2. Si la tele muestra la vista del público (el tablero sin tus controles) y en el iPad dice "Tele conectada", funciona.
3. Si la tele muestra el iPad duplicado, es una limitación de Playgrounds. En ese caso la opción es publicarla con TestFlight desde Playgrounds, lo que requiere la cuenta de desarrollador de Apple de 99 USD al año.

## Si sale "Prewarm failed… CurrentUser.txt"
1. En Playgrounds toca **+** y luego **App** para crear una app nueva. Córrela tal como viene con ▶︎.
   - Si la app nueva también falla, el problema es de Playgrounds y no del código. Borra Swift Playgrounds, vuelve a instalarlo y repite este paso.
2. Si la app nueva sí corre: en Safari abre `docs/TriviaTodoEnUno.swift` del repo, toca **Raw**, selecciona todo y copia.
3. En la app nueva abre **MyApp.swift**, borra todo su contenido y pega el código.
4. Toca ▶︎.
