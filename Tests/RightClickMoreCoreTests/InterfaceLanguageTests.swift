import XCTest
import RightClickMoreCore

// C4: Both processes use the same language choice, including for receipts saved before localization.
final class InterfaceLanguageTests: XCTestCase {
    func testPreferredLanguageOrderAndExplicitChoice() {
        XCTAssertEqual(InterfaceLanguage.system.resolved(preferredLanguages: ["fr", "zh-Hant-TW", "en"]), .simplifiedChinese)
        XCTAssertEqual(InterfaceLanguage.system.resolved(preferredLanguages: ["en-GB", "zh-CN"]), .english)
        XCTAssertEqual(InterfaceLanguage.system.resolved(preferredLanguages: ["de"]), .english)
        XCTAssertEqual(InterfaceLanguage.english.resolved(preferredLanguages: ["zh-CN"]), .english)
        XCTAssertEqual(InterfaceLanguage.simplifiedChinese.resolved(preferredLanguages: ["en"]), .simplifiedChinese)
    }

    func testMenuAndHistoryUseSelectedLanguageWithoutChangingData() throws {
        let root = try XCTUnwrap(MenuEntry.makeS3(configuration: MenuConfiguration(), installedTerminals: []))
        let group = try XCTUnwrap(root.children.first)
        let txt = try XCTUnwrap(group.children.first { $0.creation?.fileType == .txt })
        let terminal = try XCTUnwrap(root.children.first { $0.terminal?.mode == .tab })
        XCTAssertEqual(InterfaceLanguage.english.menuTitle(group), "Create File")
        XCTAssertEqual(InterfaceLanguage.english.menuTitle(txt), "Text Document .txt")
        XCTAssertEqual(InterfaceLanguage.simplifiedChinese.menuTitle(txt), "文本文档 .txt")
        XCTAssertEqual(InterfaceLanguage.english.menuTitle(terminal), "Open Terminal in New Tab (choose an available terminal in settings)")
        XCTAssertEqual(InterfaceLanguage.english.message("文件夹已创建。"), "Folder created.")
        XCTAssertEqual(InterfaceLanguage.english.message("iTerm2 打开请求已提交。"), "Sent the request to iTerm2.")
        XCTAssertEqual(InterfaceLanguage.english.format("已上传 · %@", "周报 100%.docx"), "Uploaded · 周报 100%.docx")
        XCTAssertEqual(InterfaceLanguage.english.message("Warp 未能打开目标目录。/目录/100%"), "Warp couldn’t open the folder. /目录/100%")
    }
}
