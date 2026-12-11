import DraftyCore
import Foundation

private enum CLIError: Error, CustomStringConvertible {
    case usage, missingTemplate, typst(Int32)
    var description: String {
        switch self {
        case .usage:
            return "Uso: DraftyEditorial plan PROYECTO FORMATO | validar PROYECTO PLAN | pdf PROYECTO PLAN DESTINO"
        case .missingTemplate: return "Falta la plantilla tipográfica."
        case .typst(let code): return "Typst terminó con estado \(code)."
        }
    }
}

private func json<T: Encodable>(_ value: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    return try encoder.encode(value)
}

private func project(at path: String) throws -> DraftProject {
    try DraftProject.load(from: Data(contentsOf: URL(fileURLWithPath: path)))
}

private func plan(at path: String) throws -> LayoutPlan {
    try JSONDecoder().decode(LayoutPlan.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
}

private func render(_ composition: EditorialComposition, to output: URL) throws {
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try files.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: directory) }
    guard let template = Bundle.module.url(forResource: "Documento", withExtension: "typ") else {
        throw CLIError.missingTemplate
    }
    try files.copyItem(at: template, to: directory.appendingPathComponent("documento.typ"))
    try json(composition).write(to: directory.appendingPathComponent("composition.json"))
    let process = Process()
    let args = ["compile", "--root", directory.path, "--ignore-system-fonts", "documento.typ", "documento.pdf"]
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["typst"] + args
    process.currentDirectoryURL = directory
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw CLIError.typst(process.terminationStatus) }
    try Data(contentsOf: directory.appendingPathComponent("documento.pdf")).write(to: output, options: .atomic)
}

private func main(_ arguments: [String]) throws {
    switch arguments.first {
    case "plan" where arguments.count == 3:
        guard let format = EditorialFormat(rawValue: arguments[2]) else { throw CLIError.usage }
        let workingProject = try project(at: arguments[1])
        try FileHandle.standardOutput.write(contentsOf: json(LayoutPlan.standard(for: workingProject, format: format)))
    case "validar" where arguments.count == 3:
        let workingProject = try project(at: arguments[1])
        try FileHandle.standardOutput.write(contentsOf: json(plan(at: arguments[2]).resolve(for: workingProject)))
    case "pdf" where arguments.count == 4:
        let workingProject = try project(at: arguments[1])
        let layout: EditorialComposition
        do {
            layout = try plan(at: arguments[2]).resolve(for: workingProject)
        } catch {
            let requested = try? plan(at: arguments[2])
            let fallback = LayoutPlan.standard(for: workingProject, format: requested?.format ?? .carta)
            let warning = "Plan rechazado. Se aplica el plan predeterminado.\n"
            FileHandle.standardError.write(Data(warning.utf8))
            layout = try fallback.resolve(for: workingProject)
        }
        try render(layout, to: URL(fileURLWithPath: arguments[3]))
    default: throw CLIError.usage
    }
}

do { try main(Array(CommandLine.arguments.dropFirst())) }
catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(EXIT_FAILURE)
}
