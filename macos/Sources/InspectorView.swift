import SwiftUI

struct VerificationSheetView: View {
    @ObservedObject var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let l10n = state.l10n
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.infoTitle)
                        .font(.title2.weight(.semibold))
                    Text("PALEOMAP · GPlates pygplates · Metal 4× MSAA")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(20)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(l10n.verificationSummary.enumerated()), id: \.offset) { _, para in
                        Text(para)
                            .font(.callout)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Divider().padding(.vertical, 4)

                    Text(l10n.pick("참고 문헌", "References", "参考文献"))
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(GeoCatalog.references) { ref in
                            if let url = URL(string: ref.url) {
                                Link(destination: url) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.up.right.square")
                                            .font(.caption)
                                        Text(ref.title)
                                            .font(.callout)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
        #if os(macOS)
        .frame(width: 560, height: 520)
        #else
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
    }
}

struct CapitalSearchPopover: View {
    @ObservedObject var state: AppState
    @State private var query: String = ""
    @FocusState private var focused: Bool

    private var matches: [(index: Int, cap: CapitalInfo)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let enumerated = state.dataset.capitals.enumerated().map { ($0.offset, $0.element) }
        if q.isEmpty { return Array(enumerated.prefix(24)) }
        return enumerated.filter { _, c in
            c.ko.lowercased().contains(q) ||
            c.en.lowercased().contains(q) ||
            c.ja.lowercased().contains(q) ||
            c.capKo.lowercased().contains(q) ||
            c.cap.lowercased().contains(q) ||
            c.capJa.lowercased().contains(q) ||
            c.iso.lowercased() == q
        }
    }

    var body: some View {
        let l10n = state.l10n
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(l10n.searchPlaceholder, text: $query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(matches, id: \.index) { item in
                        Button {
                            state.focusCapital(index: item.index)
                            state.showSearch = false
                        } label: {
                            HStack(spacing: 10) {
                                Image(platformImage: state.dataset.croppedFlag(index: item.index))
                                    .resizable()
                                    .interpolation(.high)
                                    .frame(width: 28, height: 21)
                                    .clipShape(RoundedRectangle(cornerRadius: 3))
                                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.primary.opacity(0.15), lineWidth: 0.5))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.cap.countryName(state.lang))
                                        .font(.callout.weight(.medium))
                                    Text(item.cap.capitalName(state.lang))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if state.plantedCapitals.contains(item.index) {
                                    Image(systemName: "flag.fill")
                                        .font(.caption)
                                        .foregroundStyle(Color(hex: 0xC2185B))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
            }
        }
        #if os(macOS)
        .frame(width: 310, height: 380)
        #else
        .frame(minWidth: 290, idealWidth: 340, maxWidth: .infinity, minHeight: 360, idealHeight: 460, maxHeight: .infinity)
        #endif
        .onAppear { focused = true }
    }
}
