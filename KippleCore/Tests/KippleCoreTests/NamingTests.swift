import XCTest
import AVFoundation
import AppKit
import Vision
@testable import KippleCore

/// "Every file read and given a clear name": the promise on the homepage, kind by kind.
final class NamingTests: XCTestCase {
    private var home: TempHome!
    override func setUpWithError() throws { home = try TempHome() }

    /// The name Kipple suggests for a file, the way the app gets it. Nil when it keeps the name.
    private func suggested(_ url: URL) async -> String? {
        let facts = await FileReader.readMedia(FileReader.facts(for: url))
        return Namer.newName(for: facts, insight: Classifier.insight(for: facts))
    }

    private func file(_ name: String, _ text: String) throws -> URL {
        let url = home.path("Downloads/\(name)")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }

    /// A real, compressed zip made by macOS' own zip, with these files in it.
    private func zip(_ name: String, _ files: [(String, String)]) throws -> URL {
        let folder = home.path("Zips/\(UUID().uuidString)")
        for (path, text) in files {
            let url = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        let target = home.path("Downloads/\(name)")
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try run("/usr/bin/zip", ["-qr", "-X", target.path, "."], in: folder)
        return target
    }

    private func run(_ tool: String, _ arguments: [String], in folder: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.currentDirectoryURL = folder
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, tool)
    }

    /// A picture with a headline and smaller text under it.
    private func picture(_ name: String, headline: String, text: String) throws -> URL {
        let url = home.path("Downloads/\(name)")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 1600, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1600, height: 1000))
        Fixture.draw(headline, in: context, rect: CGRect(x: 80, y: 700, width: 1440, height: 200), size: 96)
        Fixture.draw(text, in: context, rect: CGRect(x: 80, y: 80, width: 1440, height: 560), size: 34)
        let target = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(target, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(target))
        return url
    }

    private func pdf(_ name: String, headline: String, text: String, ownTitle: String? = nil) throws -> URL {
        let url = home.path("Downloads/\(name)")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        let info = ownTitle.map { [kCGPDFContextTitle as String: $0] as CFDictionary }
        let context = try XCTUnwrap(CGContext(url as CFURL, mediaBox: &box, info))
        context.beginPDFPage(nil)
        Fixture.draw("Page 1 of 3", in: context, rect: CGRect(x: 50, y: 750, width: 500, height: 24), size: 9)
        Fixture.draw(headline, in: context, rect: CGRect(x: 50, y: 620, width: 500, height: 100), size: 28)
        Fixture.draw(text, in: context, rect: CGRect(x: 50, y: 80, width: 500, height: 500), size: 12)
        context.endPDFPage()
        context.closePDF()
        return url
    }

    private let prose = """
        The garden behind the house needs new beds before the spring, and the old shed has to go.
        This text explains what we want to plant, where the water comes from and who does what.
        Nothing in it is a heading, so none of it should end up in the name of the file.
        """

    // MARK: The three names on the homepage

    /// The homepage shows these names as what Kipple makes. If one of them changes here, change it there.
    func testTheNamesOnTheHomepageAreReal() async throws {
        let invoice = home.path("Downloads/168623.pdf")
        try Fixture.pdf(at: invoice, text: "Kitepost Hosting\nINVOICE\nInvoice number KP-1\nInvoice date: 9 October 2026\nTotal due $1,511.52")
        try Fixture.setWhereFrom(invoice, ["https://billing.kitepost.com/i/1"])
        let invoiceName = await suggested(invoice)
        XCTAssertEqual(invoiceName, "Kitepost invoice $1,511.52 2026-10-09.pdf")

        let taken = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 11, day: 4, hour: 18, minute: 22, second: 5).date!
        let photo = FileFacts(url: URL(fileURLWithPath: "/tmp/IMG_4021.HEIC"), photoDate: taken, subject: PictureReader.subject(labels: ["beach", "sky", "people"]))
        XCTAssertEqual(Namer.newName(for: photo, insight: Classifier.insight(for: photo)), "Beach 2026-11-04 at 18.22.05.HEIC")

        let shot = try picture("Screenshot 2026-11-13 at 10.15.02.png", headline: "Flight status",
                               text: "KP 204 leaves at 10:40 from gate B7.\nBoarding starts in ten minutes.\nPlease have your papers ready.")
        let shotName = await suggested(shot)
        XCTAssertEqual(shotName, "Flight status screenshot 2026-11-13 at 10.15.02.png")
    }

    // MARK: Which names say nothing

    func testNamesThatSayLittle() {
        for name in ["Report", "report (2)", "Presentation1", "Book1", "Untitled design (3)", "New Recording 5", "final version 2", "Dokument1",
                     "Screenshot 2026-11-13 at 10.15.02", "Screen Recording 2026-11-13 at 10.15.02", "Bildschirmfoto 2026-11-13 um 10.15.02",
                     "WhatsApp Image 2026-12-01 at 10.22.33 (1)", "ChatGPT Image Dec 1, 2026, 10_22_33 AM", "Gemini_Generated_Image_x8a7bd",
                     "IMG_E4021 (1)", "IMG_4021 copy", "PXL_20261101_101502123.PORTRAIT", "IMG-20261101-WA0012", "RPReplay_Final1733050000",
                     "GfKxYwWWsAA", "3f2a9c81-e4b7-4c1d-9a55-0f0e8d7c6b5a", "Track 01", "bnmtrwqz", "invite", "contact-1", "download.tar"] {
            XCTAssertTrue(Namer.saysLittle(name), name)
        }
        for name in ["Amazon invoice March", "Mum's birthday", "IMG_4021 Anna's birthday", "Track 01 So What", "Meeting notes", "Budget 2026",
                     "Beach 2026-11-04 at 18.22.05", "Flight status screenshot 2026-11-13 at 10.15.02", "DaisyDisk", "MacBookProUser", "合同",
                     "Installer from Figma", "Kipple-1.0", "thesis_v3"] {
            XCTAssertFalse(Namer.saysLittle(name), name)
        }
    }

    /// The pattern for camera names must not hang on a long name (it once tried every way to split the digits).
    func testLongNamesAreJudgedQuickly() {
        let started = Date()
        _ = Namer.saysLittle("IMG_" + String(repeating: "1234567890", count: 20) + "!")
        _ = Namer.saysLittle(String(repeating: "a1_", count: 80))
        XCTAssertLessThan(Date().timeIntervalSince(started), 1)
    }

    func testTheTimeInTheOldNameIsKept() {
        XCTAssertEqual(Namer.stamp(in: "Screenshot 2026-11-13 at 10.15.02"), "2026-11-13 at 10.15.02")
        XCTAssertEqual(Namer.stamp(in: "Screenshot 2026-11-13 at 1.15.02\u{202F}PM"), "2026-11-13 at 13.15.02")
        XCTAssertEqual(Namer.stamp(in: "Screenshot 2026-11-13 at 12.15.02 AM"), "2026-11-13 at 00.15.02")
        XCTAssertEqual(Namer.stamp(in: "VID_20261113_101502"), "2026-11-13 at 10.15.02")
        XCTAssertEqual(Namer.stamp(in: "PXL_20261113_101502123"), "2026-11-13 at 10.15.02")
        XCTAssertEqual(Namer.stamp(in: "IMG-20261113-WA0012"), "2026-11-13")
        XCTAssertNil(Namer.stamp(in: "IMG_4021"))
        XCTAssertNil(Namer.stamp(in: "20269913"), "not a date")
        XCTAssertNil(Namer.stamp(in: "8820261113"), "part of a longer number")
    }

    /// A second look at a tidied folder changes nothing.
    func testNamesKippleGaveAreLeftAlone() {
        let taken = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 11, day: 4, hour: 18, minute: 22, second: 5).date!
        for name in ["Photo 2026-11-04 at 18.22.05.jpg", "Photo 2026-11-04 at 18.22.05 2.jpg", "Beach 2026-11-04 at 18.22.05 3.jpg"] {
            let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/\(name)"), photoDate: taken)
            XCTAssertNil(Namer.newName(for: facts, insight: Classifier.insight(for: facts)), name)
        }
    }

    // MARK: Titles

    func testTitlesAreTidied() {
        XCTAssertEqual(TitleFinder.clean("Microsoft Word - Garden plan.docx"), "Garden plan")
        XCTAssertEqual(TitleFinder.clean("  A   plan\nfor spring. "), "A plan for spring")
        XCTAssertEqual(TitleFinder.clean("garden_plan_spring"), "garden plan spring")
        XCTAssertEqual(TitleFinder.clean("Harbour® Garden™ guide"), "Harbour Garden guide")
        for nothing in ["Document1", "PowerPoint Presentation", "Untitled", "Page 1 of 3", "14.11.2026 10:22", "www.example.com", "anna@example.com",
                        "https://example.com/x", "Slide 1", "", "---", "INV-2026-0042"] {
            XCTAssertNil(TitleFinder.clean(nothing), nothing)
        }
        let long = String(repeating: "garden plan ", count: 20)
        XCTAssertLessThanOrEqual(TitleFinder.clean(long)?.count ?? 999, 80)
        XCTAssertTrue(TitleFinder.clean(long)?.hasSuffix("plan") == true || TitleFinder.clean(long)?.hasSuffix("garden") == true)
    }

    func testTheHeadingOfAPageIsItsLargestText() {
        typealias Line = TitleFinder.Line
        let body = (0..<12).map { Line("Ordinary text number \($0) that goes on for a while.", 12) }
        XCTAssertEqual(TitleFinder.title(in: [Line("Page 1", 9), Line("The garden", 28), Line("in spring", 28)] + body), "The garden in spring")
        XCTAssertEqual(TitleFinder.title(in: [Line("2026", 40), Line("Garden plan", 24)] + body), "Garden plan", "a large number isn't a title")
        XCTAssertEqual(TitleFinder.title(in: [Line("Garden plan", 12)] + body), "Garden plan", "no larger text: the first line, if it's a heading")
        XCTAssertNil(TitleFinder.title(in: body), "a sentence isn't a heading")
        XCTAssertNil(TitleFinder.title(in: [Line("Garden plan", 12)] + body, orFirstLine: false))
        XCTAssertNil(TitleFinder.title(in: [Line("Dear Anna", 12)] + body))
        XCTAssertNil(TitleFinder.title(in: []))
    }

    func testPDFs() async throws {
        let plan = await suggested(try pdf("document (3).pdf", headline: "Garden plan for the spring", text: prose))
        XCTAssertEqual(plan, "Garden plan for the spring.pdf")
        let titled = await suggested(try pdf("3f2a9c81e4b7.pdf", headline: "Garden plan", text: prose, ownTitle: "Microsoft Word - Garden plan.docx"))
        XCTAssertEqual(titled, "Garden plan.pdf")
        let stale = await suggested(try pdf("scan0001.pdf", headline: "Garden plan", text: prose, ownTitle: "Quarterly Sales Template"))
        XCTAssertEqual(stale, "Garden plan.pdf", "a title the pages don't mention is left over from another document")
        let chosen = await suggested(try pdf("Ideas for the garden.pdf", headline: "Garden plan", text: prose))
        XCTAssertNil(chosen, "a name a person chose stays")
    }

    func testTextAndWordFiles() async throws {
        let notes = await suggested(try file("untitled.txt", "\n# Garden plan\n\n\(prose)"))
        XCTAssertEqual(notes, "Garden plan.txt")
        let letter = await suggested(try file("document.txt", "Dear Anna,\nthank you for the seeds."))
        XCTAssertNil(letter)
        let code = await suggested(try file("untitled.py", "Garden = 1\nprint(Garden)"))
        XCTAssertNil(code)

        let text = NSMutableAttributedString(string: "Garden plan for the spring\n", attributes: [.font: NSFont.systemFont(ofSize: 26)])
        text.append(NSAttributedString(string: prose, attributes: [.font: NSFont.systemFont(ofSize: 12)]))
        let word = home.path("Downloads/Document1.docx")
        try text.data(from: NSRange(location: 0, length: text.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML])
            .write(to: word)
        let wordName = await suggested(word)
        XCTAssertEqual(wordName, "Garden plan for the spring.docx")
    }

    func testAContractWithoutASenderGetsItsOwnTitle() {
        let day = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 9, day: 1, hour: 12).date!
        let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/scan0004.pdf"), title: "Residential lease agreement")
        XCTAssertEqual(Namer.newName(for: facts, insight: Insight(kind: .contract, confidence: 0.9, date: day)), "Residential lease agreement 2026-09-01.pdf")
        XCTAssertNil(Namer.newName(for: facts, insight: Insight(kind: .contract, confidence: 0.3, date: day)), "not sure: nothing changes")
    }

    // MARK: Slides, spreadsheets, web pages

    func testPresentations() async throws {
        func slide(_ shapes: String) -> String { "<p:sld><p:cSld><p:spTree>\(shapes)</p:spTree></p:cSld></p:sld>" }
        func shape(_ type: String?, _ text: String) -> String {
            "<p:sp><p:nvSpPr><p:nvPr>\(type.map { "<p:ph type=\"\($0)\"/>" } ?? "")</p:nvPr></p:nvSpPr><p:txBody><a:p><a:r><a:t>\(text)</a:t></a:r></a:p></p:txBody></p:sp>"
        }
        let core = "<cp:coreProperties><dc:title>PowerPoint Presentation</dc:title></cp:coreProperties>"
        let deck = await suggested(try zip("Presentation1.pptx", [
            ("docProps/core.xml", core),
            ("ppt/slides/slide1.xml", slide(shape(nil, "Company name here") + shape("ctrTitle", "Garden &amp; </a:t></a:r><a:r><a:t>terrace"))),
        ]))
        XCTAssertEqual(deck, "Garden & terrace.pptx")
        let empty = await suggested(try zip("Presentation2.pptx", [("docProps/core.xml", core), ("ppt/slides/slide1.xml", slide(""))]))
        XCTAssertNil(empty)
    }

    func testSpreadsheets() async throws {
        func workbook(_ sheet: String) -> String { "<workbook><sheets><sheet name=\"\(sheet)\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>" }
        let named = await suggested(try zip("Book1.xlsx", [("xl/workbook.xml", workbook("Household 2026"))]))
        XCTAssertEqual(named, "Household 2026.xlsx")
        let columns = await suggested(try zip("Book2.xlsx", [
            ("xl/workbook.xml", workbook("Sheet1")),
            ("xl/sharedStrings.xml", "<sst><si><t>Date</t></si><si><t>Shop</t></si><si><r><t>Am</t></r><r><t>ount</t></r></si></sst>"),
            ("xl/worksheets/sheet1.xml", "<worksheet><sheetData><row r=\"1\"><c r=\"A1\" t=\"s\"><v>0</v></c><c r=\"B1\" t=\"s\"><v>1</v></c><c r=\"C1\" t=\"s\"><v>2</v></c></row></sheetData></worksheet>"),
        ]))
        XCTAssertEqual(columns, "Table of Date, Shop, Amount.xlsx")
        let csv = await suggested(try file("export-2026-12-01.csv", "Date;\"Shop; branch\";Amount;Card\n1.12.2026;Bakery;3,20;x"))
        XCTAssertEqual(csv, "Table of Date, Shop; branch, Amount 2026-12-01.csv")
        let numbers = await suggested(try file("data.csv", "1,2,3\n4,5,6"))
        XCTAssertNil(numbers)
    }

    func testWebPages() async throws {
        let page = await suggested(try file("index.html", "<html><head><title>Caf&eacute; &amp; garden &#8211; opening hours</title></head></html>"))
        XCTAssertEqual(page, "Café & garden – opening hours.html")
    }

    // MARK: Books, archives

    func testBooks() async throws {
        let book = await suggested(try zip("3f2a9c81e4b7.epub", [
            ("META-INF/container.xml", "<container><rootfiles><rootfile full-path=\"OEBPS/content.opf\"/></rootfiles></container>"),
            ("OEBPS/content.opf", "<package><metadata><dc:title>The Secret Garden</dc:title><dc:creator opf:role=\"aut\">Frances Hodgson Burnett</dc:creator></metadata></package>"),
        ]))
        XCTAssertEqual(book, "Frances Hodgson Burnett - The Secret Garden.epub")

        func number(_ n: Int) -> Data { Data([UInt8(n >> 24 & 255), UInt8(n >> 16 & 255), UInt8(n >> 8 & 255), UInt8(n & 255)]) }
        let title = Data("The Secret Garden".utf8), author = Data("Frances Hodgson Burnett".utf8)
        var extra = Data("EXTH".utf8)
        for part in [number(12 + 8 + author.count), number(1), number(100), number(8 + author.count), author] { extra.append(part) }
        var record = Data(count: 16)
        for part in [Data("MOBI".utf8), number(232), Data(count: 224)] { record.append(part) }
        record.replaceSubrange(84..<88, with: number(record.count + extra.count))
        record.replaceSubrange(88..<92, with: number(title.count))
        record.replaceSubrange(128..<132, with: number(0x40))
        var kindle = Data(count: 60)
        kindle.append(Data("BOOKMOBI".utf8))
        kindle.append(Data(count: 20))
        kindle.replaceSubrange(78..<82, with: number(88))
        for part in [record, extra, title] { kindle.append(part) }
        let url = home.path("Downloads/B00ABC1234.azw3")
        try kindle.write(to: url)
        let name = await suggested(url)
        XCTAssertEqual(name, "Frances Hodgson Burnett - The Secret Garden.azw3")
    }

    func testArchives() async throws {
        let folder = await suggested(try zip("archive.zip", [("Garden plan/a.txt", "a"), ("Garden plan/b/c.txt", "b")]))
        XCTAssertEqual(folder, "Garden plan.zip")
        let tar = home.path("Downloads/download.tar.gz")
        let source = home.path("Source")
        try FileManager.default.createDirectory(at: source.appendingPathComponent("garden-tools/src"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: source.appendingPathComponent("garden-tools/src/main.c"))
        try run("/usr/bin/tar", ["-czf", tar.path, "garden-tools"], in: source)
        let tarName = await suggested(tar)
        XCTAssertEqual(tarName, "Garden-tools.tar.gz")

        XCTAssertEqual(TitleFinder.archive(paths: ["Budget.xlsx"]), "Budget")
        XCTAssertEqual(TitleFinder.archive(paths: (1...24).map { "IMG_\($0 + 4000).jpg" }), "24 pictures")
        XCTAssertEqual(TitleFinder.archive(paths: ["files/", "files/Budget.xlsx", "__MACOSX/files/._Budget.xlsx"]), "Budget")
        XCTAssertEqual(TitleFinder.archive(paths: ["Budget.xlsx", "Lease.pdf"]), "Budget and Lease")
        XCTAssertEqual(TitleFinder.archive(paths: ["Budget.xlsx", "Lease.pdf", "Garden/a.txt", "Garden/b.txt", "x.bin"]), "Budget, Lease and 2 more")
        XCTAssertNil(TitleFinder.archive(paths: ["1.bin", "2.dat"]))
        XCTAssertNil(TitleFinder.archive(paths: []))
    }

    /// Downloads can be broken, or lie about themselves. Nothing may crash or hang on them.
    func testBrokenArchivesAreHarmless() throws {
        let good = try Data(contentsOf: zip("good.zip", [("Garden plan/a.txt", String(repeating: "garden ", count: 500))]))
        let url = home.path("Downloads/broken.zip")
        var random = SystemRandomNumberGenerator()
        for round in 0..<300 {
            var data = good
            if round % 3 == 0 { data = data.prefix(Int.random(in: 0...data.count, using: &random)) }
            for _ in 0..<8 where !data.isEmpty { data[data.startIndex + Int.random(in: 0..<data.count, using: &random)] = UInt8.random(in: 0...255, using: &random) }
            try data.write(to: url)
            if let zip = ZipReader(url: url) { for entry in zip.entries { _ = zip.data(entry.name) } }
        }
        for name in ["x.tar", "x.tgz", "x.torrent", "x.mobi", "x.epub", "x.pptx", "x.ics", "x.eml"] {
            for bytes in [Data(), Data([0x1F, 0x8B]), Data([0x1F, 0x8B, 8, 0xFF, 0, 0, 0, 0, 0, 0, 0xFF, 0xFF]), Data(repeating: 0xFF, count: 700), good] {
                let url = home.path("Downloads/\(name)")
                try bytes.write(to: url)
                _ = FileReader.titleInside(FileFacts(url: url))
            }
        }
    }

    // MARK: Calendar, contacts, mail, torrents: named, but they stay where they are

    func testInvitesContactsMailAndTorrents() async throws {
        let event = "BEGIN:VCALENDAR\r\nBEGIN:VTIMEZONE\r\nDTSTART:19701025T030000\r\nEND:VTIMEZONE\r\nBEGIN:VEVENT\r\nDTSTART;TZID=Europe/Lisbon:20270109T190000\r\nSUMMARY;LANGUAGE=en:Dinner with An\r\n na\\, 7 pm\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
        let invite = try file("invite (2).ics", event)
        let named = TidyPlanner.makeItem(for: invite, folder: home.path("Downloads"), settings: TidySettings(), home: home.url, now: Date())
        XCTAssertEqual(named.newName, "Dinner with Anna, 7 pm 2027-01-09.ics")
        XCTAssertEqual(named.status, .ready)
        XCTAssertFalse(named.isMoved, "Kipple has no folder for invites")

        let card = await suggested(try file("contact-1.vcf", "BEGIN:VCARD\r\nFN:Anna Keller\r\nEND:VCARD\r\n"))
        XCTAssertEqual(card, "Anna Keller.vcf")
        XCTAssertEqual(FileReader.contactTitle("FN:Anna\nFN:Ben\nFN:Cleo"), "3 contacts")

        XCTAssertEqual(FileReader.mailTitle("From: a@b.c\r\nSubject: =?UTF-8?Q?Caf=C3=A9_opening?=\r\n =?utf-8?B?IGhvdXJz?=\r\n\r\nSubject: no"), "Café opening hours")
        XCTAssertEqual(FileReader.mailTitle("Subject: Garden plan\n\nHello"), "Garden plan")
        XCTAssertNil(FileReader.mailTitle("Subject: =?koi8-r?B?8NLJ18XU?=\n\n"), "an old encoding isn't guessed")
        XCTAssertEqual(FileReader.torrentTitle(try file("x.torrent", "d8:announce3:url4:infod6:lengthi1e4:name21:ubuntu-26.04-desk.isoe")), "ubuntu-26.04-desk")
    }

    // MARK: Pictures, sound, video

    func testPictures() async throws {
        let poster = await suggested(try picture("image (3).png", headline: "Garden opening", text: "Come and see the new beds and the terrace.\nEverybody is welcome from ten."))
        XCTAssertEqual(poster, "Garden opening.png")
        let shot = await suggested(try picture("Screenshot 2026-11-13 at 10.15.02.png", headline: "", text: "Only small text here.\nNothing stands out.\nThe name stays."))
        XCTAssertNil(shot, "no clear headline: macOS' own name is the best there is")
        let phone = FileFacts(url: URL(fileURLWithPath: "/tmp/IMG-20261113-WA0012.jpg"), subject: "Dog")
        XCTAssertEqual(Namer.newName(for: phone, insight: Classifier.insight(for: phone)), "Dog 2026-11-13.jpg")
    }

    /// A receipt photographed with a phone is filed as a receipt; a photo with a sign in it stays a photo.
    func testPhotographedReceipts() {
        let taken = Date(timeIntervalSince1970: 1_793_800_000)
        let slip = "Corner Café\nRECEIPT\nThank you for your purchase\nCoffee 3.80\nCake 11.00\nTOTAL EUR 14.80\nPaid by card\n12 November 2026"
        let receipt = FileFacts(url: URL(fileURLWithPath: "/tmp/IMG_8812.HEIC"), text: slip, photoDate: taken)
        let insight = Classifier.insight(for: receipt)
        XCTAssertEqual(insight.kind, .receipt)
        XCTAssertEqual(Namer.newName(for: receipt, insight: insight)?.hasSuffix("2026-11-12.HEIC"), true)
        let sign = FileFacts(url: URL(fileURLWithPath: "/tmp/IMG_8813.HEIC"), text: "HOTEL\nReception on the left, please ring the bell after ten in the evening", photoDate: taken)
        XCTAssertEqual(Classifier.insight(for: sign).kind, .photo)
    }

    /// The heading of a medical letter can be a diagnosis. It never goes into a name.
    func testMedicalHeadingsStayOutOfNames() {
        let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/scan0001.pdf"), title: "Results of your skin test")
        XCTAssertNil(Namer.newName(for: facts, insight: Insight(kind: .medical, confidence: 0.9)))
    }

    /// Every label Kipple names a picture by must exist in this macOS, or it would never be found.
    func testPictureLabelsExist() throws {
        let known = Set(try VNClassifyImageRequest().supportedIdentifiers())
        XCTAssertEqual(PictureReader.names.map(\.label).filter { !known.contains($0) }, [])
        XCTAssertGreaterThan(PictureReader.names.count, 100)
        XCTAssertEqual(Set(PictureReader.names.map(\.label)).count, PictureReader.names.count, "a label is listed twice")
        XCTAssertEqual(PictureReader.subject(labels: ["snow", "skiing", "mountain", "people"]), "Skiing")
        XCTAssertNil(PictureReader.subject(labels: ["outdoor", "structure"]))
    }

    func testSoundAndVideo() async throws {
        func name(_ file: String, title: String? = nil, author: String? = nil, subject: String? = nil, date: Date? = nil, from: [String] = []) -> String? {
            let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/\(file)"), created: Date(), downloadedFrom: from, photoDate: date, title: title, author: author, subject: subject)
            return Namer.newName(for: facts, insight: Classifier.insight(for: facts))
        }
        let taken = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 11, day: 4, hour: 18, minute: 22, second: 5).date!
        XCTAssertEqual(name("Track 01.mp3", title: "So What", author: "Miles Davis"), "Miles Davis - So What.mp3")
        XCTAssertEqual(name("New Recording 5.m4a", date: taken), "Recording 2026-11-04 at 18.22.05.m4a")
        XCTAssertEqual(name("IMG_4021.MOV", subject: "Beach", date: taken), "Beach video 2026-11-04 at 18.22.05.MOV")
        XCTAssertEqual(name("VID_20261113_101502.mp4"), "Video 2026-11-13 at 10.15.02.mp4")
        XCTAssertEqual(name("video (1).mp4", from: ["https://www.vimeo.com/1"]), "Video from Vimeo.mp4")
        XCTAssertEqual(name("setup.dmg", from: ["https://www.figma.com/download"]), "Installer from Figma.dmg")
        XCTAssertNil(name("video (1).mp4"), "nothing to go by, not even a date the recorder wrote")
    }

    /// A real film file: its title and the time it was taken are read from inside it.
    func testReadsFilmFiles() async throws {
        func film(_ name: String, _ metadata: [(AVMetadataIdentifier, String)]) async throws -> URL {
            let url = home.path("Downloads/\(name)")
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
            writer.metadata = metadata.map { key, value in
                let item = AVMutableMetadataItem()
                item.identifier = key
                item.value = value as NSString
                item.dataType = kCMMetadataBaseDataType_UTF8 as String
                return item
            }
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 240])
            let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
            writer.add(input)
            XCTAssertTrue(writer.startWriting(), "\(String(describing: writer.error))")
            writer.startSession(atSourceTime: .zero)
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_32BGRA, nil, &buffer)
            for i in 0..<10 {
                while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
                frames.append(try XCTUnwrap(buffer), withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 10))
            }
            input.markAsFinished()
            await writer.finishWriting()
            XCTAssertEqual(writer.status, .completed, "\(String(describing: writer.error))")
            return url
        }
        let titled = await suggested(try await film("movie.mov", [(.quickTimeMetadataTitle, "Garden opening")]))
        XCTAssertEqual(titled, "Garden opening.mov")
        let dated = await suggested(try await film("IMG_4021.MOV", [(.quickTimeMetadataCreationDate, "2026-11-04T18:22:05+0000")]))
        // What a black frame shows is anyone's guess; the day it was filmed isn't.
        XCTAssertEqual(dated?.contains("ideo 2026-11-0"), true, dated ?? "nil")
        let broken = await suggested(try file("video.mp4", "not a film"))
        XCTAssertNil(broken)
    }

    /// The pictures macOS ships with: flowers and animals are named as such.
    func testNamesRealPictures() throws {
        let folder = URL(fileURLWithPath: "/Library/User Pictures")
        var named: [String] = []
        let walk = FileManager.default.enumerator(atPath: folder.path)
        while let path = walk?.nextObject() as? String {
            guard [".heic", ".tif", ".jpg"].contains(where: { path.hasSuffix($0) }) else { continue }
            guard named.count < 60, let image = FileReader.loadImage(folder.appendingPathComponent(path), maxPixel: 1_000) else { continue }
            named.append("\(path): \(PictureReader.subject(of: image) ?? "-")")
        }
        print("pictures named:\n" + named.joined(separator: "\n"))
        try XCTSkipIf(named.isEmpty, "no pictures on this Mac")
    }
}
