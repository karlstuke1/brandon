import SwiftUI

struct AIChatView: View {
    @EnvironmentObject var appState: AppState
    @State private var messageText = ""

    private var quickActions: [QuickActionModel] {
        appState.homeBrief?.quickActions
        ?? appState.psychologyProfile.map(LocalAdvisorFallback.quickActions(for:))
        ?? []
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                Divider()
                    .background(Color.theme.steel)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            if let profile = appState.psychologyProfile {
                                AdvisorStatusCard(profile: profile)
                            }

                            ForEach(appState.chatMessages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }

                            if appState.chatMessages.count <= 1 {
                                quickActionSection
                            }

                            Color.clear
                                .frame(height: 1)
                                .id("CHAT_BOTTOM")
                        }
                        .padding()
                    }
                    .onAppear {
                        scrollToBottom(proxy: proxy, animated: false)
                    }
                    .onChange(of: appState.chatMessages.last?.text ?? "") { _, _ in
                        scrollToBottom(proxy: proxy, animated: true)
                    }
                    .onChange(of: appState.chatMessages.count) { _, _ in
                        scrollToBottom(proxy: proxy, animated: true)
                    }
                }

                if let error = appState.premiumErrorMessage, !error.isEmpty {
                    Text(error)
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                        .padding(.horizontal)
                        .padding(.top, 4)
                }

                composer
            }
        }
        .task {
            appState.seedChatIfNeeded()
            await appState.bootstrapPremiumContentIfNeeded()

            if let pendingPrompt = appState.consumePendingChatPrompt() {
                await appState.sendChatMessage(pendingPrompt)
            }
        }
    }

    private var header: some View {
        HStack {
            Button(action: {
                withAnimation {
                    appState.currentScreen = .home
                }
            }) {
                Image(systemName: "chevron.left")
                    .foregroundColor(.theme.bone)
                    .padding()
            }

            Spacer()

            VStack(spacing: 4) {
                Text("AI ADVISOR")
                    .style(.monoData)
                    .foregroundColor(.theme.ember)
                Text(appState.psychologyProfile?.archetypeName ?? "Premium Advisor")
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
            }

            Spacer()

            Image(systemName: "chevron.left")
                .foregroundColor(.clear)
                .padding()
        }
    }

    private var quickActionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Suggested entries")
                .style(.caption)
                .foregroundColor(.theme.ash)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(quickActions) { action in
                Button {
                    Task {
                        await appState.sendChatMessage(action.prompt)
                    }
                } label: {
                    HStack {
                        Text(action.title)
                            .style(.body)
                            .foregroundColor(.theme.bone)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .foregroundColor(.theme.ash)
                    }
                    .padding()
                    .background(Color.theme.graphite.opacity(0.75))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 12) {
            TextField(
                "Describe the pressure, conflict, or decision…",
                text: $messageText,
                axis: .vertical
            )
            .padding(14)
            .background(Color.theme.graphite)
            .cornerRadius(14)
            .foregroundColor(.theme.bone)
            .lineLimit(1...4)

            Button {
                let outgoing = messageText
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
                        .frame(width: 48, height: 48)

                    if appState.isSendingChat {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.up")
                            .foregroundColor(.white)
                    }
                }
            }
            .disabled(appState.isSendingChat || messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
        .background(Color.theme.obsidian.opacity(0.95))
    }

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo("CHAT_BOTTOM", anchor: .bottom)
            }
        } else {
            proxy.scrollTo("CHAT_BOTTOM", anchor: .bottom)
        }
    }
}

private struct AdvisorStatusCard: View {
    let profile: PsychologyProfileModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DOSSIER SIGNAL")
                .style(.monoData)
                .foregroundColor(.theme.ember)

            Text(profile.narrativeSummary)
                .style(.body)
                .foregroundColor(.theme.smoke)
                .lineSpacing(4)

            HStack(spacing: 8) {
                ForEach(profile.metricCards, id: \.label) { metric in
                    VStack(spacing: 6) {
                        Text(metric.label)
                            .style(.caption)
                            .foregroundColor(.theme.ash)
                        Text("\(metric.value)")
                            .style(.bodyEmphasis)
                            .foregroundColor(.theme.bone)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.theme.steel.opacity(0.45))
                    .cornerRadius(12)
                }
            }
        }
        .padding()
        .background(Color.theme.graphite.opacity(0.8))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.theme.ember.opacity(0.2), lineWidth: 1)
        )
    }
}

private struct ChatBubble: View {
    let message: ChatMessageModel

    var isAssistant: Bool { message.role == .assistant }

    var body: some View {
        HStack {
            if isAssistant {
                bubble
                Spacer(minLength: 40)
            } else {
                Spacer(minLength: 40)
                bubble
            }
        }
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(isAssistant ? "Advisor" : "You")
                    .style(.caption)
                    .foregroundColor(isAssistant ? .theme.ember : .theme.frost)

                if message.isStreaming {
                    ProgressView()
                        .scaleEffect(0.7)
                        .tint(.theme.ash)
                }
            }

            Text(message.text.isEmpty && message.isStreaming ? "Syncing response…" : message.text)
                .style(.body)
                .foregroundColor(.theme.bone)
                .lineSpacing(4)
        }
        .padding(14)
        .background(isAssistant ? Color.theme.graphite.opacity(0.92) : Color.theme.steel.opacity(0.92))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    (isAssistant ? Color.theme.ember : Color.theme.frost).opacity(0.18),
                    lineWidth: 1
                )
        )
    }
}
