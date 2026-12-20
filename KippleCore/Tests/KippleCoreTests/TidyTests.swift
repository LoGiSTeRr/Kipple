import XCTest
import CoreText
import ImageIO
import UniformTypeIdentifiers
@testable import KippleCore

// MARK: - Fixtures

enum Fixture {
    static func font(_ size: CGFloat) -> CTFont { CTFontCreateWithName("Helvetica" as CFString, size, nil) }

    /// A real PDF with a text layer.
    static func pdf(at url: URL, text: String) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { throw CocoaError(.fileWriteUnknown) }
        ctx.beginPDFPage(nil)
        draw(text, in: ctx, rect: box.insetBy(dx: 50, dy: 50), size: 14)
        ctx.endPDFPage()
        ctx.closePDF()
    }

    /// A PNG with large printed text, like a photographed receipt.
    static func image(at url: URL, text: String) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let size = CGSize(width: 1400, height: 900)
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw CocoaError(.fileWriteUnknown) }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        draw(text, in: ctx, rect: CGRect(origin: .zero, size: size).insetBy(dx: 60, dy: 60), size: 56)
        guard let image = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }

    static func draw(_ text: String, in ctx: CGContext, rect: CGRect, size: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font(size),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0, green: 0, blue: 0, alpha: 1),
        ]
        let framesetter = CTFramesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), CGPath(rect: rect, transform: nil), nil)
        CTFrameDraw(frame, ctx)
    }

    /// Mark a file as downloaded from a website, the way browsers do.
    static func setWhereFrom(_ url: URL, _ sources: [String]) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: sources, format: .binary, options: 0)
        let result = url.withUnsafeFileSystemRepresentation { path -> Int32 in
            guard let path else { return -1 }
            return data.withUnsafeBytes { setxattr(path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, data.count, 0, 0) }
        }
        XCTAssertEqual(result, 0)
    }

    static func age(_ url: URL, days: Double = 2) throws {
        let date = Date().addingTimeInterval(-days * 86_400)
        try FileManager.default.setAttributes([.modificationDate: date, .creationDate: date], ofItemAtPath: url.path)
    }
}

// MARK: - Reading

final class FileReaderTests: XCTestCase {
    func testReadsPDFText() throws {
        let home = try TempHome()
        let url = home.path("Downloads/168623.pdf")
        try Fixture.pdf(at: url, text: "INVOICE\nInvoice number 2026-0042\nDate: March 14, 2026\nTotal: €42.10")
        let facts = FileReader.facts(for: url)
        XCTAssertTrue(facts.text.contains("Invoice number"), facts.text)
        XCTAssertEqual(facts.pageCount, 1)
    }

    func testReadsTextInImagesOnDevice() throws {
        let home = try TempHome()
        let url = home.path("Downloads/IMG_4021.png")
        try Fixture.image(at: url, text: "RECEIPT\nTOTAL PAID 18.50 EUR")
        let facts = FileReader.facts(for: url)
        XCTAssertTrue(facts.text.uppercased().contains("RECEIPT"), "OCR read: \(facts.text)")
    }

    func testReadsDownloadSource() throws {
        let home = try TempHome()
        let url = try home.makeFile("Downloads/x.pdf", bytes: 10)
        try Fixture.setWhereFrom(url, ["https://www.amazon.de/gp/css/order", "https://www.amazon.de/"])
        XCTAssertEqual(FileReader.whereFroms(url).first, "https://www.amazon.de/gp/css/order")
    }

    func testRecognisesScreenshotsByName() {
        XCTAssertTrue(FileReader.isScreenshot(URL(fileURLWithPath: "/x/Screenshot 2026-03-14 at 10.22.01.png")))
        XCTAssertFalse(FileReader.isScreenshot(URL(fileURLWithPath: "/x/holiday.png")))
    }
}

// MARK: - Understanding

final class ClassifierTests: XCTestCase {
    private func facts(_ name: String, text: String, from: [String] = []) -> FileFacts {
        FileFacts(url: URL(fileURLWithPath: "/tmp/\(name)"), size: 1000, created: Date(timeIntervalSince1970: 1_700_000_000),
                  downloadedFrom: from, text: text)
    }

    func testInvoiceWithTotalDateAndSender() {
        let insight = Classifier.insight(for: facts("document (3).pdf", text: """
            Kitepost Hosting Ltd
            INVOICE
            Invoice number: KP-1192
            Invoice date: 9 October 2026
            Subtotal $1,400.00
            Total due $1,511.52
            """, from: ["https://billing.kitepost.com/invoices/1192"]),
            now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(insight.kind, .invoice)
        XCTAssertEqual(insight.amount, Money(amount: Decimal(string: "1511.52")!, currency: "$"))
        XCTAssertEqual(insight.organization, "Kitepost")
        XCTAssertNotNil(insight.date)
        XCTAssertGreaterThanOrEqual(insight.confidence, 0.5)
    }

    func testReceiptInEuropeanFormat() {
        let insight = Classifier.insight(for: facts("scan0001.pdf", text: "Quittung\nGesamt 1.234,56 €\nVielen Dank"))
        XCTAssertEqual(insight.kind, .receipt)
        XCTAssertEqual(insight.amount, Money(amount: Decimal(string: "1234.56")!, currency: "€"))
    }

    func testBoardingPassNeedsTwoSignals() {
        XCTAssertEqual(Classifier.insight(for: facts("a.pdf", text: "Boarding pass\nFlight LX 318\nGate B12 Seat 14A")).kind, .ticket)
        XCTAssertNotEqual(Classifier.insight(for: facts("b.pdf", text: "Meet me at the gate.")).kind, .ticket)
    }

    func testFileTypesWithoutReading() {
        XCTAssertEqual(Classifier.kindFromType(facts("Notion-3.12.0.dmg", text: "")), .installer)
        XCTAssertEqual(Classifier.kindFromType(facts("photos.zip", text: "")), .archive)
        XCTAssertEqual(Classifier.kindFromType(facts("budget.xlsx", text: "")), .spreadsheet)
        XCTAssertEqual(Classifier.kindFromType(facts("talk.key", text: "")), .presentation)
        XCTAssertEqual(Classifier.kindFromType(facts("clip.mov", text: "")), .video)
    }

    func testAmountsInManyFormats() {
        XCTAssertEqual(Classifier.parseNumber("1,234.56"), Decimal(string: "1234.56"))
        XCTAssertEqual(Classifier.parseNumber("1.234,56"), Decimal(string: "1234.56"))
        XCTAssertEqual(Classifier.parseNumber("1'250.00"), Decimal(string: "1250.00"))
        XCTAssertEqual(Classifier.parseNumber("42,10"), Decimal(string: "42.10"))
        XCTAssertEqual(Classifier.parseNumber("1.234"), Decimal(string: "1234"))
        XCTAssertEqual(Classifier.amount(in: "Item £3.00\nShipping £2.00\nTotal £5.00"), Money(amount: 5, currency: "£"))
        XCTAssertEqual(Money(amount: Decimal(string: "1250")!, currency: "CHF").formatted, "CHF 1,250.00")
    }

    func testSenderFromDownloadSite() {
        XCTAssertEqual(Classifier.siteName("https://www.amazon.co.uk/gp/your-account"), "Amazon")
        XCTAssertEqual(Classifier.siteName("https://pay.stripe.com/receipts/123"), "Stripe")
        XCTAssertEqual(Classifier.siteName("https://www.paypal.com/x"), "PayPal")
        XCTAssertNil(Classifier.siteName("https://mail.google.com/mail/u/0"), "mail sites say nothing about the sender")
        XCTAssertNil(Classifier.siteName("https://www.dropbox.com/s/abc/file.pdf"))
    }

    /// Found on a real Mac by the CI flow test: an invoice was named "Invoice invoice $96.00 …".
    func testADocumentsHeadingIsNeverTheSender() {
        XCTAssertNil(Classifier.cleanedOrganization("INVOICE"))
        XCTAssertNil(Classifier.cleanedOrganization("Receipt"))
        XCTAssertNil(Classifier.cleanedOrganization("Total due"))
        XCTAssertEqual(Classifier.cleanedOrganization("INVOICE Northwind Hosting"), "Northwind Hosting")
        XCTAssertEqual(Classifier.cleanedOrganization("Northwind Hosting"), "Northwind Hosting")
        XCTAssertEqual(Classifier.cleanedOrganization("Western Power bill"), "Western Power")
    }

    func testIgnoresFutureAndAncientDates() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(Classifier.documentDate(in: "Valid until 3 January 2099", now: now))
        XCTAssertNotNil(Classifier.documentDate(in: "Issued 3 January 2026", now: now))
    }
}

// MARK: - Naming

final class NamerTests: XCTestCase {
    func testGenericNames() {
        for name in ["document (3)", "IMG_4021", "168623", "download", "scan0001", "untitled", "DSC_0042", "3f2a9c81e4b7"] {
            XCTAssertTrue(Namer.isGeneric(name), name)
        }
        for name in ["Amazon invoice March", "Lease agreement signed", "Mum's birthday"] {
            XCTAssertFalse(Namer.isGeneric(name), name)
        }
    }

    func testPaperworkNameReadsLikeASentence() {
        let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/168623.pdf"))
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 10, day: 9, hour: 12).date!
        let insight = Insight(kind: .invoice, confidence: 0.9, date: date, organization: "Kitepost",
                              amount: Money(amount: Decimal(string: "1511.52")!, currency: "$"))
        XCTAssertEqual(Namer.newName(for: facts, insight: insight), "Kitepost invoice $1,511.52 2026-10-09.pdf")
    }

    /// Found by the CI flow test: with no sender the name began "invoice $96.00…".
    func testANameWithoutASenderStartsWithACapital() {
        let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/document (3).pdf"))
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 11, day: 12, hour: 12).date!
        let insight = Insight(kind: .invoice, confidence: 0.9, date: date,
                              amount: Money(amount: Decimal(string: "96")!, currency: "$"))
        XCTAssertEqual(Namer.newName(for: facts, insight: insight)?.first, "I")
    }

    func testKeepsGoodNamesAndUnsureFiles() {
        let good = FileFacts(url: URL(fileURLWithPath: "/tmp/Lease agreement signed.pdf"))
        XCTAssertNil(Namer.newName(for: good, insight: Insight(kind: .contract, confidence: 0.9)))
        let unsure = FileFacts(url: URL(fileURLWithPath: "/tmp/document.pdf"))
        XCTAssertNil(Namer.newName(for: unsure, insight: Insight(kind: .invoice, confidence: 0.3, organization: "X")))
    }

    func testSanitize() {
        XCTAssertEqual(Namer.sanitize("A/B: C   D. "), "A-B- C D")
        XCTAssertEqual(Namer.sanitize(String(repeating: "x", count: 300)).count, 120)
    }
}

// MARK: - Planning, applying, undoing

final class TidyFlowTests: XCTestCase {
    func testPlanApplyAndUndo() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let invoice = downloads.appendingPathComponent("168623.pdf")
        try Fixture.pdf(at: invoice, text: "Kitepost Hosting\nINVOICE\nInvoice number KP-1\nInvoice date: 9 October 2026\nTotal due $1,511.52")
        try Fixture.setWhereFrom(invoice, ["https://billing.kitepost.com/i/1"])
        let installer = try home.makeFile("Downloads/Notion-3.12.0.dmg", bytes: 5_000)
        let partial = try home.makeFile("Downloads/movie.mp4.crdownload", bytes: 100)
        let fresh = try home.makeFile("Downloads/just-now.txt", bytes: 10)
        try home.makeDir("Downloads/Some project")
        for url in [invoice, installer, partial] { try Fixture.age(url) }
        _ = fresh

        let planner = TidyPlanner(settings: TidySettings(destination: .documents), home: home.url)
        let plan = await planner.plan(folder: downloads)

        XCTAssertEqual(Set(plan.items.map(\.oldName)), ["168623.pdf", "Notion-3.12.0.dmg"])
        XCTAssertEqual(Set(plan.skipped.map(\.name)), ["movie.mp4.crdownload", "just-now.txt"])
        let invoiceItem = try XCTUnwrap(plan.items.first { $0.oldName == "168623.pdf" })
        XCTAssertEqual(invoiceItem.status, .ready)
        XCTAssertTrue(invoiceItem.newName.hasPrefix("Kitepost invoice $1,511.52"), invoiceItem.newName)
        XCTAssertEqual(invoiceItem.destinationFolder.lastPathComponent, "Invoices")
        let installerItem = try XCTUnwrap(plan.items.first { $0.oldName == "Notion-3.12.0.dmg" })
        XCTAssertEqual(installerItem.newName, "Notion-3.12.0.dmg", "installer names are kept")
        XCTAssertEqual(installerItem.destinationFolder.lastPathComponent, "Installers")

        // Apply
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let applier = TidyApplier(history: history, allowedSources: [downloads],
                                  allowedDestinations: [home.path("Documents")])
        let report = await applier.apply(plan.items, title: "Tidied Downloads")
        XCTAssertTrue(report.failed.isEmpty, "\(report.failed.map(\.reason))")
        XCTAssertEqual(report.batch.changes.count, 2)
        XCTAssertFalse(FileManager.default.fileExists(atPath: invoice.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: invoiceItem.destination.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.path("Documents/Installers/Notion-3.12.0.dmg").path))

        // Undo puts everything back, under the old names.
        let undo = await history.undo(batch: report.batch.id)
        XCTAssertEqual(undo.restored.count, 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: invoice.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: installer.path))
        let batches = await history.batches()
        XCTAssertTrue(batches.first?.isFullyUndone == true)
    }

    func testSameFolderDestination() async throws {
        let home = try TempHome()
        let desktop = try home.makeDir("Desktop")
        let zip = try home.makeFile("Desktop/stuff.zip", bytes: 100)
        try Fixture.age(zip)
        let plan = await TidyPlanner(settings: TidySettings(destination: .sameFolder), home: home.url).plan(folder: desktop)
        XCTAssertEqual(plan.items.first?.destinationFolder.path, desktop.appendingPathComponent("Archives").path)
    }

    func testNeverOverwritesAndRefusesOutsideFolders() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let a = try home.makeFile("Downloads/a.zip", bytes: 10)
        try home.makeFile("Documents/Archives/a.zip", bytes: 20) // already there
        let outsider = try home.makeFile("Elsewhere/b.zip", bytes: 10)
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let applier = TidyApplier(history: history, allowedSources: [downloads], allowedDestinations: [home.path("Documents")])
        func item(_ url: URL) -> TidyItem {
            TidyItem(source: url, insight: Insight(kind: .archive, confidence: 0.9), status: .nameKept, newName: url.lastPathComponent,
                     destinationFolder: home.path("Documents/Archives"), size: 10, isIncluded: true)
        }
        let report = await applier.apply([item(a), item(outsider)], title: "t")
        XCTAssertEqual(report.batch.changes.map(\.newName), ["a 2.zip"], "existing file kept, new one numbered")
        XCTAssertEqual(report.failed.map(\.item.oldName), ["b.zip"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: outsider.path))
    }

    func testRefusesProtectedLocations() async throws {
        let home = try TempHome()
        let pictures = try home.makeDir("Pictures")
        let inside = try home.makeFile("Pictures/Photos Library.photoslibrary/database/x.db", bytes: 10)
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let applier = TidyApplier(history: history, allowedSources: [pictures], allowedDestinations: [pictures])
        let item = TidyItem(source: inside, insight: Insight(kind: .other, confidence: 1), status: .ready, newName: "y.db",
                            destinationFolder: pictures, size: 10, isIncluded: true)
        let report = await applier.apply([item], title: "t")
        XCTAssertEqual(report.failed.first?.reason, "Kipple never touches this location.")
        XCTAssertTrue(FileManager.default.fileExists(atPath: inside.path))
    }

    func testCollidingNewNamesAreNumbered() {
        let folder = URL(fileURLWithPath: "/tmp/Invoices")
        func item(_ old: String) -> TidyItem {
            TidyItem(source: URL(fileURLWithPath: "/tmp/\(old)"), insight: Insight(kind: .invoice, confidence: 1), status: .ready,
                     newName: "Amazon invoice.pdf", destinationFolder: folder, size: 1, isIncluded: true)
        }
        let resolved = TidyPlanner.resolveCollisions([item("a.pdf"), item("b.pdf"), item("c.pdf")])
        XCTAssertEqual(resolved.map(\.newName), ["Amazon invoice.pdf", "Amazon invoice 2.pdf", "Amazon invoice 3.pdf"])
    }

    func testUndoRefusesToOverwrite() async throws {
        let home = try TempHome()
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let moved = try home.makeFile("Documents/new.pdf", bytes: 5)
        try home.makeFile("Downloads/old.pdf", bytes: 7) // something new took the old name
        let change = FileChange(kind: .rename, from: home.path("Downloads/old.pdf").path, to: moved.path, bytes: 5)
        try await history.record(ChangeBatch(title: "t", changes: [change]))
        let report = await history.undo(change: change.id)
        XCTAssertTrue(report.failed.first?.reason.hasPrefix("Another file is now at") == true)
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.path))
    }
}

// MARK: - Duplicates

final class DuplicateTests: XCTestCase {
    func testFindsExactCopiesOnly() async throws {
        let home = try TempHome()
        let original = try home.makeFile("Documents/report.pdf", bytes: 200_000)
        let data = try Data(contentsOf: original)
        try home.makeDir("Downloads")
        try data.write(to: home.path("Downloads/report (1).pdf"))
        try FileManager.default.createDirectory(at: home.path("Desktop"), withIntermediateDirectories: true)
        try data.write(to: home.path("Desktop/report copy.pdf"))
        var almost = data
        almost[almost.count - 1] ^= 0xFF
        try almost.write(to: home.path("Desktop/report-edited.pdf")) // same size, different content
        try home.makeFile("Desktop/other.bin", bytes: 200_000)

        let groups = await DuplicateFinder.find(in: [home.path("Documents"), home.path("Downloads"), home.path("Desktop")])
        XCTAssertEqual(groups.count, 1)
        let group = try XCTUnwrap(groups.first)
        XCTAssertEqual(group.files.count, 3)
        XCTAssertEqual(group.keep.lastPathComponent, "report.pdf", "keeps the one not named like a copy, outside Downloads")
        XCTAssertEqual(group.wastedBytes, 400_000)
    }

    func testTrashingExtrasIsRecordedAndUndoable() async throws {
        let home = try TempHome()
        let original = try home.makeFile("Documents/a.bin", bytes: 10_000)
        try Data(contentsOf: original).write(to: home.path("Documents/a copy.bin"))
        let groups = await DuplicateFinder.find(in: [home.path("Documents")])
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let trasher = FakeTrasher()
        let result = await DuplicateRemover(history: history, trasher: trasher).trashExtras(of: groups)
        XCTAssertEqual(trasher.trashed.map(\.lastPathComponent), ["a copy.bin"])
        XCTAssertEqual(result.batch.changes.first?.kind, .trash)
        let batches = await history.batches()
        XCTAssertEqual(batches.count, 1)
    }

    func testNeverRemovesTheLastCopy() async throws {
        let home = try TempHome()
        let group = DuplicateGroup(id: "x", size: 10,
                                   files: [DuplicateFile(url: home.path("gone.bin")), DuplicateFile(url: home.path("other.bin"))],
                                   keep: home.path("gone.bin"))
        let trasher = FakeTrasher()
        let result = await DuplicateRemover(history: ChangeHistory(fileURL: home.path("h.json")), trasher: trasher).trashExtras(of: [group])
        XCTAssertTrue(trasher.trashed.isEmpty)
        XCTAssertEqual(result.failed.count, 1)
    }

    func testHardLinksAreOneFileNotDuplicates() async throws {
        let home = try TempHome()
        let original = try home.makeFile("Documents/big.bin", bytes: 20_000)
        try FileManager.default.linkItem(at: original, to: home.path("Documents/big link.bin"))
        let groups = await DuplicateFinder.find(in: [home.path("Documents")])
        XCTAssertTrue(groups.isEmpty, "removing a hard link frees nothing, so it's not offered")
    }

    func testProjectToolFoldersAreLeftAlone() async throws {
        let home = try TempHome()
        let a = try home.makeFile("Documents/app/node_modules/lib/index.js", bytes: 8_000)
        try home.makeDir("Documents/app/node_modules/other")
        try Data(contentsOf: a).write(to: home.path("Documents/app/node_modules/other/index.js"))
        let groups = await DuplicateFinder.find(in: [home.path("Documents")])
        XCTAssertTrue(groups.isEmpty, "identical files inside node_modules belong to the project")
    }

    func testTheMusicLibraryIsLeftAlone() async throws {
        let home = try TempHome()
        let song = try home.makeFile("Music/Music/Media.localized/Music/Artist/Album/song.m4a", bytes: 9_000)
        try Data(contentsOf: song).write(to: home.path("Music/song copy.m4a"))
        let groups = await DuplicateFinder.find(in: [home.path("Music")])
        XCTAssertTrue(groups.isEmpty, "the Music app manages its own library: a copy inside it isn't Kipple's to remove")
        XCTAssertTrue(MediaLibrary.isAppManaged(home.path("Music/Music")))
        XCTAssertTrue(MediaLibrary.isAppManaged(home.path("Pictures/Photos Library.photoslibrary")))
        XCTAssertFalse(MediaLibrary.isAppManaged(home.path("Music/Podcasts I made")))
    }

    func testACopyThatChangedSinceTheSearchStays() async throws {
        let home = try TempHome()
        let original = try home.makeFile("Documents/a.bin", bytes: 10_000)
        let copy = home.path("Documents/a copy.bin")
        try Data(contentsOf: original).write(to: copy)
        let groups = await DuplicateFinder.find(in: [home.path("Documents")])
        try Data(repeating: 7, count: 12_000).write(to: copy)   // edited after the search
        let trasher = FakeTrasher()
        let result = await DuplicateRemover(history: ChangeHistory(fileURL: home.path("h.json")), trasher: trasher)
            .trashExtras(of: groups)
        XCTAssertTrue(trasher.trashed.isEmpty)
        XCTAssertEqual(result.failed.count, 1)
    }

    func testUndoNeverMovesADifferentFileThatTookTheName() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let a = try home.makeFile("Downloads/a.pdf", bytes: 10)
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let applier = TidyApplier(history: history, allowedSources: [downloads], allowedDestinations: [home.path("Documents")])
        let item = TidyItem(source: a, insight: Insight(kind: .invoice, confidence: 1), status: .ready, newName: "Invoice.pdf",
                            destinationFolder: home.path("Documents/Invoices"), size: 10, isIncluded: true)
        let report = await applier.apply([item], title: "t")
        let moved = try XCTUnwrap(report.batch.changes.first)
        XCTAssertNotNil(moved.fileNumber)
        // The user deletes the sorted file, and a different one arrives under the same name.
        try FileManager.default.removeItem(atPath: moved.to)
        try Data(count: 99).write(to: URL(fileURLWithPath: moved.to))
        let undo = await history.undo(batch: report.batch.id)
        XCTAssertEqual(undo.restored.count, 0)
        XCTAssertEqual(undo.failed.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.to), "the newcomer stays where it is")
        XCTAssertFalse(FileManager.default.fileExists(atPath: a.path))
    }

    func testAFileThatChangedSinceItWasReadIsNotRenamed() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let doc = try home.makeFile("Downloads/document.pdf", bytes: 10)
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let applier = TidyApplier(history: history, allowedSources: [downloads], allowedDestinations: [home.path("Documents")])
        let item = TidyItem(source: doc, insight: Insight(kind: .invoice, confidence: 1), status: .ready,
                            newName: "Amazon invoice.pdf", destinationFolder: home.path("Documents/Invoices"), size: 10, isIncluded: true)
        // A new download replaces it under the same name before the user presses Sort.
        try Data(count: 500).write(to: doc)
        let report = await applier.apply([item], title: "t")
        XCTAssertTrue(report.batch.changes.isEmpty)
        XCTAssertEqual(report.failed.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: doc.path))
    }

    func testDuplicatesNeverReachIntoAPhotoOrMusicAppsCatalogFolder() async throws {
        let home = try TempHome()
        let pictures = try home.makeDir("Pictures")
        let original = try home.makeFile("Pictures/Shoot/IMG_1.CR3", bytes: 2_000_000)
        try FileManager.default.createDirectory(at: home.path("Pictures/Lightroom Photos"), withIntermediateDirectories: true)
        try Data().write(to: home.path("Pictures/Lightroom Photos/Catalog.lrcat"))
        let copy = home.path("Pictures/Lightroom Photos/IMG_1.CR3")
        try FileManager.default.copyItem(at: original, to: copy)
        let found = DuplicateFinder.files(in: pictures, minimumSize: 1)
        // Compared by folder and name: macOS may spell the temporary folder /private/var or /var.
        XCTAssertTrue(found.contains { $0.file.url.lastPathComponent == original.lastPathComponent
            && $0.file.url.deletingLastPathComponent().lastPathComponent == "Shoot" })
        XCTAssertFalse(found.contains { $0.file.url.lastPathComponent == "IMG_1.CR3" && $0.file.url.path.contains("Lightroom") },
                       "a file Lightroom's catalog points at is never offered as a duplicate")
    }
}
