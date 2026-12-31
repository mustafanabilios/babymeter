import SwiftUI

// Used only by the screenshot workflow (Simulator).

/// The share form by itself, with sample photos.
struct ShareFormDemo: View {
    @ObservedObject var baby: Baby
    @State private var draft: ShareDraft?

    var body: some View {
        ZStack {
            Palette.linen.ignoresSafeArea()
            if let draft { ShareSheetView(draft: draft) { _ in } }
        }
        .task {
            let info = ShareContext.BabyInfo(id: "demo", name: baby.displayName, birth: baby.birth, firstsWithPhoto: ["bath", "outing", "smile", "laugh", "tooth"], photosLeft: nil)
            let made = ShareDraft(context: ShareContext(babies: [info], current: "demo", language: L10n.code, isPremium: true))
            let photos = ScreenshotMode.filmStyle == "one" || ScreenshotMode.filmStyle == "first" ? Array(ScreenshotMode.photos.prefix(1)) : ScreenshotMode.photos
            for (i, data) in photos.enumerated() {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("demo-\(i).jpg")
                try? data.write(to: url)
                made.add(SharedMedia(url: url, isVideo: false, thumb: UIImage(data: data), taken: baby.birth.addingTimeInterval(341 * 86_400)))
            }
            if ScreenshotMode.filmStyle == "first" { made.asFirst = true; made.firstID = "steps" }
            draft = made
        }
    }
}

/// Opens the iPhone's own share sheet with sample photos, for the UI test that picks BabyMeter in it.
struct ShareOutDemo: View {
    @ObservedObject var baby: Baby

    var body: some View {
        VStack(spacing: 20) {
            Text("moments \(baby.momentList.count) firsts \(baby.firstList.filter { $0.photo != nil }.count)")
                .accessibilityIdentifier("demo.count")
            Button("Share") {
                let urls = ScreenshotMode.photos.prefix(ScreenshotMode.filmStyle == "one" ? 1 : 3).enumerated().compactMap { i, data -> URL? in
                    let url = FileManager.default.temporaryDirectory.appendingPathComponent("IMG_000\(i).jpg")
                    return (try? data.write(to: url)) != nil ? url : nil
                }
                let video = ProcessInfo.processInfo.environment["BM_VIDEO"].map { URL(fileURLWithPath: $0) }
                ShareSheet.present(ScreenshotMode.filmStyle == "video" ? [video].compactMap { $0 } : urls)
            }
            .accessibilityIdentifier("demo.share")
            Button("File") { Task { await ShareIntake.run() } }.accessibilityIdentifier("demo.file")
        }
        .task { ShareIntake.start() }
    }
}

/// The doctor's report, made as on a phone and left in Documents so the screenshot check can look at it.
struct ReportDemo: View {
    let baby: Baby

    var body: some View {
        Color.white.task {
            guard let url = VisitReport.pdf(for: baby, author: "Mom") else { return }
            let to = URL.documentsDirectory.appendingPathComponent("report.pdf")
            try? FileManager.default.removeItem(at: to)
            try? FileManager.default.copyItem(at: url, to: to)
        }
    }
}
