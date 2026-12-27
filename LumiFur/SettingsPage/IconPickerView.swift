//
//  IconPickerView.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 12/27/25.
//

import SwiftUI
import OSLog

// MARK: - Model

struct AppIcon: Identifiable, Equatable {
    /// The alternate icon name used in Info.plist (nil = primary icon)
    let iconName: String?
    /// The asset name used for preview
    let assetName: String
    /// A user-friendly label
    let displayName: LocalizedStringResource

    // Use a stable ID instead of a random UUID
    var id: String { iconName ?? "primary" }
}

// MARK: - Available icons

let appIcons: [AppIcon] = [
    AppIcon(iconName: nil,            assetName: "LumFur2026Logo-iOS-Default-1024x1024@1x.png",       displayName: LocalizedStringResource("Default", comment: "The default app icon, or the default boop behaviour.")),
    AppIcon(iconName: "bluegreen",    assetName: "bluegreen",     displayName: LocalizedStringResource("Blue Green", comment: "Name of an app icon.")),
    AppIcon(iconName: "glassrainbow", assetName: "glassrainbow",  displayName: LocalizedStringResource("Glass Rainbow", comment: "Name of an app icon.")),
    AppIcon(iconName: "lilaclight",   assetName: "lilaclight",    displayName: LocalizedStringResource("Lilac Light", comment: "Name of an app icon.")),
    AppIcon(iconName: "monochrome",   assetName: "monochrome",    displayName: LocalizedStringResource("Monochrome", comment: "Name of an app icon.")),
    AppIcon(iconName: "orangebow",    assetName: "orangebow",     displayName: LocalizedStringResource("Orange Bow", comment: "Name of an app icon.")),
    AppIcon(iconName: "pinkbow",      assetName: "pinkbow",       displayName: LocalizedStringResource("Pink Bow", comment: "Name of an app icon.")),
    AppIcon(iconName: "pinkpalette",  assetName: "pinkpalette",   displayName: LocalizedStringResource("Pink Palette", comment: "Name of an app icon.")),
    AppIcon(iconName: "purplebow",    assetName: "purplebow",     displayName: LocalizedStringResource("Purple Bow", comment: "Name of an app icon."))
]

// MARK: - Icon Picker View

struct AppIconPickerView: View {
    @State private var currentIconName: String? = UIApplication.shared.alternateIconName
    @State private var isChangingIcon = false
    @State private var errorMessage: String?

    @State private var availableAlternateIcons: Set<String> = []
    @ScaledMetric private var minimumWidth: CGFloat = 120
    var onIconChanged: ((String?) -> Void)?

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: min(minimumWidth, 240)), spacing: DesignMetrics.spacing)],
                spacing: DesignMetrics.spacing
            ) {
                ForEach(appIcons) { icon in
                    iconButton(for: icon)
                }
            }
            .padding()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("App Icon")
        .onAppear {
            currentIconName = UIApplication.shared.alternateIconName
            availableAlternateIcons = configuredAlternateIconNames()
        }
        .alert("Error changing icon", isPresented: Binding(
            get: { errorMessage != nil },
            set: { _ in errorMessage = nil }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func iconButton(for icon: AppIcon) -> some View {
        let selected = icon.iconName == currentIconName
        let shape = RoundedRectangle(cornerRadius: DesignMetrics.tileRadius, style: .continuous)

        return Button {
            changeIcon(to: icon)
        } label: {
            VStack(spacing: DesignMetrics.spacing) {
                Image(uiImage: UIImage(named: icon.assetName) ?? UIImage(systemName: "app") ?? UIImage())
                    .resizable()
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 100)
                    .clipShape(shape)
                    .overlay(alignment: .topLeading) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(Color.appAccent, Color.white)
                                .font(.headline)
                        }
                    }
                Text(icon.displayName)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(DesignMetrics.spacing)
            .foregroundStyle(selected ? Color.white : .primary)
            .background(selected ? Color.appAccent : Color(uiColor: .secondarySystemGroupedBackground), in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(icon.displayName))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .disabled(isChangingIcon)
    }

    private func configuredAlternateIconNames() -> Set<String> {
        guard let info = Bundle.main.infoDictionary,
              let iconsDict = info["CFBundleIcons"] as? [String: Any],
              let alternates = iconsDict["CFBundleAlternateIcons"] as? [String: Any] else {
            return []
        }
        return Set(alternates.keys)
    }

    private func changeIcon(to icon: AppIcon) {
        // If already selected, do nothing
        guard icon.iconName != currentIconName else { return }

        isChangingIcon = true

        // Validate platform support and configuration before attempting the change
        guard UIApplication.shared.supportsAlternateIcons else {
            self.isChangingIcon = false
            self.errorMessage = String(localized: "This device does not support alternate app icons.")
            return
        }
        if let name = icon.iconName, !availableAlternateIcons.contains(name) {
            isChangingIcon = false
            Logger().error("Missing CFBundleAlternateIcons entry for \(name, privacy: .public) in Info.plist")
            errorMessage = String(localized: "This icon is unavailable.")
            return
        }

        UIApplication.shared.setAlternateIconName(icon.iconName) { error in
            DispatchQueue.main.async {
                self.isChangingIcon = false
                if let error = error {
                    Logger().error("Changing the app icon failed: \(error.localizedDescription)")
                    self.errorMessage = String(localized: "This icon is unavailable.")
                } else {
                    self.currentIconName = icon.iconName
                    self.onIconChanged?(icon.iconName)
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { AppIconPickerView() }
}
#endif
