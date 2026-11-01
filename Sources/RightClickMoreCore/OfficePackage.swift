import Foundation
import Compression

/// Bounded, read-only ZIP/OOXML validation. Never writes archive entries to disk.
public enum OfficePackage {
    public static let maximumSize = 20 * 1024 * 1024
    private static let maximumEntry = 64 * 1024 * 1024
    private static let maximumExpanded = 200 * 1024 * 1024
    private static func invalid() -> AppFailure {
        AppFailure(.templateInvalid, "文档结构无效、加密、含宏或超出支持的资源限制，请上传普通的对应格式文件。")
    }
    public static func validate(_ data: Data, type: CreationFileType) throws {
        guard data.count <= maximumSize else { throw AppFailure(.templateInvalid, "模板不能超过 20 MiB。") }
        if !type.isOffice {
            guard String(data: data, encoding: .utf8) != nil else {
                throw AppFailure(.templateInvalid, "文本模板必须是有效的 UTF-8 文件。")
            }
            return
        }
        let bytes = [UInt8](data)
        func integer(_ offset: Int, _ count: Int) throws -> Int {
            guard offset >= 0, offset <= bytes.count - count else { throw invalid() }
            return (0..<count).reduce(0) { $0 | Int(bytes[offset + $1]) << ($1 * 8) }
        }
        guard bytes.count >= 22 else { throw invalid() }
        var end: Int?
        for i in stride(from: bytes.count - 22, through: max(0, bytes.count - 65_557), by: -1) {
            if try integer(i, 4) == 0x06054b50, try i + 22 + integer(i + 20, 2) == bytes.count { end = i; break }
        }
        guard let end, try integer(end + 4, 2) == 0, try integer(end + 6, 2) == 0 else { throw invalid() }
        let count = try integer(end + 10, 2)
        let centralSize = try integer(end + 12, 4)
        var offset = try integer(end + 16, 4)
        let centralStart = offset
        let centralEnd = offset + centralSize
        guard count > 0, count <= 10_000, try integer(end + 8, 2) == count,
              centralEnd == end, offset >= 0 else { throw invalid() }
        var entries: [String: Data] = [:]
        var paths = Set<String>()
        var total = 0
        for _ in 0..<count {
            guard try integer(offset, 4) == 0x02014b50 else { throw invalid() }
            let flags = try integer(offset + 8, 2)
            let method = try integer(offset + 10, 2)
            let crc = try integer(offset + 16, 4)
            let compressed = try integer(offset + 20, 4)
            let expanded = try integer(offset + 24, 4)
            let nameLength = try integer(offset + 28, 2)
            let extraLength = try integer(offset + 30, 2)
            let commentLength = try integer(offset + 32, 2)
            let local = try integer(offset + 42, 4)
            let next = offset + 46 + nameLength + extraLength + commentLength
            guard flags & 0x41 == 0, [0, 8].contains(method), expanded <= maximumEntry,
                  compressed < 0xffffffff, expanded < 0xffffffff, local < 0xffffffff,
                  next <= centralEnd, try integer(offset + 34, 2) == 0,
                  (try integer(offset + 38, 4) >> 16) & 0o170000 != 0o120000 else { throw invalid() }
            let nameData = data.subdata(in: (offset + 46)..<(offset + 46 + nameLength))
            guard let name = String(data: nameData, encoding: .utf8), !name.isEmpty,
                  !name.hasPrefix("/"), !name.contains("\\"), !name.contains("\0"),
                  !name.split(separator: "/").contains(where: { $0 == ".." || $0 == "." }),
                  paths.insert(name).inserted, !name.lowercased().contains("vbaproject") else { throw invalid() }
            total += expanded
            guard total <= maximumExpanded, try integer(local, 4) == 0x04034b50,
                  try integer(local + 6, 2) == flags, try integer(local + 8, 2) == method else { throw invalid() }
            let localNameLength = try integer(local + 26, 2)
            let start = try local + 30 + localNameLength + integer(local + 28, 2)
            guard local + 30 + localNameLength <= bytes.count,
                  data.subdata(in: (local + 30)..<(local + 30 + localNameLength)) == nameData,
                  start >= 0, start <= centralStart - compressed else { throw invalid() }
            let compressedData = data.subdata(in: start..<(start + compressed))
            let result: Data
            if method == 0 {
                guard compressed == expanded else { throw invalid() }
                result = compressedData
            } else {
                guard compressed > 0 else { throw invalid() }
                var output = Data(count: expanded + 1)
                let decoded = output.withUnsafeMutableBytes { destination in
                    compressedData.withUnsafeBytes { source in
                        compression_decode_buffer(destination.bindMemory(to: UInt8.self).baseAddress!, expanded + 1,
                                                  source.bindMemory(to: UInt8.self).baseAddress!, compressed, nil, COMPRESSION_ZLIB)
                    }
                }
                guard decoded == expanded else { throw invalid() }
                output.count = expanded
                result = output
            }
            guard checksum(result) == UInt32(crc) else { throw invalid() }
            // Keep XML only; binary payloads are checked then discarded.
            if name.hasSuffix(".xml") || name.hasSuffix(".rels") { entries[name] = result }
            offset = next
        }
        guard offset == centralEnd, let typesData = entries["[Content_Types].xml"],
              let relsData = entries["_rels/.rels"] else { throw invalid() }
        let types = try XMLPart.read(typesData)
        let relationships = try XMLPart.read(relsData)
        guard types.root == "Types", relationships.root == "Relationships",
              !types.elements.contains(where: { ($0["ContentType"] ?? "").lowercased().contains("macroenabled")
                  || ($0["ContentType"] ?? "").lowercased().contains("vba") }),
              let relation = relationships.elements.first(where: { ($0["Type"] ?? "").hasSuffix("/officeDocument") }),
              relation["TargetMode"] != "External", let rawTarget = relation["Target"] else { throw invalid() }
        let target = rawTarget.hasPrefix("/") ? String(rawTarget.dropFirst()) : rawTarget
        guard let mainData = entries[target] else { throw invalid() }
        let main = try XMLPart.read(mainData)
        let root: String
        let contentType: String
        switch type {
        case .docx: root = "document"; contentType = "application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"
        case .xlsx: root = "workbook"; contentType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"
        case .pptx: root = "presentation"; contentType = "application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"
        default: throw invalid()
        }
        guard main.root == root, types.elements.contains(where: {
            $0["PartName"] == "/" + target && $0["ContentType"] == contentType
        }) else { throw invalid() }
    }
    private static let crcTable: [UInt32] = (0..<256).map { value in
        var crc = UInt32(value)
        for _ in 0..<8 { crc = crc & 1 != 0 ? 0xedb88320 ^ (crc >> 1) : crc >> 1 }
        return crc
    }
    private static func checksum(_ data: Data) -> UInt32 {
        var crc = UInt32.max
        for byte in data { crc = crcTable[Int((crc ^ UInt32(byte)) & 255)] ^ (crc >> 8) }
        return crc ^ UInt32.max
    }
}

private final class XMLPart: NSObject, XMLParserDelegate {
    var root = ""
    var elements: [[String: String]] = []
    static func read(_ data: Data) throws -> XMLPart {
        guard !data.isEmpty, !String(decoding: data, as: UTF8.self).uppercased().contains("<!DOCTYPE") else {
            throw AppFailure(.templateInvalid, "模板 XML 结构无效。")
        }
        let delegate = XMLPart()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        guard parser.parse() else { throw AppFailure(.templateInvalid, "模板 XML 无法解析。") }
        return delegate
    }
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        if root.isEmpty { root = String(elementName.split(separator: ":").last ?? "") }
        elements.append(attributeDict)
    }
}
