# Trivia: app web para iPad + tele

La app corre en Safari, así que no necesita Mac, Xcode ni Swift Playgrounds.

- **iPad (presentador):** abre la dirección de GitHub Pages del repositorio (está en Settings > Pages). Toca Compartir y luego **Agregar a pantalla de inicio** para tenerla como app.
- **Tele (público):** en el iPhone abre la dirección que aparece en el iPad (`.../tele.html?c=CÓDIGO`). Ponlo horizontal y haz **Duplicar pantalla** al Apple TV desde el Centro de control.
  - También sirve cualquier navegador conectado a la tele (Smart TV, laptop con HDMI o Chromecast).
- El iPad y el iPhone deben tener internet, aunque solo es para que se encuentren. Los datos del juego van directo entre los dos aparatos.

## Tus preguntas
En el iPad toca **Banco de preguntas / armar juego** y luego **Cargar Excel** (la plantilla está en `docs/Banco_de_preguntas.xlsx`). Escoge 5 categorías y toca **Armar juego**. El banco y el juego se guardan en el iPad.

Las preguntas con imagen todavía no están disponibles; esas filas se omiten al cargar.
