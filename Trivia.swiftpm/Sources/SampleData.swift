// Juego de ejemplo para probar. Más adelante esto se carga desde tu Excel.

enum SampleData {
    static let game = Game(title: "Noche de Trivia", categories: [
        Category(name: "Geografía", questions: [
            Question(level: 1, prompt: "¿Cuál es la capital de México?", answer: "Ciudad de México"),
            Question(level: 2, prompt: "¿Cuál es el río más largo de América del Sur?", kind: .multipleChoice,
                     options: ["Orinoco", "Amazonas", "Paraná", "Magdalena"], answer: "Amazonas"),
            Question(level: 3, prompt: "¿Quién soy?", kind: .clues, answer: "Japón",
                     clues: ["Soy un país de Asia formado por miles de islas",
                             "Tengo más de 100 volcanes activos",
                             "Mi capital es Tokio"]),
            Question(level: 4, prompt: "¿En qué país está el desierto de Atacama?", answer: "Chile"),
            Question(level: 5, prompt: "¿Cuál es el país más pequeño del mundo?", answer: "Ciudad del Vaticano"),
        ], rapid: RapidRound(prompt: "Menciona 1 país de Sudamérica", answers: [
            "Argentina", "Bolivia", "Brasil", "Chile", "Colombia", "Ecuador",
            "Guyana", "Paraguay", "Perú", "Surinam", "Uruguay", "Venezuela"])),

        Category(name: "Videojuegos", questions: [
            Question(level: 1, prompt: "¿Cómo se llama el fontanero más famoso de Nintendo?", answer: "Mario"),
            Question(level: 2, prompt: "¿De qué color es Kirby?", answer: "Rosa"),
            Question(level: 3, prompt: "¿En qué año salió el primer PlayStation en Japón?", kind: .multipleChoice,
                     options: ["1992", "1994", "1996", "1998"], answer: "1994"),
            Question(level: 4, prompt: "¿Quién soy?", kind: .clues, answer: "Link",
                     clues: ["Soy un héroe que casi nunca habla",
                             "Visto de verde y uso espada y escudo",
                             "Siempre ando rescatando a la princesa Zelda"]),
            Question(level: 5, prompt: "¿Quién creó Tetris?", answer: "Alekséi Pázhitnov"),
        ], rapid: RapidRound(prompt: "Menciona 1 habilidad de Kirby", answers: [
            "Espada", "Fuego", "Hielo", "Luchador", "Piedra", "Chispa", "Rayo", "Látigo",
            "Paraguas", "Bomba", "Martillo", "Cortador", "Agua", "Ninja", "Rueda", "Dormir"])),

        Category(name: "Cine", questions: [
            Question(level: 1, prompt: "¿Cómo se llama el vaquero de Toy Story?", answer: "Woody"),
            Question(level: 2, prompt: "¿Quién soy?", kind: .clues, answer: "Titanic",
                     clues: ["Soy una película que ganó 11 premios Óscar",
                             "Me estrené en 1997",
                             "Trato de un barco que choca con un iceberg"]),
            Question(level: 3, prompt: "¿Quién dirigió Jurassic Park?", answer: "Steven Spielberg"),
            Question(level: 4, prompt: "¿Cómo se llama el león protagonista de El Rey León?", kind: .multipleChoice,
                     options: ["Mufasa", "Simba", "Scar", "Nala"], answer: "Simba"),
            Question(level: 5, prompt: "¿Qué director mexicano ganó el Óscar por La forma del agua?", answer: "Guillermo del Toro"),
        ], rapid: RapidRound(prompt: "Menciona 1 película de Pixar", answers: [
            "Toy Story", "Bichos", "Monsters Inc.", "Buscando a Nemo", "Los Increíbles", "Cars",
            "Ratatouille", "WALL-E", "Up", "Valiente", "Intensa-Mente", "Coco", "Soul", "Luca",
            "Red", "Elementos", "Lightyear"])),

        Category(name: "Ciencia", questions: [
            Question(level: 1, prompt: "¿Cuál es el planeta más cercano al Sol?", answer: "Mercurio"),
            Question(level: 2, prompt: "¿Cuál es el símbolo químico del oro?", answer: "Au"),
            Question(level: 3, prompt: "¿Cuántos huesos tiene un adulto?", kind: .multipleChoice,
                     options: ["186", "206", "226", "256"], answer: "206"),
            Question(level: 4, prompt: "¿Qué científica ganó dos premios Nobel en ciencias distintas?", answer: "Marie Curie"),
            Question(level: 5, prompt: "¿Quién soy?", kind: .clues, answer: "Albert Einstein",
                     clues: ["Nací en Alemania en el siglo XIX",
                             "Gané el Nobel de Física en 1921",
                             "Mi ecuación más famosa es E = mc²"]),
        ], rapid: RapidRound(prompt: "Menciona 1 planeta del sistema solar", answers: [
            "Mercurio", "Venus", "Tierra", "Marte", "Júpiter", "Saturno", "Urano", "Neptuno"])),

        Category(name: "Música", questions: [
            Question(level: 1, prompt: "¿Cuántas cuerdas tiene una guitarra común?", answer: "6"),
            Question(level: 2, prompt: "¿De qué país es el grupo ABBA?", kind: .multipleChoice,
                     options: ["Noruega", "Suecia", "Dinamarca", "Finlandia"], answer: "Suecia"),
            Question(level: 3, prompt: "¿Quién canta Despacito junto a Daddy Yankee?", answer: "Luis Fonsi"),
            Question(level: 4, prompt: "¿Quién soy?", kind: .clues, answer: "Juan Gabriel",
                     clues: ["Soy un cantautor mexicano",
                             "Nací en Parácuaro, Michoacán",
                             "Me decían el Divo de Juárez"]),
            Question(level: 5, prompt: "¿Cuántas sinfonías compuso Beethoven?", answer: "9"),
        ], rapid: RapidRound(prompt: "Menciona 1 instrumento de una orquesta sinfónica", answers: [
            "Violín", "Viola", "Violonchelo", "Contrabajo", "Flauta", "Flautín", "Oboe", "Clarinete",
            "Fagot", "Corno", "Trompeta", "Trombón", "Tuba", "Timbales", "Arpa", "Piano", "Platillos"])),
    ])
}
