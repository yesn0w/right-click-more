import Foundation

public protocol CreationRecording: AnyObject {
    func result(_ id: UUID) throws -> ActionResult?
    func recordProposedOutput(_ output: URL, for id: UUID) throws
    func finish(_ result: ActionResult) throws
}

public struct CreationReceiptFailure: Error {
    public let outputURL: URL
}

/// The caller holds the request claim and has validated the operation directory.
public enum FileCreationWorkflow {
    public static func run(_ type: BuiltinFileType, in directory: URL, root: URL, requestID: UUID,
                           recording: CreationRecording, reveal: (URL) -> Bool) throws -> ActionResult {
        try run(CreationPayload(fileName: type.defaultFileName, data: type.content), action: type.action,
                in: directory, root: root, requestID: requestID, recording: recording, reveal: reveal)
    }

    public static func run(_ payload: CreationPayload, action: ActionKind = .createFile, in directory: URL,
                           root: URL, requestID: UUID, recording: CreationRecording,
                           reveal: (URL) -> Bool) throws -> ActionResult {
        try perform(action: action, item: "文件", requestID: requestID, recording: recording, reveal: reveal) {
            try FileService.create(payload, in: directory, root: root, requestID: requestID) {
                try recording.recordProposedOutput($0, for: requestID)
            }
        }
    }

    public static func createFolder(named name: String, in directory: URL, root: URL, requestID: UUID,
                                    recording: CreationRecording, reveal: (URL) -> Bool) throws -> ActionResult {
        try perform(action: .createFolder, item: "文件夹", requestID: requestID, recording: recording, reveal: reveal) {
            try FileService.createFolder(named: name, in: directory, root: root) {
                try recording.recordProposedOutput($0, for: requestID)
            }
        }
    }

    private static func perform(action: ActionKind, item: String, requestID: UUID, recording: CreationRecording,
                                reveal: (URL) -> Bool, create: () throws -> URL) throws -> ActionResult {
        if let previous = try recording.result(requestID) { return previous }
        let output = try create()
        // Save a durable success before attempting Finder presentation. Recovery never re-creates it.
        let pending = ActionResult(id: requestID, action: action, status: .succeeded, outputURL: output,
                                   message: "\(item)已创建，定位结果尚未确认。", revealStatus: .pending)
        do { try recording.finish(pending) }
        catch { throw CreationReceiptFailure(outputURL: output) }
        let selected = reveal(output)
        let result = ActionResult(id: requestID, action: action, status: .succeeded, outputURL: output,
                                  message: selected ? "\(item)已创建。" : "\(item)已创建，但未能定位。",
                                  completedAt: pending.completedAt, revealStatus: selected ? .selected : .failed)
        do { try recording.finish(result); return result }
        catch { return pending }
    }
}
