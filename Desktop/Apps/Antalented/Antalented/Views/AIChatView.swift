import SwiftUI

struct AIChatView: View {
    @EnvironmentObject var appState: AppState
    @State private var messageText = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back") { appState.currentScreen = .home }
                    .style(.caption)
                    .foregroundColor(.theme.gold)
                Spacer()
                Text(appState.advisorChatUsageLabel)
                    .style(.monoData)
                    .foregroundColor(appState.advisorChatUnavailable ? .theme.gold : .theme.ash)
                Button("New chat") {
                    appState.startNewAdvisorChat()
                    messageText = ""
                }
                .style(.caption)
                .foregroundColor(.theme.gold)
            }
            .padding(16)
            .background(Color.theme.obsidian)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(appState.advisorFeed) { block in
                        AdvisorBlockCard(block: block)
                    }
                    if let error = appState.premiumErrorMessage, !error.isEmpty {
                        Text(error)
                            .style(.caption)
                            .foregroundColor(.theme.ember)
                    }
                }
                .padding(16)
            }
            .background(Color.theme.void)

            HStack(spacing: 12) {
                TextField(appState.advisorComposerPlaceholder, text: $messageText, axis: .vertical)
                    .padding(14)
                    .background(Color.theme.graphite)
                    .foregroundColor(.theme.bone)
                    .cornerRadius(14)
                    .lineLimit(1...5)
                    .disabled(appState.advisorChatUnavailable)

                Button("Send") {
                    let outgoing = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !outgoing.isEmpty else { return }
                    messageText = ""
                    Task { await appState.sendChatMessage(outgoing) }
                }
                .style(.bodyEmphasis)
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.theme.ember)
                .cornerRadius(14)
                .disabled(appState.advisorChatUnavailable || appState.isSendingChat || messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(16)
            .background(Color.theme.obsidian)
        }
        .task {
            appState.seedChatIfNeeded()
            await appState.bootstrapPremiumContentIfNeeded()
            if let prefill = appState.consumeAdvisorComposerPrefill() { messageText = prefill }
            if let pending = appState.consumePendingChatPrompt() { await appState.sendChatMessage(pending) }
        }
        .onChange(of: appState.advisorComposerPrefill) { _, _ in
            if let prefill = appState.consumeAdvisorComposerPrefill() { messageText = prefill }
        }
    }
}

private struct AdvisorBlockCard: View {
    @EnvironmentObject var appState: AppState
    let block: AdvisorFeedBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !block.eyebrow.isEmpty {
                Text(block.eyebrow)
                    .style(.monoData)
                    .foregroundColor(.theme.gold)
            }
            if !block.title.isEmpty {
                Text(block.title)
                    .style(.headline)
                    .foregroundColor(.theme.bone)
            }
            if !block.body.isEmpty {
                Text(block.body)
                    .style(.body)
                    .foregroundColor(block.type == .userMessage ? .theme.bone : .theme.smoke)
            }
            ForEach(block.bullets, id: \.self) { bullet in
                Text("• \(bullet)")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
            }
            if !block.actions.isEmpty {
                FlowButtons(actions: block.actions)
            }
            if !block.choices.isEmpty {
                VStack(spacing: 8) {
                    ForEach(block.choices) { choice in
                        Button {
                            appState.performAdvisorChoice(choice)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(choice.title)
                                    .style(.bodyEmphasis)
                                    .foregroundColor(.theme.bone)
                                if !choice.subtitle.isEmpty {
                                    Text(choice.subtitle)
                                        .style(.caption)
                                        .foregroundColor(.theme.ash)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Color.theme.steel.opacity(0.45))
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .background(block.type == .userMessage ? Color.theme.steel.opacity(0.55) : Color.theme.graphite.opacity(0.9))
        .cornerRadius(16)
    }
}

private struct FlowButtons: View {
    @EnvironmentObject var appState: AppState
    let actions: [AdvisorFeedAction]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(actions) { action in
                Button(action.label) {
                    appState.performAdvisorAction(action)
                }
                .buttonStyle(.plain)
                .style(.caption)
                .foregroundColor(.theme.bone)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.theme.steel.opacity(0.65))
                .cornerRadius(10)
            }
        }
    }
}
