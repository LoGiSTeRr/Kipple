// Prints every label Apple's picture classifier knows, and what it says about the pictures macOS ships with.
import Foundation
import Vision
import ImageIO

let labels = (try? VNClassifyImageRequest().supportedIdentifiers()) ?? []
try labels.joined(separator: "\n").write(toFile: CommandLine.arguments[1] + "/labels.txt", atomically: true, encoding: .utf8)
print("\(labels.count) labels")

var pictures: [String] = []
for root in ["/Library/User Pictures", "/System/Library/Desktop Pictures", "/System/Library/Screen Savers/Default Collections"] {
    guard let walk = FileManager.default.enumerator(atPath: root) else { continue }
    for case let path as String in walk where ["heic", "jpg", "jpeg", "png", "tif", "tiff"].contains((path as NSString).pathExtension.lowercased()) {
        pictures.append(root + "/" + path)
    }
}
print("\(pictures.count) pictures")

func line(_ list: ArraySlice<VNClassificationObservation>) -> String {
    list.map { "\($0.identifier) \(String(format: "%.2f", $0.confidence))" }.joined(separator: ", ")
}

for path in pictures.sorted().prefix(160) {
    autoreleasepool {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 1_000,
                                        kCGImageSourceCreateThumbnailWithTransform: true]
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return }
        let started = Date()
        let request = VNClassifyImageRequest()
        do {
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            let results = request.results ?? []
            let sure = results.filter { $0.hasMinimumRecall(0.01, forPrecision: 0.9) }
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            print("\((path as NSString).lastPathComponent) [\(ms) ms]")
            print("   sure: \(line(sure.prefix(12)))")
            print("   top: \(line(results.prefix(6)))")
        } catch { print("\(path): \(error)") }
    }
}
