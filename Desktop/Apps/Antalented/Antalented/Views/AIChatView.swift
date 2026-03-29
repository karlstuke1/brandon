import SwiftUI

struct AIChatView: View {
    @EnvironmentObject var appState: AppState
    @State private var messageText = ""

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                Divider()
                    .background(Color.theme.steel)

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            if appState.advisorFeed.isEmpty && !appState.isAdvisorTyping {
                                EmptyAdvisorState()
                            }

                            ForEach(appState.advisorFeed) { block in
                                AdvisorFeedBlockView(
                                    block: block,
                                    onAction: { action in
                                        appState.performAdvisorAction(action)
                                    },
                                    onChoice: { choice in
                                        appState.performAdvisorChoice(choice)
                                    }
                                )
                                .id(block.id)
                            }

                            if appState.isAdvisorTyping {
                                AdvisorTypingIndicator()
                                    .id("ADVISOR_TYPING")
                            }

                            if let restriction = appState.advisorChatRestrictionMessage {
                                Text(restriction)
                                    .style(.caption)
                                    .foregroundColor(.theme.ash)
                                    .padding(.horizontal, 4)
                            } else if let error = appState.premiumErrorMessage, !error.isEmpty {
                                Text(error)
                                    .style(.caption)
                                    .foregroundColor(.theme.ash)
                                    .padding(.horizontal, 4)
                            }

                            Color.clear
                                .frame(height: 8)
                                .id("CHAT_BOTTOM")
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 18)
                        .padding(.bottom, 28)
                    }
                    .onAppear {
                        scrollToBottom(proxy: proxy, animated: false)
                    }
                    .onChange(of: appState.advisorFeed.last?.id) { _, _ in
                        scrollToBottom(proxy: proxy, animated: true)
                    }
                    .onChange(of: appState.isAdvisorTyping) { _, _ in
                        scrollToBottom(proxy: proxy, animated: true)
                    }
                }

                composer
            }
        }
        .task {
            appState.seedChatIfNeeded()
            await appState.bootstrapPremiumContentIfNeeded()

            if let prefill = appState.consumeAdvisorComposerPrefill() {
                messageText = prefill
            }

            if let pendingPrompt = appState.consumePendingChatPrompt() {
                await appState.sendChatMessage(pendingPrompt)
            }
        }
        .onChange(of: appState.advisorComposerPrefill) { _, newValue in
            guard !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            if let prefill = appState.consumeAdvisorComposerPrefill() {
                messageText = prefill
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button(action: {
                withAnimation {
                    appState.currentScreen = .home
                }
            }) {
                Image(systemName: "chevron.left")
                    .foregroundColor(.theme.bone)
                    .frame(width: 38, height: 38)
                    .background(Color.theme.graphite.opacity(0.9))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember, .theme.gold],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)

                Image(systemName: "brain.head.profile")
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("AI ADVISOR")
                    .style(.monoData)
                    .foregroundColor(.theme.ember)

                Text("Short, practical guidance")
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Button("New chat") {
                    appState.startNewAdvisorChat()
                    messageText = ""
                }
                .buttonStyle(.plain)
                .style(.caption)
                .foregroundColor(.theme.ember)
                .disabled(appState.isSendingChat)

                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.isAdvisorTyping ? Color.theme.gold : Color.theme.frost)
                        .frame(width: 7, height: 7)

                    Text(appState.isAdvisorTyping ? "Rendering" : "Live")
                        .style(.caption)
                        .foregroundColor(appState.isAdvisorTyping ? .theme.gold : .theme.smoke)
                }

                Text("Interactive feed")
                    .style(.caption)
                    .foregroundColor(.theme.ash)

                Text(appState.advisorChatUsageLabel)
                    .style(.caption)
                    .foregroundColor(appState.advisorChatUnavailable ? .theme.gold : .theme.ash)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var composer: some View {
        VStack(spacing: 10) {
            HStack(alignment: .bottom, spacing: 12) {
                TextField(
                    appState.advisorComposerPlaceholder,
                    text: $messageText,
                    axis: .vertical
                )
                .disabled(appState.advisorChatUnavailable)
                .padding(14)
                .background(Color.theme.graphite)
                .cornerRadius(16)
                .foregroundColor(.theme.bone)
                .lineLimit(1...5)

                Button {
                    let outgoing = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !outgoing.isEmpty else { return }
                    messageText = ""

                    Task {
                        await appState.sendChatMessage(outgoing)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [.theme.blood, .theme.ember],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 52, height: 52)

                        if appState.isSendingChat {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "arrow.up")
                                .foregroundColor(.white)
                                .font(.system(size: 18, weight: .semibold))
                        }
                    }
                }
                .disabled(
                    appState.isSendingChat ||
                    appState.advisorChatUnavailable ||
                    messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .padding(.top, 12)
        .background(Color.theme.obsidian.opacity(0.96))
    }

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.easeOut(duration: 0.26)) {
                proxy.scrollTo("CHAT_BOTTOM", anchor: .bottom)
            }
        } else {
            proxy.scrollTo("CHAT_BOTTOM", anchor: .bottom)
        }
    }
}

private struct EmptyAdvisorState: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(.theme.gold)

            Text("Start anywhere.")
                .style(.bodyEmphasis)
                .foregroundColor(.theme.bone)

            Text("Type what you want help with.")
                .style(.caption)
                .foregroundColor(.theme.smoke)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }
}

private struct AdvisorFeedBlockView: View {
    let block: AdvisorFeedBlock
    let onAction: (AdvisorFeedAction) -> Void
    let onChoice: (AdvisorFeedChoice) -> Void

    var body: some View {
        switch block.type {
        case .userMessage:
            HStack {
                Spacer(minLength: 40)
                UserBubble(text: block.body)
            }

        case .assistantMessage:
            HStack(alignment: .bottom, spacing: 10) {
                AdvisorAvatar()
                AssistantBubble(block: block)
                Spacer(minLength: 26)
            }

        case .signalCard:
            FeedCardShell(block: block) {
                VStack(alignment: .leading, spacing: 14) {
                    BlockHeader(block: block)

                    if !block.body.isEmpty {
                        Text(block.body)
                            .style(.body)
                            .foregroundColor(.theme.bone)
                            .lineSpacing(4)
                    }

                    if !block.metrics.isEmpty {
                        LazyVGrid(
                            columns: [GridItem(.flexible()), GridItem(.flexible())],
                            spacing: 10
                        ) {
                            ForEach(block.metrics) { metric in
                                MetricTile(metric: metric)
                            }
                        }
                    }

                    BlockFootnote(block: block)
                }
            }

        case .directiveCard, .microRitual:
            FeedCardShell(block: block) {
                VStack(alignment: .leading, spacing: 14) {
                    BlockHeader(block: block)

                    if !block.body.isEmpty {
                        Text(block.body)
                            .style(.body)
                            .foregroundColor(.theme.bone)
                            .lineSpacing(4)
                    }

                    if !block.bullets.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(block.bullets.enumerated()), id: \.offset) { index, bullet in
                                HStack(alignment: .top, spacing: 10) {
                                    ZStack {
                                        Circle()
                                            .fill(block.accentColor.opacity(0.18))
                                            .frame(width: 22, height: 22)

                                        Text("\(index + 1)")
                                            .style(.caption)
                                            .foregroundColor(block.accentColor)
                                    }

                                    Text(bullet)
                                        .style(.body)
                                        .foregroundColor(.theme.smoke)
                                        .lineSpacing(4)
                                }
                            }
                        }
                    }

                    if !block.actions.isEmpty {
                        ActionButtonRow(actions: block.actions, onAction: onAction)
                    }

                    BlockFootnote(block: block)
                }
            }

        case .draftReply:
            FeedCardShell(block: block) {
                VStack(alignment: .leading, spacing: 14) {
                    BlockHeader(block: block)

                    if !block.body.isEmpty {
                        Text(block.body)
                            .font(.system(size: 15, weight: .regular, design: .monospaced))
                            .foregroundColor(.theme.bone)
                            .lineSpacing(4)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(0.22))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.theme.steel.opacity(0.9), lineWidth: 1)
                            )
                    }

                    if !block.actions.isEmpty {
                        ActionButtonRow(actions: block.actions, onAction: onAction)
                    }

                    BlockFootnote(block: block)
                }
            }

        case .decisionFork:
            FeedCardShell(block: block) {
                VStack(alignment: .leading, spacing: 14) {
                    BlockHeader(block: block)

                    if !block.body.isEmpty {
                        Text(block.body)
                            .style(.body)
                            .foregroundColor(.theme.bone)
                            .lineSpacing(4)
                    }

                    VStack(spacing: 10) {
                        ForEach(block.choices) { choice in
                            Button {
                                onChoice(choice)
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    if !choice.icon.isEmpty {
                                        Image(systemName: choice.icon)
                                            .foregroundColor(choice.style.color)
                                            .frame(width: 20)
                                    }

                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(choice.title)
                                            .style(.bodyEmphasis)
                                            .foregroundColor(.theme.bone)
                                            .multilineTextAlignment(.leading)

                                        if !choice.subtitle.isEmpty {
                                            Text(choice.subtitle)
                                                .style(.caption)
                                                .foregroundColor(.theme.smoke)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }

                                    Spacer()

                                    Image(systemName: "arrow.up.right")
                                        .foregroundColor(.theme.ash)
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .padding(14)
                                .background(choice.style.color.opacity(0.08))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(choice.style.color.opacity(0.18), lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    BlockFootnote(block: block)
                }
            }

        case .memoryFlash:
            HStack(alignment: .bottom, spacing: 10) {
                AdvisorAvatar(dimmed: true)

                VStack(alignment: .leading, spacing: 8) {
                    if !block.eyebrow.isEmpty {
                        Text(block.eyebrow)
                            .style(.caption)
                            .foregroundColor(block.accentColor)
                    }

                    if !block.title.isEmpty {
                        Text(block.title)
                            .style(.bodyEmphasis)
                            .foregroundColor(.theme.bone)
                    }

                    if !block.body.isEmpty {
                        Text(block.body)
                            .style(.body)
                            .foregroundColor(.theme.smoke)
                            .italic()
                            .lineSpacing(4)
                    }

                    BlockFootnote(block: block)
                }
                .padding(14)
                .background(block.accentColor.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(block.accentColor.opacity(0.20), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Spacer(minLength: 26)
            }

        case .replyChips:
            VStack(alignment: .leading, spacing: 12) {
                if !block.eyebrow.isEmpty || !block.title.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if !block.eyebrow.isEmpty {
                            Text(block.eyebrow)
                                .style(.caption)
                                .foregroundColor(.theme.ash)
                        }

                        if !block.title.isEmpty {
                            Text(block.title)
                                .style(.bodyEmphasis)
                                .foregroundColor(.theme.bone)
                        }
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                    ForEach(block.actions) { action in
                        Button {
                            onAction(action)
                        } label: {
                            HStack(spacing: 8) {
                                if !action.icon.isEmpty {
                                    Image(systemName: action.icon)
                                        .font(.system(size: 12, weight: .semibold))
                                }

                                Text(action.label)
                                    .style(.caption)
                                    .multilineTextAlignment(.leading)

                                Spacer(minLength: 0)
                            }
                            .foregroundColor(action.style.color)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(action.style.color.opacity(0.10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(action.style.color.opacity(0.18), lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct AdvisorAvatar: View {
    var dimmed: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [.theme.blood, .theme.ember, .theme.gold],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 28, height: 28)

            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
        }
        .opacity(dimmed ? 0.72 : 1)
    }
}

private struct AssistantBubble: View {
    let block: AdvisorFeedBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !block.eyebrow.isEmpty {
                Text(block.eyebrow)
                    .style(.caption)
                    .foregroundColor(block.accentColor)
            }

            if !block.title.isEmpty {
                Text(block.title)
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)
            }

            Text(block.body)
                .style(.body)
                .foregroundColor(.theme.bone)
                .lineSpacing(4)

            BlockFootnote(block: block)
        }
        .padding(14)
        .background(Color.theme.graphite.opacity(0.94))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(block.accentColor.opacity(0.16), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct UserBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .style(.body)
            .foregroundColor(.white)
            .lineSpacing(4)
            .padding(14)
            .background(
                LinearGradient(
                    colors: [.theme.blood, .theme.ember],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct FeedCardShell<Content: View>: View {
    let block: AdvisorFeedBlock
    let content: Content

    init(
        block: AdvisorFeedBlock,
        @ViewBuilder content: () -> Content
    ) {
        self.block = block
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .padding(16)
        .background(Color.theme.graphite.opacity(0.86))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(block.accentColor.opacity(0.20), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}

private struct BlockHeader: View {
    let block: AdvisorFeedBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !block.eyebrow.isEmpty {
                Text(block.eyebrow)
                    .style(.caption)
                    .foregroundColor(block.accentColor)
            }

            if !block.title.isEmpty {
                Text(block.title)
                    .style(.headline)
                    .foregroundColor(.theme.bone)
            }
        }
    }
}

private struct BlockFootnote: View {
    let block: AdvisorFeedBlock

    var body: some View {
        if !block.footnote.isEmpty {
            Text(block.footnote)
                .style(.caption)
                .foregroundColor(.theme.ash)
        }
    }
}

private struct MetricTile: View {
    let metric: AdvisorFeedMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(metric.label)
                .style(.caption)
                .foregroundColor(.theme.ash)

            Text(metric.value)
                .style(.bodyEmphasis)
                .foregroundColor(metric.accentColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme.steel.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct ActionButtonRow: View {
    let actions: [AdvisorFeedAction]
    let onAction: (AdvisorFeedAction) -> Void

    var body: some View {
        VStack(spacing: 10) {
            ForEach(actions) { action in
                Button {
                    onAction(action)
                } label: {
                    HStack(spacing: 10) {
                        if !action.icon.isEmpty {
                            Image(systemName: action.icon)
                                .foregroundColor(action.style.color)
                        }

                        Text(action.label)
                            .style(.bodyEmphasis)
                            .foregroundColor(.theme.bone)

                        Spacer()

                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.theme.ash)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(action.style.color.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(action.style.color.opacity(0.18), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct AdvisorTypingIndicator: View {
    @State private var activeIndex = 0
    private let timer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            AdvisorAvatar()

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(index == activeIndex ? Color.theme.ember : Color.theme.ash.opacity(0.35))
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.theme.graphite.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 18))

            Spacer()
        }
        .onReceive(timer) { _ in
            activeIndex = (activeIndex + 1) % 3
        }
    }
}

private extension AdvisorFeedToneStyle {
    var color: Color {
        switch self {
        case .ember:
            return .theme.ember
        case .frost:
            return .theme.frost
        case .gold:
            return .theme.gold
        case .steel:
            return .theme.smoke
        }
    }
}

private extension AdvisorFeedBlock {
    var accentColor: Color {
        let trimmed = accentHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            switch type {
            case .assistantMessage, .replyChips:
                return .theme.ember
            case .signalCard, .microRitual:
                return .theme.frost
            case .draftReply, .decisionFork:
                return .theme.gold
            case .directiveCard:
                return .theme.ember
            case .memoryFlash:
                return .theme.smoke
            case .userMessage:
                return .theme.blood
            }
        }

        return Color(hex: trimmed)
    }
}

private extension AdvisorFeedMetric {
    var accentColor: Color {
        let trimmed = accentHex.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .theme.bone : Color(hex: trimmed)
    }
}
