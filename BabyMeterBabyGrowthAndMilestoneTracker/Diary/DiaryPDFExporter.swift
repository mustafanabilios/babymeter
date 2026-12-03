import UIKit
import CoreText

struct DiaryPDFOptions {
    var title: String
    var includePhotos = true
    var accent: UIColor = UIColor(red: 0.85, green: 0.35, blue: 0.3, alpha: 1)
}

enum DiaryPDFExporter {
    static func makePDF(entries: [DiaryEntry], babyName: String, options: DiaryPDFOptions, photoData: [UUID: Data] = [:]) throws -> URL {
        guard !entries.isEmpty else { throw ExportError.noEntries }
        let page = CGRect(x: 0, y: 0, width: 612, height: 792), margin: CGFloat = 48, footerY: CGFloat = 760
        var pageNumber = 0, y: CGFloat = margin
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let data = renderer.pdfData { pdf in
            func footer() {
                let text = String(localized: "Made with love in BabyMeter") + "  •  " + String(localized: "Page \(pageNumber)")
                (text as NSString).draw(in: CGRect(x: margin, y: footerY, width: page.width - margin * 2, height: 16), withAttributes: [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: UIColor.secondaryLabel])
            }
            func newPage() { if pageNumber > 0 { footer() }; pdf.beginPage(); pageNumber += 1; y = margin }
            func drawLine(_ text: String, font: UIFont, color: UIColor = .label, spacing: CGFloat = 10) {
                let width = page.width - margin * 2
                let size = (text as NSString).boundingRect(with: CGSize(width: width, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).size
                if y + size.height + spacing > footerY - 12 { newPage() }
                (text as NSString).draw(in: CGRect(x: margin, y: y, width: width, height: size.height + 2), withAttributes: [.font: font, .foregroundColor: color])
                y += size.height + spacing
            }
            func drawPaginated(_ text: String) {
                let attributed = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.label])
                let framesetter = CTFramesetterCreateWithAttributedString(attributed)
                var location = 0
                while location < attributed.length {
                    if y > footerY - 40 { newPage() }
                    let rect = CGRect(x: margin, y: y, width: page.width - margin * 2, height: footerY - y - 18)
                    let path = CGPath(rect: rect, transform: nil)
                    let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: location, length: 0), path, nil)
                    let range = CTFrameGetVisibleStringRange(frame)
                    guard range.length > 0 else { newPage(); continue }
                    guard let cg = UIGraphicsGetCurrentContext() else { return }
                    cg.saveGState(); cg.textMatrix = .identity; cg.translateBy(x: 0, y: page.height); cg.scaleBy(x: 1, y: -1)
                    let flippedPath = CGPath(rect: CGRect(x: rect.minX, y: page.height - rect.maxY, width: rect.width, height: rect.height), transform: nil)
                    let flippedFrame = CTFramesetterCreateFrame(framesetter, CFRange(location: location, length: range.length), flippedPath, nil)
                    CTFrameDraw(flippedFrame, cg); cg.restoreGState()
                    location += range.length
                    if location < attributed.length { newPage() } else { y += min(rect.height, CTFramesetterSuggestFrameSizeWithConstraints(framesetter, CFRange(location: max(0, location - range.length), length: range.length), nil, CGSize(width: rect.width, height: .greatestFiniteMagnitude), nil).height) + 24 }
                }
            }

            newPage()
            y = 210
            drawLine(options.title, font: .boldSystemFont(ofSize: 32), color: options.accent, spacing: 12)
            drawLine(String(localized: "Memories, milestones, and little moments of \(babyName)"), font: .systemFont(ofSize: 16), color: .secondaryLabel, spacing: 18)
            drawLine(String(localized: "Exported \(Date.now.formatted(date: .long, time: .omitted))"), font: .systemFont(ofSize: 11), color: .secondaryLabel)
            newPage()
            for entry in entries.sorted(by: { $0.date == $1.date ? $0.createdAt < $1.createdAt : $0.date < $1.date }) {
                if y > footerY - 110 { newPage() }
                drawLine(entry.title, font: .boldSystemFont(ofSize: 20), color: options.accent, spacing: 4)
                drawLine(entry.date.formatted(date: .long, time: .omitted), font: .systemFont(ofSize: 11), color: .secondaryLabel)
                if !entry.tags.isEmpty { drawLine(entry.tags.map { "#\($0)" }.joined(separator: "  "), font: .italicSystemFont(ofSize: 11), color: options.accent) }
                if options.includePhotos, let data = photoData[entry.id], let image = UIImage(data: data) {
                    let scale = min((page.width - margin * 2) / image.size.width, 240 / image.size.height, 1), size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                    if y + size.height > footerY - 20 { newPage() }; image.draw(in: CGRect(x: margin, y: y, width: size.width, height: size.height)); y += size.height + 12
                }
                drawPaginated(entry.body)
            }
            if y > footerY - 80 { newPage() }
            drawLine(String(localized: "May these little moments always bring you joy."), font: .italicSystemFont(ofSize: 14), color: options.accent)
            footer()
        }
        let cleanName = babyName.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        let date = Date.now.formatted(.iso8601.year().month().day()).replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(cleanName.isEmpty ? "Baby" : cleanName)-Baby-Diary-\(date).pdf")
        try data.write(to: url, options: .atomic); return url
    }
    enum ExportError: LocalizedError { case noEntries; var errorDescription: String? { String(localized: "There are no diary entries to export.") } }
}
