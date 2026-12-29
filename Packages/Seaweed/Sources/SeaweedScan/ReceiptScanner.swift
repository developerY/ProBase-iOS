import FoundationModels
import PhotosUI
import SwiftUI
import SeaweedModel
import SeaweedUI

/// Where a receipt comes from.
public enum ReceiptSource: String, Identifiable, Sendable {
    /// The document camera. Falls back to the photo library on devices without a camera.
    case camera
    /// A photo or screenshot that's already in Photos.
    case photoLibrary

    public var id: String { rawValue }
}

extension View {
    /// Runs the receipt flow when `source` is set: capture, read on the device, then review in
    /// the expense editor. `onSave` gets the expense only if the user saves it.
    public func receiptScanner(
        source: Binding<ReceiptSource?>, currencyCode: String, onSave: @escaping (Expense) -> Void
    ) -> some View {
        modifier(ReceiptScannerModifier(source: source, currencyCode: currencyCode, onSave: onSave))
    }
}

/// Reads one receipt, once. It lives outside the review sheet's view, so a sheet that SwiftUI
/// re-creates while presenting can't restart or cancel the work; only a real dismiss cancels it.
@Observable
private final class ReceiptScanJob: Identifiable {
    enum Phase {
        case reading
        case understanding
        case ready(Expense, usedAppleIntelligence: Bool)
        case noText
    }

    let id = UUID()
    let images: [UIImage]
    private(set) var phase = Phase.reading
    @ObservationIgnored private var task: Task<Void, Never>?

    init(images: [UIImage], session: LanguageModelSession?) {
        self.images = images
        let pages = images.compactMap { image -> (image: CGImage, orientation: CGImagePropertyOrientation)? in
            image.cgImage.map { ($0, CGImagePropertyOrientation(image.imageOrientation)) }
        }
        task = Task { [weak self] in
            do {
                let text = try await ReceiptReader.text(from: pages)
                guard !Task.isCancelled else { return }
                self?.phase = .understanding
                let draft = await ReceiptReader.draft(from: text, session: session)
                guard !Task.isCancelled else { return }
                withAnimation {
                    self?.phase = .ready(draft.expense(), usedAppleIntelligence: draft.source == .appleIntelligence)
                }
            } catch {
                // A cancelled scan isn't a failed one.
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                self?.phase = .noText
            }
        }
    }

    func cancel() { task?.cancel() }

    func enterByHand() {
        phase = .ready(Expense(amount: 0, category: .other), usedAppleIntelligence: false)
    }
}

private struct ReceiptScannerModifier: ViewModifier {
    @Binding var source: ReceiptSource?
    let currencyCode: String
    let onSave: (Expense) -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var captured: [UIImage]?
    @State private var job: ReceiptScanJob?
    @State private var activeJob: ReceiptScanJob?
    @State private var session: LanguageModelSession?

    func body(content: Content) -> some View {
        content
            .onChange(of: source) { _, source in
                // Load the model while the user frames the receipt, not after.
                guard source != nil, session == nil else { return }
                session = ReceiptReader.makeSession()
                session?.prewarm()
            }
            .fullScreenCover(isPresented: showsCamera, onDismiss: startCapturedScan) {
                DocumentCamera { images in
                    captured = images
                    source = nil
                } onCancel: {
                    source = nil
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: showsPhotos, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        start(images: [image])
                    }
                }
            }
            .sheet(item: $job, onDismiss: {
                activeJob?.cancel()
                activeJob = nil
            }) { job in
                ReceiptReviewView(job: job, currencyCode: currencyCode, onSave: onSave)
            }
    }

    private func start(images: [UIImage]) {
        let newJob = ReceiptScanJob(images: images, session: session ?? ReceiptReader.makeSession())
        // A session answers one receipt; the next scan gets a fresh one.
        session = nil
        activeJob = newJob
        job = newJob
    }

    /// Present the review only once the camera has gone, so the two don't collide.
    private func startCapturedScan() {
        guard let images = captured else { return }
        captured = nil
        start(images: images)
    }

    private var showsCamera: Binding<Bool> {
        Binding {
            source == .camera && DocumentCamera.isSupported
        } set: { shown in
            if !shown { source = nil }
        }
    }

    private var showsPhotos: Binding<Bool> {
        Binding {
            source == .photoLibrary || (source == .camera && !DocumentCamera.isSupported)
        } set: { shown in
            if !shown { source = nil }
        }
    }
}

/// Shows progress while the receipt is read, then the pre-filled expense editor.
private struct ReceiptReviewView: View {
    let job: ReceiptScanJob
    let currencyCode: String
    let onSave: (Expense) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch job.phase {
        case .ready(let expense, let usedAppleIntelligence):
            ExpenseEditor(
                prefilled: expense,
                scan: ScanSummary(image: job.images.first, usedAppleIntelligence: usedAppleIntelligence),
                currencyCode: currencyCode,
                onSave: onSave
            )
        default:
            NavigationStack {
                VStack(spacing: 24) {
                    if let image = job.images.first {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 320)
                            .clipShape(.rect(cornerRadius: 12))
                            .shadow(radius: 8, y: 4)
                            .accessibilityLabel("Receipt photo")
                    }
                    status
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Scan Receipt")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", role: .cancel) { dismiss() }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch job.phase {
        case .reading:
            Label { Text("Reading the receipt…") } icon: { ProgressView() }
        case .understanding:
            Label { Text("Finding the total, date and items…") } icon: { ProgressView() }
        case .noText:
            VStack(spacing: 12) {
                Text("Seaweed couldn't find any text in this photo. Try again in better light, or enter the expense yourself.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Enter by Hand") { job.enterByHand() }
                    .buttonStyle(.borderedProminent)
            }
        case .ready:
            EmptyView()
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
