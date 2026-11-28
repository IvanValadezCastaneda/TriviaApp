# Trivia: prototipo 0.1 (app de iPad)

## Qué incluye
- Tablero de 5 categorías × 5 niveles, más la fila de Ronda rápida.
- Pantalla del público en la tele por AirPlay. En el iPad aparece una vista previa en miniatura.
- Preguntas abiertas, de opción múltiple y la especial de pistas.
- Fila de hasta 5 jugadores con reloj de 30 s. Si se acaba el tiempo, pasa el siguiente.
- Ronda rápida por eliminación: el ganador se lleva tantos puntos como jugadores haya.
- Jugadores (de 1 a 6) con nombre editable y ajuste manual de puntos (+/−).
- Reiniciar, Terminar juego (los resultados salen en la tele) y Volver a tabla.
- Las preguntas son un juego de ejemplo (Sources/SampleData.swift). Lo siguiente es cargarlas desde tu Excel.

## Cómo instalarlo en tu iPad (Mac + Xcode)
1. Instala Xcode desde la App Store de la Mac.
2. Descomprime el zip y abre Trivia.swiftpm con doble clic (se abre en Xcode).
3. En Xcode > Settings > Accounts agrega tu Apple ID personal.
4. En el proyecto, en Signing & Capabilities, escoge tu equipo, que aparece como "Personal Team".
5. Conecta el iPad por cable y acepta "Confiar en esta computadora".
6. En el iPad, ve a Ajustes > Privacidad y seguridad > Modo de desarrollador y actívalo. El iPad se reinicia.
7. Arriba en Xcode, escoge tu iPad como destino y presiona ▶︎ (Run).
8. La primera vez, en el iPad ve a Ajustes > General > VPN y gestión de dispositivos y autoriza tu Apple ID.

Con un Apple ID gratis, la app deja de abrir a los 7 días y hay que repetir el paso 7.

## Cómo probar la tele
1. Abre la app en el iPad.
2. Abre el Centro de control, toca Duplicar pantalla y escoge tu Apple TV.
3. La tele debe mostrar la vista del público, no el iPad duplicado. Arriba a la derecha del iPad debe decir "Tele conectada".

Si la tele muestra exactamente lo mismo que el iPad, avísame: significa que la escena externa no se activó y hay que ajustar la configuración.
