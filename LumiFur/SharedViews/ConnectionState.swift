//
//  ConnectionState.swift
//  LumiFur
//
//  Created by Stephan Ritchie on 7/3/25.
//

import SwiftUI

struct ConnectionFeedbackView: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Label {
                Text(verbatim: message)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                ConnectionStatusSymbol(state: .failed)
            }

            Spacer(minLength: 8)

            Button(action: onDismiss) {
                Label("Dismiss", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityHint("Removes this message")
        }
        .font(.callout)
    }
}
