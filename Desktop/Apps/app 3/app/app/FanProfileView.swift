//
//  FanProfileView.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import SwiftUI

struct FanProfileView: View {
    @Binding var profile: FanProfile
    @Binding var isPresented: Bool
    
    @State private var name: String
    @State private var ageString: String
    @State private var location: String
    @State private var job: String
    @State private var relationship: FanRelationshipType
    
    @State private var showAlert = false
    @State private var alertMessage = ""
    @State private var showRelationshipPaywall = false
    @FocusState private var focusedField: Field?
    private var appLanguage: AppPrimaryLanguage { .currentResolved }

    private enum Field {
        case name
        case age
        case location
        case job
    }
    
    init(profile: Binding<FanProfile>, isPresented: Binding<Bool>) {
        self._profile = profile
        self._isPresented = isPresented
        
        // Initialize state variables with existing profile values
        self._name = State(initialValue: profile.wrappedValue.name)
        self._ageString = State(initialValue: profile.wrappedValue.age > 0 ? "\(profile.wrappedValue.age)" : "")
        self._location = State(initialValue: profile.wrappedValue.location)
        self._job = State(initialValue: profile.wrappedValue.job)
        self._relationship = State(initialValue: profile.wrappedValue.relationship)
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Background with gradient
                LinearGradient(
                    gradient: Gradient(colors: [
                        DesignSystemV2.Colors.background(),
                        DesignSystemV2.Colors.surface().opacity(0.95)
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                // Form content
                ScrollView {
                    VStack(spacing: 20) {
                        // Header
                        VStack(spacing: 8) {
                            Text(appLanguage.yourFanProfileTitle)
                                .font(DesignSystemV2.Typography.font(.title3, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(DesignSystemV2.Colors.text())
                            
                            Text(appLanguage.fanProfileSubtitle)
                                .font(DesignSystemV2.Typography.font(.body))
                                .foregroundColor(DesignSystemV2.Colors.text(level: .secondary))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                        .padding(.top, 16)
                        
                        // Profile form
                        VStack(spacing: 16) {
                            // Name field
                            profileField(
                                title: appLanguage.nameTitle,
                                placeholder: appLanguage.namePlaceholder,
                                text: $name,
                                icon: "person.fill",
                                field: .name
                            )
                            
                            // Age field
                            profileField(
                                title: appLanguage.ageTitle,
                                placeholder: appLanguage.agePlaceholder,
                                text: $ageString,
                                icon: "calendar",
                                field: .age,
                                keyboardType: .numberPad
                            )
                            
                            // Location field
                            profileField(
                                title: appLanguage.locationTitle,
                                placeholder: appLanguage.locationPlaceholder,
                                text: $location,
                                icon: "location.fill",
                                field: .location
                            )
                            
                            // Job field
                            profileField(
                                title: appLanguage.jobTitle,
                                placeholder: appLanguage.jobPlaceholder,
                                text: $job,
                                icon: "briefcase.fill",
                                field: .job
                            )

                            relationshipPicker
                        }
                        .padding(.horizontal)
                        
                        Spacer()
                        
                        // Save button
                        Button(action: saveProfile) {
                            Text(appLanguage.saveProfileLabel)
                                .font(DesignSystemV2.Typography.font(.headline))
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [DesignSystemV2.Colors.primary(), DesignSystemV2.Colors.secondary()]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(DesignSystemV2.Dimensions.CornerRadius.md)
                                .standardShadow()
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 16)
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(appLanguage.doneLabel) { focusedField = nil }
                }
            }
            .navigationBarItems(
                trailing: Button(action: {
                    // Only allow dismissal if this is not the first launch
                    if !PreferenceStore.shared.isFirstLaunch {
                        isPresented = false
                    }
                }) {
                    if !PreferenceStore.shared.isFirstLaunch {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(DesignSystemV2.Colors.text(level: .secondary))
                    }
                }
            )
            .alert(isPresented: $showAlert) {
                Alert(
                    title: Text(appLanguage.incompleteProfileTitle),
                    message: Text(alertMessage),
                    dismissButton: .default(Text(appLanguage.okLabel))
                )
            }
            .sheet(isPresented: $showRelationshipPaywall) {
                PaywallView(isDismissible: true)
            }
        }
    }
    
    // Helper for consistent profile field styling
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
                .foregroundColor(DesignSystemV2.Colors.text(level: .secondary))
            
            HStack {
                Image(systemName: icon)
                    .foregroundColor(DesignSystemV2.Colors.text(level: .tertiary))
                    .frame(width: 24)
                
                TextField(placeholder, text: text)
                    .font(DesignSystemV2.Typography.font(.body))
                    .keyboardType(keyboardType)
                    .focused($focusedField, equals: field)
            }
            .padding()
            .background(DesignSystemV2.Colors.surface())
            .cornerRadius(DesignSystemV2.Dimensions.CornerRadius.sm)
            .standardShadow()
            .frame(minHeight: 52)
        }
    }

    private var relationshipPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(appLanguage.relationshipSectionTitle)
                .font(DesignSystemV2.Typography.font(.caption))
                .foregroundColor(DesignSystemV2.Colors.text(level: .secondary))

            Menu {
                ForEach(FanRelationshipType.allCases) { option in
                    Button {
                        if option.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
                            showRelationshipPaywall = true
                            return
                        }

                        relationship = option
                    } label: {
                        HStack {
                            Text(appLanguage.relationshipOptionLabel(option))
                            Spacer()
                            if option.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
                                Image(systemName: "lock.fill")
                            } else if relationship == option {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Text(appLanguage.relationshipSectionTitle)
                        .font(DesignSystemV2.Typography.font(.body))
                        .foregroundColor(DesignSystemV2.Colors.text())

                    Spacer()

                    Text(appLanguage.relationshipOptionLabel(relationship))
                        .font(DesignSystemV2.Typography.font(.subheadline))
                        .foregroundColor(DesignSystemV2.Colors.text(level: .secondary))

                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(DesignSystemV2.Colors.text(level: .tertiary))
                }
                .padding()
                .background(DesignSystemV2.Colors.surface())
                .cornerRadius(DesignSystemV2.Dimensions.CornerRadius.sm)
                .standardShadow()
                .frame(minHeight: 52)
            }
        }
    }
    
    private func saveProfile() {
        // Remove mandatory validation checks for name, location, job
        // guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        // 	alertMessage = "Please enter your name."
        // 	showAlert = true
        // 	return
        // }
        
        // Validate age: Try to parse, default to 0 if invalid or empty
        let age = Int(ageString.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        // We remove the guard that required age > 0
        // guard let age = Int(ageString), age > 0 else {
        // 	alertMessage = "Please enter a valid age."
        // 	showAlert = true
        // 	return
        // }
        
        // Remove mandatory validation for location
        // guard !location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        // 	alertMessage = "Please enter your location."
        // 	showAlert = true
        // 	return
        // }
        
        // Remove mandatory validation for job
        // guard !job.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        // 	alertMessage = "Please enter your job."
        // 	showAlert = true
        // 	return
        // }
        
        // Update the profile with whatever data was entered (trimmed)
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.age = age // Use the parsed age or 0
        profile.location = location.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.job = job.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.relationship = relationship
        
        // Save the profile
        PreferenceStore.shared.saveFanProfile(profile)
        
        // Always mark app as launched when save is tapped (even if profile is empty)
        PreferenceStore.shared.markAppAsLaunched()
        
        // Dismiss the view
        isPresented = false
    }
}

struct FanProfileView_Previews: PreviewProvider {
    static var previews: some View {
        FanProfileView(
            profile: .constant(FanProfile.empty),
            isPresented: .constant(true)
        )
    }
} 
