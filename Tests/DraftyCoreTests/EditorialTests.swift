import Foundation
import XCTest
@testable import DraftyCore

final class EditorialTests: XCTestCase {
    private func fixture(_ filename: String) throws -> Data {
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf: directory.appendingPathComponent("pruebas/fixtures/" + filename))
    }

    func testArchivePreservesLiteralDraftAndSourceProvenance() throws {
        let value = try DraftProject.load(from: fixture("proyecto-editorial.json"))
        XCTAssertEqual(try DraftProject.load(from: value.archive()), value)
        XCTAssertEqual(value.draft.blocks.map(\.kind), [.heading, .narrative, .quote, .unorderedList])
        XCTAssertEqual(value.draft.sources[0].range?.text(in: value.documents[0].pages[0]), "Se recibieron 60 unidades.")
        XCTAssertTrue(value.draft.text.contains("📝"))
    }

    func testLayoutResolvesQuoteFigureAndNotesFromTheProject() throws {
        let value = try DraftProject.load(from: fixture("proyecto-editorial.json"))
        let plan = try JSONDecoder().decode(PagedLayoutPlan.self, from: fixture("plan-editorial.json"))
        let composition = try plan.resolve(for: value)
        XCTAssertEqual(composition.pages.map(\.kind), [.cover, .narrative, .timeline, .sources])
        XCTAssertEqual(composition.pages[1].quote?.accent, "entrega")
        XCTAssertEqual(composition.pages[1].figures.first?.value, "60")
        XCTAssertEqual(composition.notes.first?.id, "acuse-1")
        XCTAssertEqual(composition.notes.first?.number, 1)
    }

    func testLayoutRejectsBrokenReferencesAndMissingParagraphs() throws {
        let value = try DraftProject.load(from: fixture("proyecto-editorial.json"))
        let original = String(decoding: try fixture("plan-editorial.json"), as: UTF8.self)
        for corrupted in [
            original.replacingOccurrences(of: "[0,1,2,3]", with: "[0,1,3]"),
            original.replacingOccurrences(of: "\"sourceID\":\"acuse-1\"", with: "\"sourceID\":\"desconocida\""),
            original.replacingOccurrences(of: "\"start\":14,\"end\":16", with: "\"start\":0,\"end\":2"),
            original.replacingOccurrences(of: "\"version\": 1", with: "\"version\": 2")
        ] {
            let plan = try JSONDecoder().decode(PagedLayoutPlan.self, from: Data(corrupted.utf8))
            XCTAssertThrowsError(try plan.resolve(for: value))
        }
    }

    func testExistingWebPlanAdaptsToPagination() throws {
        let project = try DraftProject.load(from: fixture("proyecto-editorial.json"))
        let plan = LayoutPlan(style: "casa", format: "carta", chronologyAfterParagraph: 1,
                              pullQuote: .init(paragraph: 1, start: 0, end: 20, accentStart: 10, accentEnd: 17))
        let composition = try PagedLayoutPlan.from(plan, project: project).resolve(for: project)
        XCTAssertEqual(composition.pages.map(\.kind), [.cover, .narrative, .timeline, .narrative, .sources])
        XCTAssertEqual(composition.pages[1].quote?.accent, "entrega")
    }

    func testDefaultFormatsRetainEveryParagraph() throws {
        let value = try DraftProject.load(from: fixture("proyecto-editorial.json"))
        for format in [EditorialFormat.carta, .oficio, .presentacion] {
            let plan = PagedLayoutPlan.standard(for: value, format: format)
            let composition = try plan.resolve(for: value)
            XCTAssertEqual(composition.pages.flatMap(\.blocks).count, value.draft.paragraphs.count)
            XCTAssertEqual(composition.width, format.width)
            XCTAssertEqual(composition.height, format.height)
        }
    }
}
