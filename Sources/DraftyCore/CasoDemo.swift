import Foundation

/// Caso ficticio de la demo. Los tres IDs son fijos.
public enum DemoCase {
    public static let sources: [Source] = [
        Source(
            id: "oficio-1",
            title: "Oficio de requerimiento · anexo 1",
            page: 1,
            excerpt: "Oficio del 6 de mayo. Se requiere a la promovente para que, en un plazo de tres días hábiles, exhiba el documento que acredite su personalidad."
        ),
        Source(
            id: "acuse-1",
            title: "Acuse de recepción · anexo 2",
            page: 1,
            excerpt: "Recibido el 9 de mayo. Respuesta al requerimiento."
        ),
        Source(
            id: "resolucion-1",
            title: "Resolución · anexo 3",
            page: 2,
            excerpt: "Resolución del 12 de mayo. Se tiene por no presentada la respuesta al requerimiento, por no constar en el expediente."
        ),
    ]

    public static let draftText = """
    PRIMERO. El 6 de mayo la autoridad requirió a mi representada para que, en un plazo de tres días hábiles, exhibiera el documento que acredita su personalidad. [[oficio-1]]

    SEGUNDO. La respuesta al requerimiento se presentó dentro del plazo concedido.

    TERCERO. El 12 de mayo la autoridad tuvo por no presentada la respuesta, al estimar que no constaba en el expediente. [[resolucion-1]]
    """

    public static let chronology: [ChronologyFact] = [
        ChronologyFact(
            date: "6 de mayo",
            summary: "La autoridad requiere acreditar la personalidad en tres días hábiles.",
            sourceID: "oficio-1"
        ),
        ChronologyFact(
            date: "9 de mayo",
            summary: "Se presenta la respuesta al requerimiento.",
            sourceID: "acuse-1"
        ),
        ChronologyFact(
            date: "12 de mayo",
            summary: "La autoridad tiene por no presentada la respuesta.",
            sourceID: "resolucion-1"
        ),
    ]

    public static var draft: Draft {
        Draft(text: draftText, sources: sources)
    }
}
