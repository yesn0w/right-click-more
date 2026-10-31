import Foundation

public protocol CreationRecording: AnyObject {
    func result(_ id: UUID) throws -> ActionResult?
    func recordProposedOutput(_ output: URL, for id: UUID) throws
    func finish(_ result: ActionResult) throws
}

public struct CreationReceiptFailure: Error {
    public let outputURL: URL
}

/// The caller holds the request claim and the directory's security-scoped access.
public enum FileCreationWorkflow {
    public static func run(_ type: BuiltinFileType, in directory: URL, root: URL, requestID: UUID,
                           recording: CreationRecording, reveal: (URL) -> Bool) throws -> ActionResult {
        if let previous = try recording.result(requestID) { return previous }
        let output = try FileService.create(type, in: directory, root: root, requestID: requestID) {
            try recording.recordProposedOutput($0, for: requestID)
        }
        // Save a durable success before attempting Finder presentation. Recovery never re-creates it.
        let pending = ActionResult(id: requestID, action: type.action, status: .succeeded, outputURL: output,
                                   message: "文件已创建，定位结果尚未确认。", revealStatus: .pending)
        do { try recording.finish(pending) }
        catch { throw CreationReceiptFailure(outputURL: output) }
        let selected = reveal(output)
        let result = ActionResult(id: requestID, action: type.action, status: .succeeded, outputURL: output,
                                  message: selected ? "\(type.displayName)文件已创建。" : "文件已创建，但未能定位。",
                                  completedAt: pending.completedAt, revealStatus: selected ? .selected : .failed)
        do { try recording.finish(result); return result }
        catch { return pending }
    }
}
