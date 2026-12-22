import SwiftUI

struct ClipboardPanel: View {
    @ObservedObject var viewModel: KeyboardViewModel

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(spacing: 5) {
            header

            if viewModel.clipboardItems.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(viewModel.clipboardItems) { item in
                            Button {
                                viewModel.insertVaultItem(item)
                            } label: {
                                clipCard(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.bottom, 4)
                }
            }
        }
        .padding(7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .glassSurface(cornerRadius: 14, tint: FlowTheme.accent.opacity(0.06))
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(FlowTheme.accent)

            Text("Clipboard Vault")
                .font(.system(size: 12, weight: .semibold))

            Text("\(viewModel.clipboardItems.count)")
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.08), in: Capsule())

            Spacer()

            Text("Tap a card to insert")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)

            Button {
                viewModel.refreshClipboard(capture: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FlowTheme.accent)
                    .frame(width: 24, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh clipboard vault")
        }
        .padding(.horizontal, 2)
    }

    private var emptyState: some View {
        VStack(spacing: 5) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(FlowTheme.accent)

            Text("Copy text, then open FlowKey")
                .font(.system(size: 13, weight: .semibold))

            Text("New copies appear here automatically. Pinned items and prompts stay at the top.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func clipCard(_ item: ClipboardItem) -> some View {
        let kind = ContentKind(rawValue: item.kindRaw) ?? .clip
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(FlowTheme.accent)
                }
                Text(kind.title.uppercased())
                    .font(.system(size: 8, weight: .bold))
                    .tracking(0.4)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 2)
                if !item.category.isEmpty {
                    Text(item.category)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Text(item.content)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)
        }
        .padding(7)
        .frame(maxWidth: .infinity, minHeight: 58, maxHeight: 58, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.ultraThinMaterial))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.32), lineWidth: 0.6)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
