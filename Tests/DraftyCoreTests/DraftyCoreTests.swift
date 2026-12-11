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
}
