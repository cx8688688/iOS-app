import SwiftUI
import UIKit
import PhotosUI
import ImageIO

struct PostcardScreen: View {
    @Environment(TravelStore.self) private var store
    @State private var rendered: UIImage?
    @State private var selection: PhotosPickerItem?
    @State private var custom = false
    @State private var loading = false
    @State private var problem: String?

    var body: some View {
        let ticket = Souvenir(trail: store.trail, journey: store.journey)
        Screen {
            if let ticket {
                if let rendered {
                    let image = Image(uiImage: rendered)
                    image.resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 11, y: 6)
                        .accessibilityLabel(ticket.city + "纪念票，" + ticket.stops.joined(separator: "、"))
                        .accessibilityIdentifier("postcard.image")
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $selection, matching: .images) {
                            Label(custom ? "再换一张" : "换成我的照片", systemImage: "photo")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .floatingPill()
                        }
                        .accessibilityIdentifier("postcard.pick")
                        if custom {
                            Button("还原封面") {
                                selection = nil
                                render(ticket)
                            }
                            .font(.subheadline)
                            .frame(minHeight: 48)
                            .accessibilityIdentifier("postcard.restore")
                        }
                    }
                    .disabled(loading)
                    if loading { ProgressView("正在读取所选照片") }
                    Text("照片仅用于本次预览。请检查画面是否适合分享。票面不含个人手记、打卡时间或定位。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineSpacing(4)
                    ShareLink(item: image, preview: SharePreview(Text(ticket.city + "漫游纪念票"), image: image)) {
                        Label("分享纪念票", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(SunButtonStyle())
                    .disabled(loading)
                    .accessibilityIdentifier("postcard.share")
                } else if problem == nil {
                    ProgressView("正在制作你的纪念票").frame(maxWidth: .infinity)
                }
                if let problem {
                    Text(problem).font(.subheadline).foregroundStyle(.secondary)
                    Button("使用路线封面") {
                        selection = nil
                        render(ticket)
                    }
                    .frame(minHeight: 44)
                }
            } else {
                ContentUnavailableView("打卡全部站点后即可制作", systemImage: "ticket")
            }
        }
        .navigationTitle("城市纪念票")
        .task(id: selection) {
            guard let ticket else { return }
            guard let item = selection else {
                if rendered == nil { render(ticket) }
                return
            }
            loading = true
            problem = nil
            defer { loading = false }
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      let cgImage = await Self.thumbnail(data) else { throw CoverIssue.unavailable }
                guard !Task.isCancelled, selection == item else { return }
                render(ticket, photo: UIImage(cgImage: cgImage))
            } catch {
                guard !Task.isCancelled, selection == item else { return }
                problem = "暂时无法读取，已保留上一张预览。可换一张本机照片再试。"
                selection = nil
            }
        }
    }

    private enum CoverIssue: Error { case unavailable }

    nonisolated static func thumbnail(_ data: Data) async -> CGImage? {
        guard data.count <= 32 * 1024 * 1024,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1800,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    @MainActor
    private func render(_ ticket: Souvenir, photo: UIImage? = nil) {
        if let image = ticket.poster(photo: photo) {
            rendered = image
            custom = photo != nil
            problem = nil
        } else {
            problem = "暂时无法生成纪念票，请重试。"
        }
    }
}

extension Souvenir {
    @MainActor
    func poster(photo: UIImage? = nil) -> UIImage? {
        posterImage(TicketArtwork(ticket: self, photo: photo))
    }
}

extension Invitation {
    @MainActor
    func poster() -> UIImage? {
        posterImage(InvitationArtwork(card: self))
    }
}

@MainActor
private func posterImage<Content: View>(_ content: Content) -> UIImage? {
    let renderer = ImageRenderer(content: content
        .environment(\.colorScheme, .light)
        .environment(\.dynamicTypeSize, .large))
    renderer.scale = 3
    renderer.isOpaque = true
    return renderer.uiImage
}

private struct TicketArtwork: View {
    let ticket: Souvenir
    let photo: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 360, height: 316)
                        .clipped()
                } else {
                    Photo(ticket.cover, alignment: ticket.cover == "quanzhou" ? .top : .center)
                        .frame(width: 360, height: 316)
                }
                LinearGradient(colors: [.black.opacity(0.3), .clear, .black.opacity(0.73)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    Text(ticket.wordmark)
                        .font(.system(size: 85, weight: .black).width(.compressed))
                        .tracking(-0.6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.25)
                        .frame(width: 318, alignment: .leading)
                    Spacer()
                    Text(ticket.city)
                        .font(.system(size: 32, weight: .bold))
                    Text(ticket.title).font(.system(size: 16, weight: .medium))
                }
                .padding(.horizontal, 21)
                .padding(.bottom, 21)
                .foregroundStyle(.white)
            }
            .frame(width: 360, height: 316)
            HStack {
                VStack(alignment: .leading, spacing: 9) {
                    Text(ticket.stops.joined(separator: "  →  "))
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                    Text(ticket.tastes.isEmpty ? ticket.line : "想尝的味道 · " + ticket.tastes.joined(separator: "、"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 5)
                Image(ticket.badge)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 89, height: 89)
                    .shadow(color: .black.opacity(0.18), radius: 6, y: 4)
                    .rotationEffect(.degrees(7))
            }
            .padding(.horizontal, 20)
            .frame(height: 112)
            HStack {
                Label("拾城", systemImage: "location.north.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Text(ticket.badgeName + "   /   城市纪念票")
                    .font(.system(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 22)
            .frame(height: 52)
            .background(Color.sun)
        }
        .frame(width: 360, height: 480)
        .foregroundStyle(Color.ink)
        .background(.white)
    }
}

struct InvitationScreen: View {
    @Environment(TravelStore.self) private var store
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        let trail = store.trail
        let plan = store.journey.activeOuting(in: trail)
        let card = Invitation(trail: trail, pace: store.journey.pace, outing: plan)
        Screen {
            if let image {
                let poster = Image(uiImage: image)
                poster.resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                    .shadow(color: .black.opacity(0.12), radius: 11, y: 6)
                    .accessibilityLabel(card.title + "，" + card.legs.map(\.title).joined(separator: "、"))
                    .accessibilityIdentifier("invite.image")
                Text((plan == nil ? "这张卡展示整条路线。" : "这张卡展示本次选定的站点。") + "只分享路线建议，不附打卡、手记或定位。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
                ShareLink(item: poster, preview: SharePreview(Text(card.title + " · 路线邀请卡"), image: poster)) {
                    Label("分享路线邀请卡", systemImage: "paperplane.fill")
                }
                .buttonStyle(SunButtonStyle())
                .accessibilityIdentifier("invite.share")
            } else if failed {
                Button("生成失败，点此重试") { generate(card) }.buttonStyle(SunButtonStyle())
            } else {
                ProgressView("正在排版").frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("路线邀请卡")
        .task { generate(card) }
    }

    private func generate(_ card: Invitation) {
        image = card.poster()
        failed = image == nil
    }
}

private struct InvitationArtwork: View {
    let card: Invitation

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Photo(card.cover, alignment: card.cover == "quanzhou" ? .top : .center)
                    .frame(width: 360, height: card.cover == "quanzhou" ? 265 : 208)
                    .frame(width: 360, height: 208, alignment: .bottom)
                    .clipped()
                LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 7) {
                    Text("一起去\(card.city) · \(card.theme)")
                        .font(.system(size: 15, weight: .semibold))
                    Text(card.title)
                        .font(.system(size: 33, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("\(card.legs.count) 站  /  约 \(card.minutes) 分钟")
                        .font(.system(size: 15, weight: .medium))
                }
                .foregroundStyle(.white)
                .padding(20)
            }
            .frame(width: 360, height: 208)
            VStack(spacing: 12) {
                ForEach(card.legs) { leg in
                    HStack(spacing: 11) {
                        Photo(leg.image)
                            .frame(width: 51, height: 51)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(leg.title).font(.system(size: 16, weight: .bold))
                            Text(leg.caption).font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        Spacer(minLength: 1)
                        Text("\(leg.minutes) 分").font(.system(size: 14, weight: .medium))
                    }
                }
            }
            .padding(.horizontal, 19)
            .frame(width: 360, height: 220)
            HStack {
                Label("拾城", systemImage: "location.north.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Text("路线邀请卡   /   预计用时不含排队").font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, 21)
            .frame(height: 52)
            .background(Color.sun)
        }
        .frame(width: 360, height: 480)
        .foregroundStyle(Color.ink)
        .background(.white)
    }
}
