//
//  LumiFur_WidgetControl.swift
//  LumiFur Widget
//
//  Created by Stephan Ritchie on 2/12/25.
//  Copyright © (Richies3D Ltd). All rights reserved.
//
//


import SwiftUI
import WidgetKit

struct LumiFur_WidgetControl: ControlWidget {
    let kind = SharedDataKeys.controlWidgetKind

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: kind) {
            ControlWidgetButton(action: ChangeLumiFurViewIntent()) {
                Label("Show Next Face", systemImage: "theatermasks.fill")
            }
        }
        .displayName("Show Next Face")
        .description("Show the next face on your LumiFur visor.")
    }
}
