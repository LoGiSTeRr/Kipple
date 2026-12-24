import Foundation
import Vision

/// Says in a word what a picture shows, with the classifier built into macOS. The picture never leaves the Mac.
enum PictureReader {
    /// "Beach", "Dog", "Birthday cake", or nil when the picture shows nothing Kipple is sure of.
    static func subject(of image: CGImage) -> String? {
        let request = VNClassifyImageRequest()
        guard (try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])) != nil else { return nil }
        // Vision knows per label how sure it has to be to be right nine times out of ten.
        let sure = (request.results ?? []).filter { $0.confidence >= 0.3 && $0.hasMinimumRecall(0.01, forPrecision: 0.9) }
        return subject(labels: Set(sure.map(\.identifier)))
    }

    /// The most telling label wins: a picture of skiers is also "snow", "mountain" and "people".
    static func subject(labels: Set<String>) -> String? {
        names.first { labels.contains($0.label) }?.name
    }

    /// The labels worth a name, most telling first. Left out: labels every other picture gets ("outdoor", "structure"),
    /// people's age and body, and things that are only ever in the background.
    static let names: [(label: String, name: String)] = [
    ]
}
