#if DEBUG
import SwiftUI
import AppKit
import AVFoundation
import KippleCore

/// Debug-only. With `KIPPLE_RENDER_VIDEO=/some/dir`, renders the hero video from the real app views and quits:
/// the jar fills, Clean up turns the safe pebbles to dust in the Trash, then Downloads sorts itself on the desk.
/// Every frame is drawn on the pretend clock (the same one the filmstrips use), so the video is the same on every
/// run and never depends on how fast the Mac is. Writes hero.mp4 (H.264, 1280x800, 30 fps) and hero-poster.png.
@MainActor
enum HeroVideo {
    static let size = CGSize(width: 1280, height: 800)
    static let fps: Int32 = 30

    static func runIfRequested() {
        guard let path = ProcessInfo.processInfo.environment["KIPPLE_RENDER_VIDEO"] else { return }
        ScreenshotRenderer.log("hero video starting: \(path)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            MainActor.assumeIsolated {
                let ok = render(to: URL(fileURLWithPath: path, isDirectory: true))
                if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
                ScreenshotRenderer.log(ok ? "hero video done" : "hero video FAILED")
                exit(ok ? 0 : 1)
            }
        }
    }

    /// One beat of the story: how many frames, and what moves the scene on before each one.
    private struct Beat {
        var seconds: Double
        var start: (AppModel) -> Void = { _ in }
        var step: (AppModel, Double) -> Double? // (model, 0…1 through the beat) -> desk film progress
    }

    static func render(to dir: URL) -> Bool {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let sample = SampleData()
        let model = AppModel()
        sample.loaded(model)
        model.sidebarSelection = .storage
        let frame = 1.0 / Double(fps)
        let advance: (AppModel, Double) -> Double? = { m, _ in m.jar.filmAdvance(by: frame); return nil }

        let beats: [Beat] = [
            // The jar fills with what's on the disk.
            Beat(seconds: 4.6, start: { m in
                if let report = m.report { m.jar.filmPour(report: report, disk: m.disk) }
            }, step: advance),
            Beat(seconds: 0.9, step: advance),
            // Clean up: the safe pebbles crumble into the Trash.
            Beat(seconds: 2.8, start: { m in m.previewCleanedSafe() }, step: advance),
            Beat(seconds: 1.0, step: advance),
            // Downloads, as a desk: everything flies into its folder.
            Beat(seconds: 0.9, start: { m in
                m.tidy.loadPreview(settings: TidySettings(), folder: sample.downloads, plan: sample.tidyPlan(), phase: .ready)
                m.sidebarSelection = .tidy(sample.downloads.path)
            }, step: { _, _ in nil }),
            Beat(seconds: 4.2, step: { m, p in
                m.tidy.previewSortFilm(sample.downloads, progress: p)
                return p
            }),
            Beat(seconds: 1.4, step: { _, _ in 1.0 }),
        ]

        // One window for the whole video; each frame only swaps the root view and lets SwiftUI draw.
        func root(_ film: Double?) -> AnyView {
            AnyView(AppShell()
                .environment(model)
                .environment(model.tidy)
                .environment(\.deskFilm, film)
                .frame(width: size.width, height: size.height, alignment: .top)
                .background(Color(nsColor: .windowBackgroundColor)))
        }
        let hosting = NSHostingView(rootView: root(nil))
        hosting.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = hosting
        window.setContentSize(size)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        defer { window.orderOut(nil); window.contentView = nil }
        settle(0.8, hosting)

        let url = dir.appendingPathComponent("hero.mp4")
        try? FileManager.default.removeItem(at: url)
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return false }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 3_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: Int(fps) * 2,
            ],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height),
        ])
        guard writer.canAdd(input) else { return false }
        writer.add(input)
        guard writer.startWriting() else {
            ScreenshotRenderer.log("writer: \(writer.error?.localizedDescription ?? "?")")
            return false
        }
        writer.startSession(atSourceTime: .zero)

        var index: Int64 = 0
        var poster: CGImage?
        for (b, beat) in beats.enumerated() {
            beat.start(model)
            let count = max(1, Int((beat.seconds * Double(fps)).rounded()))
            for i in 0..<count {
                let film = beat.step(model, count == 1 ? 1 : Double(i + 1) / Double(count))
                hosting.rootView = root(film)
                // The first frame of a new screen gets time to measure itself (the desk picks its width).
                settle(i == 0 && b == 4 ? 0.6 : 0.012, hosting)
                guard let image = capture(hosting) else {
                    ScreenshotRenderer.log("no frame at \(index)")
                    return false
                }
                if b == beats.count - 1 && i == count / 2 { poster = image }
                while !input.isReadyForMoreMediaData { RunLoop.main.run(until: Date().addingTimeInterval(0.005)) }
                guard append(image, at: index, to: adaptor) else {
                    ScreenshotRenderer.log("append failed at \(index): \(writer.error?.localizedDescription ?? "?")")
                    return false
                }
                index += 1
            }
            ScreenshotRenderer.log("beat \(b + 1)/\(beats.count) done, \(index) frames")
        }
        input.markAsFinished()
        let finished = DispatchSemaphore(value: 0)
        writer.finishWriting { finished.signal() }
        finished.wait()
        guard writer.status == .completed else {
            ScreenshotRenderer.log("writer: \(writer.error?.localizedDescription ?? "?")")
            return false
        }
        if let poster, let png = NSBitmapImageRep(cgImage: poster).representation(using: .png, properties: [:]) {
            try? png.write(to: dir.appendingPathComponent("hero-poster.png"))
        }
        let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        ScreenshotRenderer.log("hero.mp4: \(index) frames, \(bytes / 1024) KB")
        return true
    }

    private static func settle(_ seconds: Double, _ view: NSView) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        view.layoutSubtreeIfNeeded()
    }

    private static func capture(_ view: NSView) -> CGImage? {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep.cgImage
    }

    private static func append(_ image: CGImage, at index: Int64,
                               to adaptor: AVAssetWriterInputPixelBufferAdaptor) -> Bool {
        guard let pool = adaptor.pixelBufferPool else { return false }
        var buffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer else { return false }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer),
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return false }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer)))
        return adaptor.append(buffer, withPresentationTime: CMTime(value: index, timescale: fps))
    }
}
#endif
