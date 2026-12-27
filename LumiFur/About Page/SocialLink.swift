import SwiftUI

struct SocialLink: View {
    let name: String
    let imageName: String
    let appURL: URL
    let webURL: URL

    var body: some View {
        Link(destination: UIApplication.shared.canOpenURL(appURL) ? appURL : webURL) {
            label
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    private var label: some View {
        #if targetEnvironment(macCatalyst)
        HStack(spacing: 8) { // As in SettingsLabel.
            icon(size: 20)
            Text(verbatim: name)
        }
        #else
        Label {
            Text(verbatim: name)
        } icon: {
            icon(size: 24)
        }
        #endif
    }

    private func icon(size: CGFloat) -> some View {
        Image(imageName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
