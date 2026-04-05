import SwiftUI

struct PrimaryLanguageSelectionView: View {
    let onSelect: (AppPrimaryLanguage) -> Void

    var body: some View {
        ViewThatFits {
            HStack(spacing: 12) {
                languagePills
            }

            VStack(spacing: 12) {
                languagePills
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var languagePills: some View {
        ForEach(AppPrimaryLanguage.allCases) { language in
            Button {
                onSelect(language)
            } label: {
                Text(language.nativeLabel)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial.opacity(0.55))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    PrimaryLanguageSelectionView { _ in }
}
