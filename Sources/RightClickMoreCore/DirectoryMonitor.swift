import Foundation
import Darwin

public final class DirectoryMonitor {
    private let source: DispatchSourceFileSystemObject

    public init(url: URL, onChange: @escaping () -> Void) throws {
        let descriptor = open(url.path, O_EVTONLY | O_CLOEXEC)
        guard descriptor >= 0 else { throw AtomicFile.posixFailure() }
        source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor,
                    eventMask: [.write, .rename, .delete], queue: .main)
        source.setEventHandler(handler: onChange)
        source.setCancelHandler { close(descriptor) }
        source.resume()
    }

    deinit { source.cancel() }
}
