import SwiftUI

struct SocialLink: View {
    let name: String
    let imageName: String
    let appURL: URL
    let webURL: URL

    var body: some View {
        Link(destination: UIApplication.shared.canOpenURL(appURL) ? appURL : webURL) {
            Label {
                Text(verbatim: name)
            } icon: {
                Image(imageName)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }
}
