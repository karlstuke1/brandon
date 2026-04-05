import SwiftUI

struct EditFanProfileView: View {
    @EnvironmentObject var viewModel: ChatViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isPresented: Bool

    @State private var editableProfile: FanProfile
    @State private var selectedLanguage: AppPrimaryLanguage
    @State private var showDeleteConfirm = false
    @State private var showRelationshipPaywall = false
    @FocusState private var focusedField: Field?
    private var appLanguage: AppPrimaryLanguage { .currentResolved }

    private let originalProfile: FanProfile

    private enum Field {
        case name
        case age
        case location
        case job
        case notes
    }

    init(profile: FanProfile, isPresented: Binding<Bool>) {
        _editableProfile = State(initialValue: profile)
        _isPresented = isPresented
        _selectedLanguage = State(initialValue: PreferenceStore.shared.primaryLanguage ?? .english)
        originalProfile = profile
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        DesignSystemV2.Colors.background(scheme: colorScheme),
                        DesignSystemV2.Colors.surface(scheme: colorScheme).opacity(0.92)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        headerCard
                        identityCard
                        languageCard
                        relationshipCard
                        notesCard
                        deleteProfileCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 34)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(appLanguage.editProfileTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(appLanguage.cancelLabel) {
                        editableProfile = originalProfile
                        isPresented = false
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(appLanguage.saveLabel) {
                        saveProfile()
                    }
                    .fontWeight(.semibold)
                }

                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(appLanguage.doneLabel) { focusedField = nil }
                }
            }
            .alert(appLanguage.deleteProfileTitle, isPresented: $showDeleteConfirm) {
                Button(appLanguage.deleteLabel, role: .destructive) {
                    viewModel.deleteFanProfile()
                    isPresented = false
                }
                Button(appLanguage.cancelLabel, role: .cancel) { }
            } message: {
                Text(appLanguage.deleteProfileMessage)
            }
            .sheet(isPresented: $showRelationshipPaywall) {
                PaywallView(isDismissible: true)
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(DesignSystemV2.Colors.gradient(.primary))
                        .frame(width: 44, height: 44)

                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(appLanguage.profileSettingsTitle)
                        .font(DesignSystemV2.Typography.font(.title3, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme))

                    Text(appLanguage.profileSettingsSubtitle)
                        .font(DesignSystemV2.Typography.font(.subheadline))
                        .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))
                }

                Spacer()
            }
        }
        .padding(18)
        .background(cardBackground)
        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(appLanguage.personalDetailsSectionTitle, subtitle: appLanguage.personalDetailsSectionSubtitle)

            VStack(spacing: 12) {
                profileField(
                    title: appLanguage.nameTitle,
                    placeholder: appLanguage.namePlaceholder,
                    text: $editableProfile.name,
                    icon: "person.fill",
                    field: .name
                )

                HStack(spacing: 12) {
                    profileField(
                        title: appLanguage.ageTitle,
                        placeholder: appLanguage.ageTitle,
                        text: Binding(
                            get: { editableProfile.age > 0 ? String(editableProfile.age) : "" },
                            set: { editableProfile.age = Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0 }
                        ),
                        icon: "calendar",
                        field: .age,
                        keyboardType: .numberPad
                    )

                    profileField(
                        title: appLanguage.locationTitle,
                        placeholder: appLanguage.locationPlaceholder,
                        text: $editableProfile.location,
                        icon: "location.fill",
                        field: .location
                    )
                }

                profileField(
                    title: appLanguage.jobTitle,
                    placeholder: appLanguage.jobPlaceholder,
                    text: $editableProfile.job,
                    icon: "briefcase.fill",
                    field: .job
                )
            }
        }
        .padding(18)
        .background(cardBackground)
        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
    }

    private var languageCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(appLanguage.preferredLanguageSectionTitle, subtitle: appLanguage.preferredLanguageSectionSubtitle)

            ViewThatFits {
                HStack(spacing: 10) {
                    languageOptions
                }

                VStack(spacing: 10) {
                    languageOptions
                }
            }
        }
        .padding(18)
        .background(cardBackground)
        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
    }

    @ViewBuilder
    private var languageOptions: some View {
        ForEach(AppPrimaryLanguage.allCases) { language in
            Button {
                selectedLanguage = language
            } label: {
                VStack(spacing: 6) {
                    Text(language.nativeLabel)
                        .font(DesignSystemV2.Typography.font(.headline))
                        .foregroundColor(language == selectedLanguage ? .white : DesignSystemV2.Colors.text(scheme: colorScheme))

                    Text(language.displayName)
                        .font(DesignSystemV2.Typography.font(.caption))
                        .foregroundColor(
                            language == selectedLanguage
                                ? .white.opacity(0.82)
                                : DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary)
                        )
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(language == selectedLanguage
                            ? AnyShapeStyle(DesignSystemV2.Colors.gradient(.primary))
                            : AnyShapeStyle(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.82))
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            language == selectedLanguage
                                ? Color.white.opacity(0.18)
                                : Color.black.opacity(colorScheme == .dark ? 0.18 : 0.06),
                            lineWidth: 1
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(appLanguage.notesSectionTitle, subtitle: appLanguage.notesSectionSubtitle)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.82))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.black.opacity(colorScheme == .dark ? 0.18 : 0.05), lineWidth: 1)
                    )

                TextEditor(text: $editableProfile.notes)
                    .font(DesignSystemV2.Typography.font(.body))
                    .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme))
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(minHeight: 200)
                    .focused($focusedField, equals: .notes)

                if editableProfile.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(appLanguage.notesPlaceholder)
                        .font(DesignSystemV2.Typography.font(.body))
                        .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .tertiary))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 18)
                        .allowsHitTesting(false)
                }
            }
        }
        .padding(18)
        .background(cardBackground)
        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
    }

    private var relationshipCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle(appLanguage.relationshipSectionTitle, subtitle: appLanguage.relationshipSectionSubtitle)

            Menu {
                ForEach(FanRelationshipType.allCases) { relationship in
                    Button {
                        handleRelationshipSelection(relationship)
                    } label: {
                        relationshipMenuRow(for: relationship)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Text(appLanguage.relationshipSectionTitle)
                        .font(DesignSystemV2.Typography.font(.headline))
                        .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme))

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.82))
                        .overlay(
                            Capsule()
                                .stroke(Color.black.opacity(colorScheme == .dark ? 0.18 : 0.05), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                Text(appLanguage.relationshipCurrentSelectionLabel)
                    .font(DesignSystemV2.Typography.font(.caption))
                    .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))

                Text(appLanguage.relationshipOptionLabel(editableProfile.relationship))
                    .font(DesignSystemV2.Typography.font(.headline))
                    .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme))

                if editableProfile.relationship.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
                    relationshipLockBadge
                }

                Spacer()
            }
        }
        .padding(18)
        .background(cardBackground)
        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
    }

    private var deleteProfileCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(appLanguage.deleteProfileLabel, subtitle: appLanguage.deleteProfileMessage)

            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 15, weight: .semibold))

                    Text(appLanguage.deleteProfileLabel)
                        .font(DesignSystemV2.Typography.font(.headline))

                    Spacer()
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.red.opacity(0.92), Color(red: 1, green: 0.42, blue: 0.38)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(cardBackground)
        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(DesignSystemV2.Typography.font(.headline, design: .rounded))
                .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme))

            Text(subtitle)
                .font(DesignSystemV2.Typography.font(.footnote))
                .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))
        }
    }

    private var relationshipLockBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 10, weight: .bold))
            Text(appLanguage.premiumLockedLabel)
                .font(DesignSystemV2.Typography.font(.caption2))
                .fontWeight(.semibold)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(DesignSystemV2.Colors.gradient(.primary))
        )
    }

    private func relationshipMenuRow(for relationship: FanRelationshipType) -> some View {
        HStack(spacing: 10) {
            Text(appLanguage.relationshipOptionLabel(relationship))

            if relationship.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
                Spacer()
                Image(systemName: "lock.fill")
            } else if editableProfile.relationship == relationship {
                Spacer()
                Image(systemName: "checkmark")
            }
        }
    }

    private func profileField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        icon: String,
        field: Field,
        keyboardType: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(DesignSystemV2.Typography.font(.caption))
                .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))

            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))
                    .frame(width: 18)

                TextField(placeholder, text: text)
                    .font(DesignSystemV2.Typography.font(.body))
                    .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme))
                    .keyboardType(keyboardType)
                    .focused($focusedField, equals: field)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.82))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.black.opacity(colorScheme == .dark ? 0.18 : 0.05), lineWidth: 1)
                    )
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(DesignSystemV2.Colors.surface(scheme: colorScheme).opacity(colorScheme == .dark ? 0.9 : 0.96))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.65), lineWidth: 1)
            )
    }

    private func handleRelationshipSelection(_ relationship: FanRelationshipType) {
        if relationship.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
            showRelationshipPaywall = true
            return
        }

        editableProfile.relationship = relationship
    }

    private func saveProfile() {
        editableProfile.name = editableProfile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        editableProfile.location = editableProfile.location.trimmingCharacters(in: .whitespacesAndNewlines)
        editableProfile.job = editableProfile.job.trimmingCharacters(in: .whitespacesAndNewlines)
        editableProfile.notes = editableProfile.notes.trimmingCharacters(in: .whitespacesAndNewlines)

        PreferenceStore.shared.primaryLanguage = selectedLanguage
        viewModel.saveFanProfile(editableProfile)
        viewModel.playInitialGreetingIfNeeded(
            fanName: editableProfile.name.isEmpty ? nil : editableProfile.name,
            preferredLanguage: selectedLanguage
        )

        isPresented = false
    }
}

#if DEBUG
struct EditFanProfileView_Previews: PreviewProvider {
    static var previews: some View {
        EditFanProfileView(
            profile: FanProfile(
                name: "Test Fan",
                age: 30,
                location: "Seoul",
                job: "Designer",
                notes: "Likes soft teasing and remembers small details."
            ),
            isPresented: .constant(true)
        )
        .environmentObject(ChatViewModel())
    }
}
#endif
