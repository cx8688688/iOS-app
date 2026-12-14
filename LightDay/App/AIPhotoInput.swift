import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

struct AIPhotoInput: View {
    @Binding var imageData: Data?
    @Binding var isPreparing: Bool
    @State private var selection: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var message: String?
    @State private var pending: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    requestCamera()
                } label: {
                    Label("拍照", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Palette.sun, in: Capsule())
                        .foregroundStyle(Palette.ink)
                }
                .accessibilityIdentifier("photo.camera")
                PhotosPicker(selection: $selection, matching: .images) {
                    Label("相册", systemImage: "photo")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Palette.input, in: Capsule())
                }
                .accessibilityIdentifier("photo.library")
            }
            .font(.subheadline.bold())
            .foregroundStyle(Color.primary)
            .buttonStyle(.plain)

            if isPreparing {
                ProgressView("准备照片…")
            } else if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .accessibilityLabel("已选择的照片")
                HStack {
                    Text("JPEG · \(max(1, imageData.count / 1024)) KB")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("移除照片", role: .destructive) {
                        pending?.cancel()
                        self.imageData = nil
                        selection = nil
                        message = nil
                    }
                    .font(.footnote.bold())
                }
            }
            if let message {
                Text(verbatim: message).font(.footnote).foregroundStyle(Color.red)
            }
            Text("图片在本机缩小并重新编码。确认发送前不会上传，记录中不保存原图。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            prepare {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw AIImagePreparation.ImageError.unreadable
                }
                return data
            }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraCapture { result in
                showingCamera = false
                guard let result else { return }
                selection = nil
                prepare {
                    guard let data = result.jpegData(compressionQuality: 0.9) else {
                        throw AIImagePreparation.ImageError.unreadable
                    }
                    return data
                }
            }
            .ignoresSafeArea()
        }
        .onDisappear {
            pending?.cancel()
            isPreparing = false
        }
    }

    private func requestCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            message = "当前设备没有可用相机，可改从相册选择。"
            return
        }
        pending?.cancel()
        isPreparing = false
        message = nil
        pending = Task { @MainActor in
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard !Task.isCancelled else { return }
            if allowed {
                showingCamera = true
            } else {
                message = "相机不可用，请在系统设置中允许相机访问，或改从相册选择。"
            }
        }
    }

    private func prepare(_ read: @escaping () async throws -> Data) {
        pending?.cancel()
        imageData = nil
        message = nil
        isPreparing = true
        pending = Task { @MainActor in
            defer { if !Task.isCancelled { isPreparing = false } }
            do {
                let raw = try await read()
                let processed = try await AIImagePreparation.jpeg(from: raw)
                try Task.checkCancellation()
                imageData = processed
            } catch {
                guard !Task.isCancelled else { return }
                selection = nil
                message = (error as? AIImagePreparation.ImageError)?.localizedDescription
                    ?? "照片加载失败，请检查网络或更换图片。"
            }
        }
    }
}

private struct CameraCapture: UIViewControllerRepresentable {
    let completion: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let completion: (UIImage?) -> Void

        init(completion: @escaping (UIImage?) -> Void) {
            self.completion = completion
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            completion(nil)
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            completion(info[.originalImage] as? UIImage)
        }
    }
}
