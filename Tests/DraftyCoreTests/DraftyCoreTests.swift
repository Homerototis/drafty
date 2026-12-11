import XCTest
@testable import DraftyCore

final class DraftyCoreTests: XCTestCase {
    private let sources = DemoCase.sources

    // MARK: Caso de la demo

    func testDemoCaseKeepsTheContract() {
        XCTAssertEqual(sources.map(\.id), ["oficio-1", "acuse-1", "resolucion-1"])
        let acuse = DemoCase.draft.source(id: "acuse-1")
        XCTAssertEqual(acuse?.title, "Acuse de recepción · anexo 2")
        XCTAssertEqual(acuse?.page, 1)
        XCTAssertTrue(acuse?.excerpt.contains("Recibido el 9 de mayo") ?? false)
        for fact in DemoCase.chronology {
            XCTAssertNotNil(DemoCase.draft.source(id: fact.sourceID), fact.sourceID)
        }
        XCTAssertEqual(DemoCase.chronology.map(\.sourceID), ["oficio-1", "acuse-1", "resolucion-1"])
    }

    func testDemoDraftHasThreeParagraphsAndTwoNotes() {
        let rendered = DemoCase.draft.rendered()
        XCTAssertEqual(DemoCase.draft.paragraphs.count, 3)
        XCTAssertTrue(DemoCase.draft.paragraphs[0].hasPrefix("PRIMERO."))
        XCTAssertEqual(rendered.notes.map(\.source.id), ["oficio-1", "resolucion-1"])
        XCTAssertEqual(rendered.notes.map(\.number), [1, 2])
    }

    // MARK: Párrafos

    func testParagraphsSplitOnBlankLines() {
        let draft = Draft(text: "uno\nsigue\n\n  \t\n\r\ndos\n\n\ntres\n", sources: [])
        XCTAssertEqual(draft.paragraphs, ["uno\nsigue", "dos", "tres"])
        XCTAssertEqual(Draft(text: "", sources: []).paragraphs, [])
        XCTAssertEqual(Draft(text: " \n\n", sources: []).paragraphs, [])
    }

    // MARK: Notas

    func testNotesAreNumberedByFirstAppearanceAndReused() {
        let text = "A [[resolucion-1]] B [[acuse-1]] C [[resolucion-1]]\n\nD [[acuse-1]][[oficio-1]]"
        let rendered = Draft(text: text, sources: sources).rendered()
        XCTAssertEqual(rendered.notes.map(\.source.id), ["resolucion-1", "acuse-1", "oficio-1"])
        XCTAssertEqual(rendered.paragraphs[0], [
            .text("A "), .note(number: 1, sourceID: "resolucion-1"),
            .text(" B "), .note(number: 2, sourceID: "acuse-1"),
            .text(" C "), .note(number: 1, sourceID: "resolucion-1"),
        ])
        XCTAssertEqual(rendered.paragraphs[1], [
            .text("D "), .note(number: 2, sourceID: "acuse-1"), .note(number: 3, sourceID: "oficio-1"),
        ])
    }

    func testUnknownIDIsMarkedAndGetsNoNumber() {
        let rendered = Draft(text: "x [[nadie-9]] y [[acuse-1]]", sources: sources).rendered()
        XCTAssertEqual(rendered.paragraphs[0], [
            .text("x "), .unknown(token: "[[nadie-9]]"), .text(" y "), .note(number: 1, sourceID: "acuse-1"),
        ])
        XCTAssertEqual(rendered.notes.count, 1)
    }

    func testMalformedTokensStayAsText() {
        for text in ["[[Acuse-1]]", "[[acuse 1]]", "[[]]", "[[acuse-1]", "[acuse-1]]", "[[acuse_1]]", "[[acusé]]"] {
            let rendered = Draft(text: text, sources: sources).rendered()
            XCTAssertEqual(rendered.paragraphs, [[.text(text)]], text)
            XCTAssertTrue(rendered.notes.isEmpty, text)
        }
    }

    func testTokenInsideBracketsIsStillFound() {
        let rendered = Draft(text: "[[[acuse-1]]]", sources: sources).rendered()
        XCTAssertEqual(rendered.paragraphs[0], [.text("["), .note(number: 1, sourceID: "acuse-1"), .text("]")])
    }

    func testRenderingDoesNotChangeTheDraft() {
        let draft = DemoCase.draft
        _ = draft.rendered()
        XCTAssertEqual(draft.text, DemoCase.draftText)
    }

    // MARK: Insertar cita

    func testInsertAtStartMiddleAndEnd() {
        let start = Citation.insert(id: "acuse-1", into: "hola", selection: NSRange(location: 0, length: 0))
        XCTAssertEqual(start.text, "[[acuse-1]]hola")
        XCTAssertEqual(start.selection, NSRange(location: 11, length: 0))

        let middle = Citation.insert(id: "acuse-1", into: "hola", selection: NSRange(location: 2, length: 0))
        XCTAssertEqual(middle.text, "ho[[acuse-1]]la")
        XCTAssertEqual(middle.selection, NSRange(location: 13, length: 0))

        let end = Citation.insert(id: "acuse-1", into: "hola", selection: NSRange(location: 4, length: 0))
        XCTAssertEqual(end.text, "hola[[acuse-1]]")
        XCTAssertEqual(end.selection, NSRange(location: 15, length: 0))
    }

    func testInsertReplacesTheSelection() {
        let result = Citation.insert(id: "acuse-1", into: "uno dos tres", selection: NSRange(location: 4, length: 3))
        XCTAssertEqual(result.text, "uno [[acuse-1]] tres")
        XCTAssertEqual(result.selection, NSRange(location: 15, length: 0))
    }

    func testInsertCountsInUTF16LikeNSTextView() {
        // «🙂» ocupa dos unidades UTF-16 y «ñ» una.
        let result = Citation.insert(id: "acuse-1", into: "🙂ñ.", selection: NSRange(location: 3, length: 0))
        XCTAssertEqual(result.text, "🙂ñ[[acuse-1]].")
        XCTAssertEqual(result.selection, NSRange(location: 14, length: 0))
    }

    func testInsertOutOfRangeGoesToTheEnd() {
        for selection in [NSRange(location: 99, length: 0), NSRange(location: NSNotFound, length: 0), NSRange(location: 99, length: 5)] {
            let result = Citation.insert(id: "acuse-1", into: "hola", selection: selection)
            XCTAssertEqual(result.text, "hola[[acuse-1]]")
            XCTAssertEqual(result.selection, NSRange(location: 15, length: 0))
        }
        let clipped = Citation.insert(id: "acuse-1", into: "hola", selection: NSRange(location: 2, length: 50))
        XCTAssertEqual(clipped.text, "ho[[acuse-1]]")
    }

    func testInsertedTokenIsReadBack() {
        let inserted = Citation.insert(id: "acuse-1", into: DemoCase.draftText, selection: NSRange(location: 0, length: 0))
        let rendered = Draft(text: inserted.text, sources: sources).rendered()
        XCTAssertEqual(rendered.notes.first?.source.id, "acuse-1")
        XCTAssertEqual(rendered.notes.count, 3)
    }

    func testIDValidation() {
        XCTAssertTrue(Citation.isValidID("acuse-1"))
        XCTAssertFalse(Citation.isValidID(""))
        XCTAssertFalse(Citation.isValidID("Acuse"))
        XCTAssertFalse(Citation.isValidID("a b"))
    }

    // MARK: Propuesta de IA

    func testSuggestionRequestUsesContractKeys() throws {
        let request = SuggestionRequest(draft: DemoCase.draft, styles: ["clasico", "moderno"])
        XCTAssertEqual(request.paragraphCount, 3)
        XCTAssertEqual(request.sourceIds, ["oficio-1", "acuse-1", "resolucion-1"])
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        XCTAssertEqual(Set(object?.keys.map { $0 } ?? []), ["text", "sourceIds", "styles", "paragraphCount"])
    }

    func testSuggestionResponseValidation() throws {
        let request = SuggestionRequest(draft: DemoCase.draft, styles: ["clasico", "moderno"])
        let json = Data(#"{"style":"clasico","chronologyAfterParagraph":1}"#.utf8)
        let response = try JSONDecoder().decode(SuggestionResponse.self, from: json)
        XCTAssertTrue(response.isValid(for: request))
        XCTAssertFalse(SuggestionResponse(style: "barroco", chronologyAfterParagraph: 1).isValid(for: request))
        XCTAssertFalse(SuggestionResponse(style: "clasico", chronologyAfterParagraph: 3).isValid(for: request))
        XCTAssertFalse(SuggestionResponse(style: "clasico", chronologyAfterParagraph: -1).isValid(for: request))
    }

    // MARK: Plan de maquetación

    private let planStyles = ["casa", "clasico"]

    private var planDraft: Draft {
        Draft(text: "Uno. [[acuse-1]]\n\nEl club responde con información general sobre su participación en el mercado.\n\n🙂 Tres, con una frase suficientemente larga.", sources: sources)
    }

    func testLayoutPlanDecodesTheServerShape() throws {
        let json = Data(#"{"version":1,"style":"casa","format":"oficio","chronologyAfterParagraph":1,"pullQuote":{"paragraph":1,"start":0,"end":63,"accentStart":21,"accentEnd":40},"exhibitTitle":"Dos hechos en dos meses"}"#.utf8)
        let plan = try JSONDecoder().decode(LayoutPlan.self, from: json)
        XCTAssertTrue(plan.isValid(for: planDraft, styles: planStyles))
        XCTAssertEqual(plan.pullQuoteText(in: planDraft, styles: planStyles), "El club responde con información general sobre su participación")
        let withoutQuote = Data(#"{"version":1,"style":"clasico","format":"carta","chronologyAfterParagraph":0,"pullQuote":null,"exhibitTitle":""}"#.utf8)
        let simple = try JSONDecoder().decode(LayoutPlan.self, from: withoutQuote)
        XCTAssertTrue(simple.isValid(for: planDraft, styles: planStyles))
        XCTAssertNil(simple.pullQuoteText(in: planDraft, styles: planStyles))
    }

    func testLayoutPlanRejectsWhatDoesNotFitTheDraft() {
        func plan(style: String = "casa", format: String = "carta", after: Int = 0, quote: LayoutPlan.PullQuote? = nil, title: String = "", version: Int = 1) -> LayoutPlan {
            LayoutPlan(version: version, style: style, format: format, chronologyAfterParagraph: after, pullQuote: quote, exhibitTitle: title)
        }
        XCTAssertTrue(plan().isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(version: 2).isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(style: "barroco").isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(format: "tabloide").isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(after: 3).isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(title: String(repeating: "x", count: 111)).isValid(for: planDraft, styles: planStyles))
        // Rango fuera del párrafo, demasiado corto, o en un párrafo que no existe.
        XCTAssertFalse(plan(quote: .init(paragraph: 1, start: 0, end: 500)).isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(quote: .init(paragraph: 1, start: 0, end: 10)).isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(quote: .init(paragraph: 9, start: 0, end: 30)).isValid(for: planDraft, styles: planStyles))
        // Una cita destacada no puede arrastrar un token.
        XCTAssertFalse(plan(quote: .init(paragraph: 0, start: 0, end: 16)).isValid(for: Draft(text: "Uno, dos y tres. [[acuse-1]] y algo más de texto.", sources: sources), styles: planStyles))
        XCTAssertFalse(plan(quote: .init(paragraph: 0, start: 0, end: 30)).isValid(for: Draft(text: "Uno, dos y tres. [[acuse-1]] y algo más de texto.", sources: sources), styles: planStyles))
        // El acento va completo y dentro de la cita.
        XCTAssertFalse(plan(quote: .init(paragraph: 1, start: 10, end: 60, accentStart: 5, accentEnd: 20)).isValid(for: planDraft, styles: planStyles))
        XCTAssertFalse(plan(quote: .init(paragraph: 1, start: 10, end: 60, accentStart: 20, accentEnd: nil)).isValid(for: planDraft, styles: planStyles))
    }

    func testLayoutPlanCountsInUTF16LikeTheWeb() {
        // «🙂» ocupa dos unidades UTF-16: la cita empieza después de él y del espacio.
        let plan = LayoutPlan(style: "casa", format: "carta", chronologyAfterParagraph: 0, pullQuote: .init(paragraph: 2, start: 3, end: 3 + 21))
        XCTAssertEqual(plan.pullQuoteText(in: planDraft, styles: planStyles), "Tres, con una frase s")
    }
}
