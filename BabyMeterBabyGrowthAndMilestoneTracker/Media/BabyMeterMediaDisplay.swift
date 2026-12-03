import AVKit
import SwiftUI
import UIKit

struct BabyMeterMediaDisplay: View {
    let mediaItems: [MediaAttachment]
    var fallbackImage: UIImage?
    var onRemove: ((MediaAttachment) -> Void)?
    @State private var selectedID: UUID?
    @State private var showsFallbackImage = false

    init(
        mediaItems: [MediaAttachment],
        fallbackImage: UIImage? = nil,
        onRemove: ((MediaAttachment) -> Void)? = nil
    ) {
        self.mediaItems = mediaItems
        self.fallbackImage = fallbackImage
        self.onRemove = onRemove
    }

    var body: some View {
        Group {
            switch mediaItems.count {
            case 0:
                if let fallbackImage { fallbackHero(fallbackImage) }
            case 1:
                hero(for: mediaItems[0])
            default:
                gallery
            }
        }
        .fullScreenCover(isPresented: viewerPresented) {
            if let selectedID { BabyMeterMediaViewer(mediaItems: mediaItems, selectedID: selectedID) }
        }
        .fullScreenCover(isPresented: $showsFallbackImage) {
            if let fallbackImage { LegacyImageViewer(image: fallbackImage) }
        }
    }

    private var viewerPresented: Binding<Bool> {
        Binding(get: { selectedID != nil }, set: { if !$0 { selectedID = nil } })
    }

    private func fallbackHero(_ image: UIImage) -> some View {
        Button { showsFallbackImage = true } label: {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, minHeight: 220, maxHeight: 430)
                .background(BMColor.background.opacity(0.72))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(10)
        }
        .buttonStyle(.plain)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 6)
        .accessibilityLabel("Baby photo. Open media full screen")
    }

    private func hero(for item: MediaAttachment) -> some View {
        MediaDisplayTile(item: item, style: .hero) { selectedID = item.id }
            .overlay(alignment: .topTrailing) { removeButton(for: item) }
            .padding(10)
            .background(BMColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 14, y: 6)
    }

    private var gallery: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 12) {
                ForEach(Array(mediaItems.enumerated()), id: \.element.id) { index, item in
                    MediaDisplayTile(item: item, style: .thumbnail) { selectedID = item.id }
                        .overlay(alignment: .topTrailing) { removeButton(for: item) }
                        .accessibilityLabel(accessibilityLabel(for: item, index: index))
                }
            }
            .padding(10)
        }
        .scrollIndicators(.hidden)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 6)
        .overlay(alignment: Alignment.bottomTrailing) {
            Text("\(mediaItems.count) items")
                .font(.bmBodyMedium(11))
                .foregroundStyle(BMColor.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(16)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func removeButton(for item: MediaAttachment) -> some View {
        if let onRemove {
            Button(role: .destructive) { onRemove(item) } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .black.opacity(0.68))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(item.kind == .video ? "Remove video" : "Remove photo")
        }
    }

    private func accessibilityLabel(for item: MediaAttachment, index: Int) -> String {
        let kind = item.kind == .video ? "Video" : "Photo"
        return "\(kind) \(index + 1) of \(mediaItems.count). Open media full screen"
    }
}

private struct MediaDisplayTile: View {
    enum Style { case hero, thumbnail }
    let item: MediaAttachment
    let style: Style
    let open: () -> Void
    @State private var image: UIImage?
    @State private var didLoad = false

    var body: some View {
        Button(action: open) {
            ZStack {
                media
                    .frame(maxWidth: style == .hero ? .infinity : 148)
                    .frame(height: style == .hero ? nil : 112)
                    .frame(minHeight: style == .hero ? 220 : nil)
                    .frame(maxHeight: style == .hero ? 430 : nil)
                    .background(BMColor.background.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                if item.kind == .video { videoBadge }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.kind == .video ? "Baby video. Play video" : "Baby photo. Open media full screen")
        .task(id: item.id) {
            image = await MediaAttachmentStore.shared.thumbnail(for: item, maxPixels: style == .hero ? 1800 : 360)
            didLoad = true
        }
    }

    @ViewBuilder private var media: some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: style == .hero ? .fit : .fill)
                .clipped()
        } else if didLoad {
            missingMedia
        } else {
            ProgressView().tint(BMColor.sage).accessibilityLabel("Loading media")
        }
    }

    private var missingMedia: some View {
        VStack(spacing: 8) {
            Image(systemName: item.kind == .video ? "video.slash" : "photo.badge.exclamationmark")
                .font(.title2)
            Text("Media unavailable").font(.bmBody(12))
        }
        .foregroundStyle(BMColor.textSecondary)
    }

    private var videoBadge: some View {
        VStack {
            Spacer()
            HStack {
                ZStack {
                    Circle().fill(BMColor.coral)
                    Image(systemName: "play.fill").font(.headline).foregroundStyle(.white).offset(x: 1)
                }
                .frame(width: style == .hero ? 58 : 38, height: style == .hero ? 58 : 38)
                .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                if let duration = item.duration, style == .thumbnail {
                    Text(durationLabel(duration)).font(.caption2.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .background(.black.opacity(0.58), in: Capsule())
                }
            }
            Spacer()
        }
    }

    private func durationLabel(_ duration: TimeInterval) -> String {
        let seconds = max(0, Int(duration.rounded()))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct BabyMeterMediaViewer: View {
    let mediaItems: [MediaAttachment]
    @Environment(\.dismiss) private var dismiss
    @State private var selectedID: UUID

    init(mediaItems: [MediaAttachment], selectedID: UUID) {
        self.mediaItems = mediaItems
        _selectedID = State(initialValue: selectedID)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            TabView(selection: $selectedID) {
                ForEach(Array(mediaItems.enumerated()), id: \.element.id) { index, item in
                    MediaViewerPage(item: item)
                        .tag(item.id)
                        .accessibilityLabel(viewerLabel(for: item, index: index))
                }
            }
            .tabViewStyle(.page(indexDisplayMode: mediaItems.count > 1 ? .automatic : .never))
            closeButton
        }
        .preferredColorScheme(.dark)
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.black.opacity(0.58), in: Circle())
        }
        .padding(.top, 8)
        .padding(.trailing, 16)
        .accessibilityLabel("Close media viewer")
    }

    private func viewerLabel(for item: MediaAttachment, index: Int) -> String {
        let kind = item.kind == .video ? "Baby video" : "Baby photo"
        return "\(kind), \(index + 1) of \(mediaItems.count)"
    }
}

private struct MediaViewerPage: View {
    let item: MediaAttachment
    var body: some View {
        Group {
            if item.kind == .video { FullScreenVideo(item: item) }
            else { ZoomableMediaImage(item: item) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 64)
    }
}

private struct ZoomableMediaImage: View {
    let item: MediaAttachment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var image: UIImage?
    @State private var didLoad = false
    @State private var scale = 1.0
    @GestureState private var pinchScale = 1.0

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
                    .scaleEffect(scale * pinchScale)
                    .gesture(magnifyGesture)
                    .onTapGesture(count: 2) { resetZoom() }
            } else if didLoad {
                ContentUnavailableView("Photo unavailable", systemImage: "photo.badge.exclamationmark")
                    .foregroundStyle(.white.opacity(0.8))
            } else {
                ProgressView().tint(.white).accessibilityLabel("Loading photo")
            }
        }
        .task(id: item.id) {
            image = await MediaAttachmentStore.shared.thumbnail(for: item, maxPixels: 2600)
            didLoad = true
        }
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .updating($pinchScale) { value, state, _ in state = value.magnification }
            .onEnded { value in scale = min(max(scale * value.magnification, 1), 5) }
    }

    private func resetZoom() {
        if reduceMotion { scale = 1 } else { withAnimation(.easeOut(duration: 0.2)) { scale = 1 } }
    }
}

private struct FullScreenVideo: View {
    let item: MediaAttachment
    @State private var player: AVPlayer?

    var body: some View {
        Group {
            if let player { VideoPlayer(player: player) }
            else { ProgressView().tint(.white).accessibilityLabel("Loading video") }
        }
        .task(id: item.id) {
            let url = await MediaAttachmentStore.shared.url(for: item)
            player = AVPlayer(url: url)
        }
        .onDisappear {
            player?.pause()
            player?.replaceCurrentItem(with: nil)
            player = nil
        }
        .accessibilityLabel("Play video")
    }
}

private struct LegacyImageViewer: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss
    @State private var scale = 1.0
    @GestureState private var pinchScale = 1.0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            Image(uiImage: image).resizable().scaledToFit()
                .scaleEffect(scale * pinchScale)
                .gesture(
                    MagnifyGesture()
                        .updating($pinchScale) { value, state, _ in state = value.magnification }
                        .onEnded { value in scale = min(max(scale * value.magnification, 1), 5) }
                )
                .padding(.horizontal, 8)
                .padding(.vertical, 64)
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(.black.opacity(0.58), in: Circle())
            }
            .padding(.top, 8).padding(.trailing, 16).accessibilityLabel("Close media viewer")
        }
        .preferredColorScheme(.dark)
    }
}
