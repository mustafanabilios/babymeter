import Foundation

/// Stable, file-backed media metadata. Models persist the encoded array while legacy photo fields remain untouched.
enum MediaAttachmentKind: String, Codable, Sendable { case photo, video }

struct MediaAttachment: Identifiable, Codable, Equatable, Sendable {
    var id: UUID = UUID()
    var kind: MediaAttachmentKind
    var filename: String
    var thumbnailFilename: String?
    var originalFilename: String?
    var createdAt: Date = .now
    var duration: TimeInterval?
}

enum MediaAttachmentCodec {
    static func decode(_ data: Data) -> [MediaAttachment] {
        guard !data.isEmpty else { return [] }
        return (try? JSONDecoder().decode([MediaAttachment].self, from: data)) ?? []
    }

    static func encode(_ attachments: [MediaAttachment]) -> Data {
        (try? JSONEncoder().encode(attachments)) ?? Data()
    }

    static func includingLegacyPhoto(_ data: Data, filename: String?) -> [MediaAttachment] {
        var values = decode(data)
        if values.isEmpty, let filename {
            values = [MediaAttachment(kind: .photo, filename: filename)]
        }
        return values
    }
}
