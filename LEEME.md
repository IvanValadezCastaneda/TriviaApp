# Trivia: app web para iPad + tele

La app corre en Safari, así que no necesita Mac, Xcode ni Swift Playgrounds.

- **iPad (presentador):** abre la dirección de GitHub Pages del repositorio (está en Settings > Pages). Toca Compartir y luego **Agregar a pantalla de inicio** para tenerla como app.
- **Tele (público):** en el iPhone abre la dirección que aparece en el iPad (`.../tele.html?c=CÓDIGO`). Ponlo horizontal y haz **Duplicar pantalla** al Apple TV desde el Centro de control.
  - También sirve cualquier navegador conectado a la tele (Smart TV, laptop con HDMI o Chromecast).
- El iPad y el iPhone deben tener internet, aunque solo es para que se encuentren. Los datos del juego van directo entre los dos aparatos.

## Leer la pregunta antes de mostrarla
Al abrir una pregunta solo la ves tú en el iPad; la tele dice "Escuchen la pregunta…". Léela con calma y toca **Mostrar la pregunta en la tele**: en ese momento aparece, arranca el reloj y ya pueden contestar. Funciona igual en las pistas y en la Ronda rápida.

## Colores
Hay tres paletas y se van turnando: cada juego nuevo, o al tocar **Reiniciar**, sale con la siguiente. Si quieres otra, toca **Colores** en el iPad y cambia al momento, también en la tele.

## Fuentes de la tele
Las fuentes no vienen en la app: se cargan una vez desde el iPad y se quedan guardadas ahí.

1. Guarda los .zip en la app Archivos del iPad y toca cada uno para descomprimirlo.
2. En la trivia toca **Fuentes**.
3. En **Títulos, categorías y números** escoge el archivo de Nomza, y en **Preguntas y nombres** el de Matuwa (el .ttf pesa menos).

La tele las recibe sola al conectarse. Si usas la app desde la pantalla de inicio, cárgalas desde ahí, porque Safari guarda sus datos por separado.

## Tus preguntas
En el iPad toca **Banco de preguntas / armar juego** y luego **Cargar Excel** (la plantilla está en `docs/Banco_de_preguntas.xlsx`). Escoge 5 categorías y toca **Armar juego**. El banco y el juego se guardan en el iPad.

Las preguntas con imagen todavía no están disponibles; esas filas se omiten al cargar.
