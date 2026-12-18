#if os(iOS)
import Photos
import SwiftUI
import UIKit

struct CapturedImagesView: View {
    private struct Capture: Identifiable, Sendable {
        let id: String
        let name: String
        let date: Date?
    }

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var captures: [Capture]?
    @State private var accessDenied = false

    var body: some View {
        Group {
            if accessDenied {
                ContentUnavailableView {
                    Label(L("capture.open_error"), systemImage: "photo.on.rectangle")
                } actions: {
                    Button(L("home.settings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                }
            } else if let captures {
                if captures.isEmpty {
                    ContentUnavailableView(L("capture.empty"), systemImage: "photo.on.rectangle")
                } else {
                    List(captures) { capture in
                        NavigationLink {
                            CaptureDetail(capture: capture)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                if let date = capture.date {
                                    Text(date, format: .dateTime.year().month().day().hour().minute().second())
                                }
                                Text(capture.name)
                                    .font(.subheadline)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(L("home.capture_open"))
        .task(id: scenePhase) {
            if scenePhase == .active { await loadCaptures() }
        }
    }

    private func loadCaptures() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard !Task.isCancelled else { return }
        guard status == .authorized || status == .limited else {
            accessDenied = true
            captures = nil
            return
        }
        accessDenied = false
        let scan = Task.detached(priority: .userInitiated) { Self.fetchCaptures() }
        let images = await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
        if !Task.isCancelled { captures = images }
    }

    private nonisolated static func fetchCaptures() -> [Capture] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let assets = PHAsset.fetchAssets(with: .image, options: options)
        var captures: [Capture] = []
        assets.enumerateObjects { asset, _, stop in
            if Task.isCancelled {
                stop.pointee = true
                return
            }
            guard let name = PHAssetResource.assetResources(for: asset)
                .first(where: { $0.type == .photo })?.originalFilename,
                  CallPhoto.isCapture(name) else { return }
            captures.append(Capture(id: asset.localIdentifier, name: name, date: asset.creationDate))
        }
        return captures
    }

    private struct CaptureDetail: View {
        let capture: Capture
        @State private var image: UIImage?
        @State private var unavailable = false

        var body: some View {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel(capture.name)
                } else if unavailable {
                    ContentUnavailableView(L("capture.open_error"), systemImage: "photo.on.rectangle")
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(capture.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let image {
                    let picture = Image(uiImage: image)
                    ShareLink(item: picture, preview: SharePreview(capture.name, image: picture))
                }
            }
            .task {
                let data = await photoData()
                if !Task.isCancelled {
                    image = data.flatMap { UIImage(data: $0) }
                    unavailable = image == nil
                }
            }
        }

        private func photoData() async -> Data? {
            guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [capture.id], options: nil).firstObject else {
                return nil
            }
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true
            return await withCheckedContinuation { continuation in
                PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                    continuation.resume(returning: data)
                }
            }
        }
    }
}
#endif
