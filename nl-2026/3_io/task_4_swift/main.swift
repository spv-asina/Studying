import Foundation

enum InputError: Error, CustomStringConvertible {
    case message(String)
    var description: String {
        switch self {
        case .message(let text): return text
        }
    }
}

func run() throws {
    let args = Array(CommandLine.arguments.dropFirst())
    guard args.count == 4, ["prepare", "restore"].contains(args[0]) else {
        throw InputError.message("usage: xor_files prepare|restore first.bin second.bin output.bin")
    }
    let inputA = URL(fileURLWithPath: args[1]).standardizedFileURL.resolvingSymlinksInPath()
    let inputB = URL(fileURLWithPath: args[2]).standardizedFileURL.resolvingSymlinksInPath()
    let output = URL(fileURLWithPath: args[3]).standardizedFileURL.resolvingSymlinksInPath()
    guard output != inputA && output != inputB else {
        throw InputError.message("output must be separate from both inputs")
    }
    let a = try Data(contentsOf: inputA)
    let b = try Data(contentsOf: inputB)
    guard a.count == b.count else {
        throw InputError.message("different lengths: \(a.count) and \(b.count)")
    }
    let result = Data(zip(a, b).map { $0.0 ^ $0.1 })
    try result.write(to: output, options: .atomic)
    print("mode=\(args[0]) bytes=\(result.count)")
}

do {
    try run()
} catch {
    FileHandle.standardError.write(Data("ERROR \(error)\n".utf8))
    exit(1)
}
