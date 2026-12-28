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

    /// Found by the flow test: Stop, then Read again. The first round still held the worker threads Vision needed for the
    /// second, and nothing in the app moved anymore. So: many rounds at once, one of them stopped, and all of them end.
    func testManyFoldersAtOnceDontBlockEachOther() async throws {
        let home = try TempHome()
        let folder = home.path("Downloads")
        for i in 0..<4 { try Fixture.image(at: folder.appendingPathComponent("IMG_40\(i).png"), text: "RECEIPT \(i)\nTOTAL PAID 18.50 EUR") }
        let planner = TidyPlanner(settings: TidySettings(destination: .sameFolder, minimumAge: 0))
        let stopped = Task { await planner.plan(folder: folder) }
        stopped.cancel()
        let done = expectation(description: "every round ended")
        done.expectedFulfillmentCount = 4
        for _ in 0..<4 {
            Task {
                let plan = await planner.plan(folder: folder)
                XCTAssertEqual(plan.items.count, 4)
                done.fulfill()
            }
        }
        await fulfillment(of: [done], timeout: 180)
        _ = await stopped.value
        withExtendedLifetime(home) {}   // its folder goes when it does
    }

    /// Stopped before its turn: the work hears it and leaves out the slow part.
    func testBlockingWorkHearsThatItWasStopped() async {
        let task = Task {
            while !Task.isCancelled { await Task.yield() }
            return await BlockingWork.run { $0 }
        }
        task.cancel()
        let heard = await task.value
        XCTAssertTrue(heard)
        let normal = await BlockingWork.run { $0 }
        XCTAssertFalse(normal)
    }

    func testReadsDownloadSource() throws {
        let home = try TempHome()
        let url = try home.makeFile("Downloads/x.pdf", bytes: 10)
        try Fixture.setWhereFrom(url, ["https://www.amazon.de/gp/css/order", "https://www.amazon.de/"])
        XCTAssertEqual(FileReader.whereFroms(url).first, "https://www.amazon.de/gp/css/order")
    }

    func testRecognizesScreenshotsByName() {
        XCTAssertTrue(FileReader.isScreenshot(URL(fileURLWithPath: "/x/Screenshot 2026-03-14 at 10.22.01.png")))
        XCTAssertFalse(FileReader.isScreenshot(URL(fileURLWithPath: "/x/holiday.png")))
    }

    /// Review finding: Vision read everything as English, so foreign scans came out garbled.
    func testOCRReadsInThePersonsLanguagesThenEnglish() {
        let supported = ["en-US", "fr-FR", "de-DE", "zh-Hans", "zh-Hant", "ja-JP"]
        XCTAssertEqual(FileReader.chooseLanguages(preferred: ["de-CH", "zh-Hant-TW"], supported: supported),
                       ["de-DE", "zh-Hant", "en-US"])
        XCTAssertEqual(FileReader.chooseLanguages(preferred: ["en-GB"], supported: supported), ["en-US"])
        XCTAssertEqual(FileReader.chooseLanguages(preferred: ["xx-YY"], supported: supported), ["en-US"],
                       "a language Vision doesn't list is left out: it would make the whole request fail")
        XCTAssertEqual(FileReader.chooseLanguages(preferred: ["fr"], supported: []), [])
        XCTAssertFalse(FileReader.recognitionLanguages.isEmpty)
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
        XCTAssertEqual(Classifier.siteName("https://www.linkedin.com/x"), "LinkedIn")
        // Changed after review: this used to expect "Stripe" and "PayPal". Payment processors take the money for
        // thousands of different sellers, so Invoices filled up with look-alike "Stripe invoice …" files. Their sites
        // now name no one; the sender comes from the document's text, or is left out.
        XCTAssertNil(Classifier.siteName("https://pay.stripe.com/receipts/123"), "Stripe is the processor, not the seller")
        XCTAssertNil(Classifier.siteName("https://www.paypal.com/x"), "PayPal is the processor, not the seller")
        XCTAssertNil(Classifier.siteName("https://mail.google.com/mail/u/0"), "mail sites say nothing about the sender")
        XCTAssertNil(Classifier.siteName("https://www.dropbox.com/s/abc/file.pdf"))
    }

    func testPaymentProcessorsAreNeverTheSender() {
        for name in ["Stripe", "Stripe, Inc.", "PayPal (Europe) S.à r.l. et Cie, S.C.A.", "Shopify", "Whop", "Gumroad",
                     "Paddle.com Market Ltd", "Lemon Squeezy, LLC", "FastSpring", "Square, Inc.", "Apple Inc.", "Google Play",
                     "Wise Payments Ltd", "Revolut Ltd"] {
            XCTAssertTrue(Classifier.isPaymentProcessor(name), name)
        }
        for name in ["Kitepost Hosting", "Apple Store Covent Garden", "Wise Owl Books", "Google", "Square Enix", "Amazon"] {
            XCTAssertFalse(Classifier.isPaymentProcessor(name), name)
        }
        XCTAssertNil(Classifier.siteName("https://checkout.stripe.com/c/pay/cs_live_1"))
        XCTAssertNil(Classifier.siteName("https://app.lemonsqueezy.com/my-orders"))
        XCTAssertNil(Classifier.siteName("https://whop.com/orders"))
        XCTAssertNil(Classifier.siteName("https://play.google.com/store/account"))
        XCTAssertEqual(Classifier.siteName("https://store.google.com/order"), "Google")
        // Only the processor is known: no sender at all, rather than "Stripe".
        let receipt = facts("receipt-2384-1923.pdf", text: "Stripe\nReceipt\nAmount paid $96.00",
                            from: ["https://pay.stripe.com/receipts/acct_1/rcpt_2"])
        XCTAssertNil(Classifier.organization(facts: receipt, text: receipt.text))
    }

    /// Review finding: unknown files kept 0.9 confidence and were filed into Documents › Other, Auto-tidy included.
    func testUnknownFileTypesAreNotSure() {
        for name in ["x7f2a9.bin", "setup.exe", "ubuntu.iso.torrent", "dinner.ics", "mystery.qqq"] {
            let insight = Classifier.insight(for: facts(name, text: ""))
            XCTAssertEqual(insight.kind, .other, name)
            XCTAssertLessThan(insight.confidence, 0.5, name)
        }
        let invite = Classifier.insight(for: facts("invite.ics", text: "Hotel reservation\nCheck-in 3 March 2026\nYour stay"))
        XCTAssertEqual(invite.kind, .other, "a calendar invite isn't filed as paperwork")
        XCTAssertLessThan(invite.confidence, 0.5)
    }

    /// Review finding: "navigate" matched "gate" and "education" made a newsletter a CV.
    func testKeywordsMatchWholeWordsOnly() {
        XCTAssertTrue(Classifier.containsWord("gate", in: "meet me at the gate."))
        XCTAssertFalse(Classifier.containsWord("gate", in: "how to navigate the app"))
        XCTAssertFalse(Classifier.containsWord("rechnung", in: "rechnungsnummer 42"))
        XCTAssertTrue(Classifier.containsWord("reçu", in: "voici votre reçu, merci"))
        XCTAssertTrue(Classifier.containsWord("Invoice Number", in: "invoice number: 7"))
        XCTAssertTrue(Classifier.containsWord("w-2", in: "form w-2 wage statement"))
        XCTAssertTrue(Classifier.containsWord("invoice number", in: Classifier.collapsingWhitespace("invoice\n  number 7")))
    }

    func testOrdinaryTextIsNotPaperwork() {
        let newsletter = "Our training platform helps you navigate new skills.\nEducation for everyone: take a seat and start learning.\nResume where you left off."
        XCTAssertNil(Classifier.paperworkKind(newsletter.lowercased()))
        let manual = "Chapter 4\nYou can download an invoice from your account page at any time."
        XCTAssertNil(Classifier.paperworkKind(manual.lowercased()), "one passing mention is not enough")
        XCTAssertEqual(Classifier.insight(for: facts("Guide.pdf", text: manual)).kind, .document)
    }

    /// 56 of 150 sample invoices weren't recognized: one-word German kinds, letter-spaced headings, "Invoice #".
    func testInvoicesByTheirOwnWords() {
        XCTAssertEqual(Classifier.joiningSpacedLetters("W A R E N R E C H N U N G Seite 1"), "WARENRECHNUNG Seite 1")
        XCTAssertEqual(Classifier.joiningSpacedLetters("Plan A B C and 1 2 3 4 5 6"), "Plan A B C and 1 2 3 4 5 6")
        XCTAssertEqual(Classifier.paperworkKind("w a r e n r e c h n u n g seite 1\nbeleg-nr : 87")?.0, .invoice, "a heading")
        XCTAssertEqual(Classifier.paperworkKind("max muster\nmusterstr. 1\n12345 ort\n\nhandelsrechnung (380) 05.06.2018", hasTotal: true)?.0, .invoice)
        XCTAssertEqual(Classifier.paperworkKind("theodor est\nbahnstr. 42\n88802 spielkreis\ninvoice #507 issued at 2019-06-10")?.0, .invoice)
        XCTAssertEqual(Classifier.paperworkKind("lyon\nfrance\nclient\ndate de facture conditions de paiement")?.0, .invoice)
        XCTAssertNil(Classifier.paperworkKind("die berechnung der heizkosten\nabrechnung und kostenrechnung im überblick", hasTotal: true))
        XCTAssertNil(Classifier.cleanedOrganization("An"))
    }

    func testOneKeywordNeedsSomethingBackingIt() {
        XCTAssertEqual(Classifier.paperworkKind("quittung\nvielen dank")?.0, .receipt, "the document's heading")
        let order = "thank you for your order, we hope you enjoy it."
        XCTAssertEqual(Classifier.paperworkKind(order, name: "receipt-2384")?.0, .receipt, "the file's name")
        XCTAssertNil(Classifier.paperworkKind(order, name: "notes"))
        XCTAssertEqual(Classifier.paperworkKind("please pay this invoice within 30 days.", hasTotal: true)?.0, .invoice, "a stated total")
        XCTAssertEqual(Classifier.paperworkKind("your boarding pass is attached to this message.")?.0, .ticket,
                       "a phrase only that kind uses")
    }

    /// Review finding: a statement got its largest number (a balance) in its name, a payslip the salary.
    func testStatementsAndPayslipsGetNoAmount() {
        let statement = Classifier.insight(for: facts("statement_2026_10.pdf", text: """
            Bank statement
            Statement period 1-31 October 2026
            Opening balance €12,400.00
            Closing balance €9,870.15
            """))
        XCTAssertEqual(statement.kind, .bankStatement)
        XCTAssertNil(statement.amount)
        let payslip = Classifier.insight(for: facts("payslip.pdf", text: "Payslip October 2026\nGross pay €5,200.00\nNet pay €3,410.22"))
        XCTAssertEqual(payslip.kind, .payslip)
        XCTAssertNil(payslip.amount)
    }

    /// Review finding: with no date in the document, the download day was shown and named as the invoice's date.
    func testASavedDateIsNotTheDocumentsDate() {
        let insight = Classifier.insight(for: facts("document (3).pdf", text: "INVOICE\nInvoice number 77\nTotal due $96.00"),
                                         now: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(insight.kind, .invoice)
        XCTAssertTrue(insight.dateIsGuess)
        XCTAssertEqual(insight.date, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertTrue(insight.summary.contains("saved "), insight.summary)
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

    /// Found by running Kipple over 135 real and sample invoices: it named one after a year ("$2,014.00"), others after
    /// the day of a date ("EUR 05.03.2018" gave €5.03) or a company's share capital. No amount is better than a wrong one.
    func testATotalNeedsEvidence() {
        func total(_ text: String) -> String? { Classifier.amount(in: text)?.formatted }
        XCTAssertEqual(total("TOTAL AMOUNT DUE ON August 3 , 2014 $4.11\nCredits $0.00\nUsage $2.22"), "$4.11", "not the year")
        XCTAssertNil(total("Rent 2026 EUR 05.03.2018\nAmounts in EUR"), "the day of a date")
        XCTAssertNil(total("Service A €30.00\nService B €25.00"), "nothing says which one it is")
        XCTAssertNil(total("Free SAS, capital 3 441 812 €\nShipping €4.10\nItem €12.50"), "a share capital")
        XCTAssertEqual(total("Quantity 1\n€ 593,36 € 124,61\n€ 717,97\n€ 9,32"), "€717.97", "net plus 21% tax adds up to it")
        XCTAssertEqual(total("Netto 180,76\nVersand 5,80\nUSt 20,16\nRabatt 9,07\nAlles in EUR\n177,49\n20,16\n197,65"), "€197.65",
                       "two tax rates: the parts stand next to it")
        XCTAssertEqual(total("Paint 24.99\nBrush 8.50\nTotal £33.49\nCash 40.00\nChange 6.51"), "£33.49", "not what was handed over")
        XCTAssertEqual(total("Regular price $60.00\nTotal $45.00"), "$45.00")
        XCTAssertEqual(total("Amounts in EUR\nFactuur totaal 49,99"), "€49.99", "the currency stands elsewhere")
        XCTAssertEqual(total("Room Rs 1939 x 1 night\nPaid (Rs 1939)"), "₹1,939.00")
        XCTAssertEqual(total("Total......33.49 £"), "£33.49")
        XCTAssertEqual(total("Total 1 234,56 €"), "€1,234.56")
        XCTAssertNil(total("Gutschrift\nGesamt 30,00 €"), "a credit note isn't a bill")
        XCTAssertEqual(TotalFinder.amounts(in: "10,00 € 1,90 € 11,90 €").map(\.cents), [1000, 190, 1190])
        XCTAssertEqual(TotalFinder.amounts(in: "Qty 2 €5,00 €10,00").map(\.cents), [500, 1000])
        XCTAssertEqual(TotalFinder.amounts(in: "14:22 12/08/2026 RE-20140519 21% CHF1'250.00").map(\.cents), [125000])
    }

    /// The same run named invoices after a product in the list, the reader, a city, a country and the word "Ltd".
    func testTheSenderNeedsEvidence() {
        func sender(_ lines: String..., kind: FileKind = .invoice) -> String? {
            SenderFinder.sender(in: lines.joined(separator: "\n"), kind: kind)
        }
        XCTAssertEqual(sender("FACTUUR.", "Anna Keller Molenweg 32 1025 RX Amsterdam", "Artikel Microsoft Office Home",
                              "Blauwtje B.V. Weena 664 3012 CN Rotterdam www.tabletkopen.nl", "KvK Rotterdam 1234 BTW NL81"), "Blauwtje",
                       "the shop, not a product it sells")
        XCTAssertEqual(sender("Brightwell Studio Ltd", "Payslip", "Employee: Anna Keller", kind: .payslip), "Brightwell Studio")
        XCTAssertEqual(sender("Riverside Clinic", "Department of Cardiology", "9 October 2026", "Dear Ms Keller,", kind: .medical), "Riverside Clinic",
                       "the clinic, not the patient")
        XCTAssertEqual(sender("Northline Railways", "E-ticket", "Passenger: Anna Keller", "Leeds to London", kind: .ticket), "Northline Railways")
        XCTAssertEqual(sender("Mill Lane Hardware", "18 Mill Lane, Leeds", "RECEIPT", "Total £33.49", kind: .receipt), "Mill Lane Hardware")
        XCTAssertEqual(sender("INVOICE", "Bill to:", "Meadow Bakery Ltd", "12 High Street", "From:", "Pixel & Pine Studio", "VAT number GB12"),
                       "Pixel & Pine Studio", "not the customer")
        XCTAssertEqual(sender("Meadow Bakery Ltd", "12 High Street", "Invoice 2026-14",
                              "Pixel and Pine Ltd, Company number 1234567, VAT number GB99"), "Pixel and Pine", "the one with the company number")
        XCTAssertEqual(sender("Anna Keller", "18 Mill Lane", "Your electricity bill", "Western Power", "www.westernpower.com"), "Western Power")
        XCTAssertEqual(sender("Factuur 77", "IBAN : FR76 101", "Titulaire du compte : ROMARINE"), "Romarine")
        XCTAssertNil(sender("Bank statement", "Account holder: Anna Keller", kind: .bankStatement), "that's the reader")
        XCTAssertEqual(sender("+33 4 50 44 68 99 Au bon moulin SARL - 1242 chemin de l'olive - 84340 Malaucène", "http://www.aubonmoulin.fr",
                              "TVA : FR11999999998 - APE : 4778C - SARL au capital de 120 000,00 €", "Facture FA-2017-0010"),
                       "Au bon moulin", "4778C is the trade, not the company")
        XCTAssertEqual(sender("Rechnungsempfänger Kunden AG Mitte", "Rechnungsersteller", "Lieferant GmbH", "Lieferantenstraße 20",
                              "Rechnungsnummer 471102"), "Lieferant")
        XCTAssertNil(sender("INVOICE", "Invoice number 77", "Total due $96.00"))
        XCTAssertNil(sender("Factuuradres", "Meadow Bakery Ltd", "Factuur 12", "Totaal € 49,99"), "only the customer is named")
        XCTAssertNil(sender("RESIDENTIAL TENANCY AGREEMENT", "between Martin Hale (the Landlord) and Anna Keller (the Tenant).",
                            "the property at 18 Mill Lane, Leeds.", kind: .contract))
    }

    /// An invoice was dated by its due date, and 8-9-2022 on a Dutch invoice became 9 August.
    func testTheDateIsTheDocumentsOwn() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func day(_ text: String) -> String? {
            Classifier.documentDate(in: text, now: now).map { date in
                let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
                return "\(c.year!)-\(c.month!)-\(c.day!)"
            }
        }
        XCTAssertEqual(day("Due Date: 04/14/2023\nInvoice Date: 03/20/2023"), "2023-3-20")
        XCTAssertEqual(day("Vervaldatum 22-9-2022\nFactuur datum 8-9-2022"), "2022-9-8", "22-9 shows the day comes first")
        XCTAssertEqual(day("12/08/2026 14:22\nTotal £33.49"), "2026-8-12", "pounds: the day comes first")
        XCTAssertEqual(day("Rechnung vom 05.03.2018"), "2018-3-5")
        XCTAssertEqual(day("Order date: 2 March 2026\nInvoice 77, 5 March 2026"), "2026-3-5")
        XCTAssertEqual(day("Invoice Date:    Due Date:    Reference:\n03/20/2023    04/04/2023    CUSTREF123"), "2023-3-20",
                       "labels side by side: the first belongs to the first date")
        XCTAssertEqual(day("Due Date:    Invoice Date:\n04/04/2023    03/20/2023"), "2023-3-20")
        XCTAssertEqual(day("Version 2.1 vom 24.03.2020\nBaurechnung Nr. 181301674 vom 25.04.2018\nLeistungsdatum: 06.03.2018"), "2018-4-25")
        XCTAssertEqual(day("Paris, le 2/4/2024\nFacture n° F-2024-12 du 3/4/2024\nTotal 12,00 €"), "2024-4-3")
        XCTAssertEqual(day("Datum: 15.03.2024\nMahnung\nRechnung Nr. 4711 vom 01.02.2024"), "2024-3-15", "the reminder's own date")
        XCTAssertEqual(day("Stand: 10.02.2024\nNebenkostenabrechnung vom 01.01.2023 bis 31.12.2023"), "2024-2-10", "that's the time it covers")
        XCTAssertEqual(day("Leeds, 5.3.2024\nRechnung gemäß Bestellung Nr. 77 vom 01.03.2024"), "2024-3-5", "that's the order")
    }

    /// A Dutch invoice got no date on a Mac set to English: macOS reads month names in the Mac's own language only.
    func testMonthNamesInOtherLanguages() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        for (text, wanted) in [("29 maart 2014\nFactuurdatum:", "2014-3-29"), ("Rechnungsdatum: 5. März 2018", "2018-3-5"),
                               ("Paris, le 1er août 2025", "2025-8-1"), ("Fecha: 3 de octubre de 2024", "2024-10-3"),
                               ("Data: 12 dicembre 2023", "2023-12-12"), ("9 września 2022", "2022-9-9")] {
            let found = Classifier.documentDate(in: text, now: now).map { date in
                let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
                return "\(c.year!)-\(c.month!)-\(c.day!)"
            }
            XCTAssertEqual(found, wanted, text)
        }
        XCTAssertNil(Classifier.documentDate(in: "12 pakketten 2024", now: now), "a word that isn't a month")
    }

    func testRowsPutALabelNextToItsAmount() {
        func piece(_ text: String, _ x: CGFloat, _ y: CGFloat) -> (text: String, frame: CGRect) { (text, CGRect(x: x, y: y, width: 50, height: 10)) }
        // Stored label by label, then amount by amount, and the amounts sit a little lower.
        let rows = FileReader.joinRows([piece("Net", 10, 100), piece("Total", 10, 80), piece("€ 10,00", 300, 98), piece("€ 12,10", 300, 78)])
        XCTAssertEqual(rows, "Net    € 10,00\nTotal    € 12,10")
        XCTAssertEqual(TotalFinder.total(in: "Net\nTotal\n€ 10,00\n€ 12,10", rows: rows)?.money.formatted, "€12.10")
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

    func testASharedWordIsSaidOnce() {
        let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/168623.pdf"))
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 11, day: 30, hour: 12).date!
        let statement = Insight(kind: .bankStatement, confidence: 0.9, date: date, organization: "Harbour Bank")
        XCTAssertEqual(Namer.newName(for: facts, insight: statement), "Harbour Bank statement 2026-11-30.pdf")
        let policy = Insight(kind: .insurance, confidence: 0.9, date: date, organization: "Mill Lane Insurance")
        XCTAssertEqual(Namer.newName(for: facts, insight: policy), "Mill Lane Insurance 2026-11-30.pdf")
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

    /// Review finding: "Mortgage offer final signed.pdf" became "Barclays contract ….pdf" once a sender was found.
    func testNamesAPersonChoseAreKept() {
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 3, day: 14, hour: 12).date!
        let contract = Insight(kind: .contract, confidence: 0.9, date: date, organization: "Barclays")
        XCTAssertNil(Namer.newName(for: FileFacts(url: URL(fileURLWithPath: "/tmp/Mortgage offer final signed.pdf")), insight: contract))
        let tickets = Insight(kind: .ticket, confidence: 0.9, date: date, organization: "Eventim")
        XCTAssertNil(Namer.newName(for: FileFacts(url: URL(fileURLWithPath: "/tmp/Mum's birthday tickets.pdf")), insight: tickets))
        // Names a machine made are still replaced.
        let receipt = Insight(kind: .receipt, confidence: 0.9, date: date, organization: "Northwind",
                              amount: Money(amount: 12, currency: "€"))
        XCTAssertEqual(Namer.newName(for: FileFacts(url: URL(fileURLWithPath: "/tmp/receipt-2384-1923.pdf")), insight: receipt),
                       "Northwind receipt €12.00 2026-03-14.pdf")
        for name in ["INV-2026-0042", "Rechnung_12345", "receipt-2384-1923", "document (3)", "x7f2a9"] {
            XCTAssertTrue(Namer.isMachineMade(name), name)
        }
        for name in ["Mortgage offer final signed", "Mum's birthday tickets", "Kitepost invoice March"] {
            XCTAssertFalse(Namer.isMachineMade(name), name)
        }
    }

    /// Review finding: statements and payslips carried a balance or salary in their names.
    func testOnlyInvoicesAndReceiptsCarryAnAmount() {
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 10, day: 31, hour: 12).date!
        let statement = Insight(kind: .bankStatement, confidence: 0.9, date: date, organization: "Northbank",
                                amount: Money(amount: Decimal(string: "9870.15")!, currency: "€"))
        XCTAssertEqual(Namer.newName(for: FileFacts(url: URL(fileURLWithPath: "/tmp/statement_2026_10.pdf")), insight: statement),
                       "Northbank bank statement 2026-10-31.pdf")
    }

    /// With only a payment processor to go on there's no sender: "Invoice 2026-11-04", never "Stripe invoice …".
    func testNoSenderGivesAPlainName() {
        let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 11, day: 4, hour: 12).date!
        let insight = Insight(kind: .invoice, confidence: 0.9, date: date)
        XCTAssertEqual(Namer.newName(for: FileFacts(url: URL(fileURLWithPath: "/tmp/document (3).pdf")), insight: insight),
                       "Invoice 2026-11-04.pdf")
    }

    func testASavedDateNeverGoesIntoTheName() {
        let saved = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 12, day: 20, hour: 12).date!
        let facts = FileFacts(url: URL(fileURLWithPath: "/tmp/document (3).pdf"))
        let withTotal = Insight(kind: .invoice, confidence: 0.8, date: saved,
                                amount: Money(amount: 96, currency: "$"), dateIsGuess: true)
        XCTAssertEqual(Namer.newName(for: facts, insight: withTotal), "Invoice $96.00.pdf")
        let nothingElse = Insight(kind: .invoice, confidence: 0.8, date: saved, dateIsGuess: true)
        XCTAssertNil(Namer.newName(for: facts, insight: nothingElse), "\"Invoice.pdf\" says no more than the old name")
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

    /// Review finding: a file Kipple can't identify was moved to Documents › Other without anyone looking.
    func testUnknownFilesStayPutUnderTheirOwnName() throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let bin = try home.makeFile("Downloads/x7f2a9.bin", bytes: 500)
        let item = TidyPlanner.makeItem(for: bin, folder: downloads, settings: TidySettings(), home: home.url, now: Date())
        XCTAssertEqual(item.status, .notSure)
        XCTAssertFalse(item.isIncluded)
        XCTAssertFalse(item.changesSomething, "it keeps its name and stays where it is")
    }

    /// Review finding: plain documents went to ~/Documents/Documents.
    func testPlainDocumentsDontLandInDocumentsDocuments() throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let notes = downloads.appendingPathComponent("meeting notes.txt")
        try "Agenda for Thursday\nTalk about the garden and the new shelves.".write(to: notes, atomically: true, encoding: .utf8)
        let item = TidyPlanner.makeItem(for: notes, folder: downloads, settings: TidySettings(destination: .documents),
                                        home: home.url, now: Date())
        XCTAssertEqual(item.insight.kind, .document)
        XCTAssertEqual(item.destinationFolder.lastPathComponent, "Papers")
        XCTAssertEqual(TidyPlanner.folderName(for: .document, root: downloads), "Documents")
        XCTAssertEqual(TidyPlanner.folderName(for: .invoice, root: home.path("Documents")), "Invoices")
    }

    func testPlanCanLeaveFilesOutBeforeReadingThem() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let zip = try home.makeFile("Downloads/a.zip", bytes: 10)
        let dmg = try home.makeFile("Downloads/b.dmg", bytes: 10)
        for url in [zip, dmg] { try Fixture.age(url) }
        let plan = await TidyPlanner(settings: TidySettings(), home: home.url)
            .plan(folder: downloads, include: { $0.pathExtension == "zip" })
        XCTAssertEqual(plan.items.map(\.oldName), ["a.zip"])
    }

    /// A folder macOS keeps closed must never look like a tidy one.
    func testAFolderThatCantBeOpenedIsNotCalledEmpty() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let planner = TidyPlanner(settings: TidySettings(), home: home.url)
        let empty = await planner.plan(folder: downloads)
        XCTAssertTrue(empty.items.isEmpty)
        XCTAssertFalse(empty.isUnreadable, "really empty")
        try home.makeFile("Downloads/a.zip", bytes: 10)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: downloads.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: downloads.path) }
        let closed = await planner.plan(folder: downloads)
        XCTAssertTrue(closed.items.isEmpty)
        XCTAssertTrue(closed.isUnreadable)
    }

    func testStoppedReadingDoesntGoThroughTheRest() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        for i in 0..<60 { try Fixture.age(home.makeFile("Downloads/f\(i).zip", bytes: 10)) }
        let planner = TidyPlanner(settings: TidySettings(), home: home.url)
        let all = await planner.plan(folder: downloads)
        XCTAssertEqual(all.items.count, 60)
        let reading = Task { () -> TidyPlan in
            while !Task.isCancelled { await Task.yield() }
            return await planner.plan(folder: downloads)
        }
        reading.cancel()
        let stopped = await reading.value
        XCTAssertLessThan(stopped.items.count, 60)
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

    func testChangingOnlyCapitalsKeepsTheName() async throws {
        let home = try TempHome()
        let downloads = try home.makeDir("Downloads")
        let file = try home.makeFile("Downloads/invoice.pdf", bytes: 10)
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let applier = TidyApplier(history: history, allowedSources: [downloads], allowedDestinations: [downloads])
        let item = TidyItem(source: file, insight: Insight(kind: .invoice, confidence: 1), status: .ready,
                            newName: "Invoice.pdf", destinationFolder: downloads, size: 10, isIncluded: true)
        let report = await applier.apply([item], title: "t")
        XCTAssertTrue(report.failed.isEmpty, "\(report.failed.map(\.reason))")
        let names = try FileManager.default.contentsOfDirectory(atPath: downloads.path).filter { !$0.hasPrefix(".") }
        XCTAssertEqual(names, ["Invoice.pdf"], "not \"Invoice 2.pdf\"")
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

    func testUndoNeverOverwritesItComesBackUnderAFreeName() async throws {
        let home = try TempHome()
        let history = ChangeHistory(fileURL: home.path("History.json"))
        let moved = try home.makeFile("Documents/new.pdf", bytes: 5)
        try home.makeFile("Downloads/old.pdf", bytes: 7) // something new took the old name
        let change = FileChange(kind: .rename, from: home.path("Downloads/old.pdf").path, to: moved.path, bytes: 5)
        try await history.record(ChangeBatch(title: "t", changes: [change]))
        let report = await history.undo(change: change.id)
        XCTAssertTrue(report.failed.isEmpty)
        XCTAssertEqual(report.renamed.map(\.newName), ["old 2.pdf"])
        XCTAssertEqual(report.newPaths, [home.path("Downloads/old 2.pdf").path], "Auto-tidy leaves it alone there")
        XCTAssertEqual(try Data(contentsOf: home.path("Downloads/old.pdf")).count, 7, "the newcomer is untouched")
        XCTAssertEqual(try Data(contentsOf: home.path("Downloads/old 2.pdf")).count, 5)
        XCTAssertFalse(FileManager.default.fileExists(atPath: moved.path))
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

    func testACopyMadeInFinderFreesNothing() async throws {
        let home = try TempHome()
        let original = try home.makeFile("Documents/talk.key", bytes: 3_000_000)
        try XCTSkipIf(SharedStorage(of: original) == nil, "this disk doesn't say which files share their data")
        // FileManager copies the way Finder does: on the same disk, the copy shares the original's data.
        try FileManager.default.copyItem(at: original, to: home.path("Documents/talk copy.key"))
        var groups = await DuplicateFinder.find(in: [home.path("Documents")])
        var group = try XCTUnwrap(groups.first)
        print("clone: \(group.files.map { ($0.url.lastPathComponent, $0.storage?.id ?? 0, $0.storage?.users ?? -1) })")
        XCTAssertEqual(group.files.count, 2, "still a duplicate, for anyone who wants it gone")
        XCTAssertEqual(group.wastedBytes, 0, "both files are one piece of data on the disk")
        XCTAssertTrue(group.sharesStorage)

        // A copy that was downloaded or written again has its own data: that one is worth removing.
        try Data(contentsOf: original).write(to: home.path("Documents/talk (1).key"))
        groups = await DuplicateFinder.find(in: [home.path("Documents")])
        group = try XCTUnwrap(groups.first)
        print("clone and copy: \(group.files.map { ($0.url.lastPathComponent, $0.storage?.id ?? 0, $0.storage?.users ?? -1) })")
        XCTAssertEqual(group.files.count, 3)
        XCTAssertEqual(group.wastedBytes, 3_000_000)
        XCTAssertTrue(group.sharesStorage)
    }

    func testACopySharedWithAFileKippleDoesNotSearchFreesNothing() async throws {
        let home = try TempHome()
        let original = try home.makeFile("Documents/clip.mov", bytes: 3_000_000)
        try XCTSkipIf(SharedStorage(of: original) == nil, "this disk doesn't say which files share their data")
        try home.makeDir("Downloads")
        try home.makeDir("Elsewhere")
        let download = home.path("Downloads/clip.mov")
        try Data(contentsOf: original).write(to: download)
        try FileManager.default.copyItem(at: download, to: home.path("Elsewhere/clip.mov"))   // imported by some app
        let groups = await DuplicateFinder.find(in: [home.path("Documents"), home.path("Downloads")])
        let group = try XCTUnwrap(groups.first)
        print("shared outside: \(group.files.map { ($0.url.lastPathComponent, $0.storage?.id ?? 0, $0.storage?.users ?? -1) })")
        XCTAssertEqual(group.keep.deletingLastPathComponent().lastPathComponent, "Documents")
        XCTAssertEqual(group.wastedBytes, 0, "the file outside the searched folders still holds the data")
        let other = try XCTUnwrap(group.extras.first?.url)
        XCTAssertEqual(group.freedBytes(keeping: other), 3_000_000, "keeping the other one frees the original")
    }

    func testFreedSpaceCountsSharedDataOnce() {
        func file(_ name: String, _ storage: SharedStorage?) -> DuplicateFile {
            DuplicateFile(url: URL(fileURLWithPath: "/Users/a/\(name)"), storage: storage)
        }
        let a = file("a", SharedStorage(id: 1, users: 1)), b = file("b", SharedStorage(id: 2, users: 2))
        let c = file("c", SharedStorage(id: 2, users: 2)), d = file("d", nil)
        let group = DuplicateGroup(id: "x", size: 100, files: [a, b, c, d], keep: a.url)
        XCTAssertEqual(group.wastedBytes, 200, "b and c are one piece of data, d is another")
        XCTAssertEqual(group.freedBytes(keeping: b.url), 200, "c stays because b uses it; a and d go")
        XCTAssertEqual(group.freedBytes(keeping: d.url), 200)
        XCTAssertTrue(group.sharesStorage)
        XCTAssertFalse(DuplicateGroup(id: "y", size: 100, files: [a, d], keep: a.url).sharesStorage)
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
