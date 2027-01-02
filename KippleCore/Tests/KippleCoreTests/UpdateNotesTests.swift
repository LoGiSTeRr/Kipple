import XCTest
@testable import KippleCore

/// The lines under "What's new" on the update card come from the update feed's HTML.
final class UpdateNotesTests: XCTestCase {
    func testParagraphsAndListItemsBecomePlainLines() {
        let html = """
        <p>Kipple 1.0.1 looks at your whole Mac.</p>
        <ul>
        <li><b>No more gray &quot;Everything else&quot; stones.</b> Every stone is a real
        app or folder.</li>
        <li>See <a href="https://kippleclean.app">the site</a> for Q&amp;A &lt;soon&gt;</li>
        </ul>
        <p>Fixed:</p>
        <h3>Small things</h3>
        """
        XCTAssertEqual(UpdateNotes.lines(fromHTML: html), [
            "Kipple 1.0.1 looks at your whole Mac.",
            "No more gray \"Everything else\" stones. Every stone is a real app or folder.",
            "See the site for Q&A <soon>",
        ])
    }

    func testEscapedTextStaysTextAndNothingIsNothing() {
        XCTAssertEqual(UpdateNotes.lines(fromHTML: "<p>Write &amp;lt; for less than</p>"), ["Write &lt; for less than"])
        XCTAssertEqual(UpdateNotes.lines(fromHTML: ""), [])
        XCTAssertEqual(UpdateNotes.lines(fromHTML: "<p> </p>"), [])
    }
}
