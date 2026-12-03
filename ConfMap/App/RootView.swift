// OiOi ConfMap · root: 4 tabs (地球 / 截稿 / 我的 / 设置), first-launch discipline picker,
// hologram card presented over everything.

import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        ZStack {
            TabView(selection: $model.tab) {
                Tab("地球", systemImage: "globe", value: AppTab.globe) { HomeView() }
                Tab("截稿", systemImage: "hourglass", value: AppTab.deadlines) { DeadlinesView() }
                Tab("我的", systemImage: "bookmark", value: AppTab.mine) { MineView() }
                Tab("设置", systemImage: "gearshape", value: AppTab.settings) { SettingsView() }
            }
            .tint(DesignTokens.Colors.cyan)

            if let c = model.selected {
                HologramOverlay(conference: c) { withAnimation(.smooth(duration: 0.3)) { model.selected = nil } }
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .fullScreenCover(isPresented: $model.showPicker) {
            // pickerDraft keeps the selection when a language switch re-creates the view tree
            DisciplinePickerView(initial: model.pickerDraft ?? model.settings.disciplines) { chosen in
                model.pickerDraft = nil
                model.settings.disciplines = chosen
                model.settings.onboarded = true
                model.showPicker = false
            }
            .environment(model)
            .environment(\.locale, model.locale)
        }
    }
}
