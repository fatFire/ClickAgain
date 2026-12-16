// [INPUT]: 依赖 SwiftUI、AppKit、App/AppState、Core/StatusTrioModels 与 Core/StatusTrioIconRenderer
// [OUTPUT]: 提供状态栏图标 6 卡片预设画廊与齐整等宽四维度分段微调区 MenuBarIconPickerSection
// [POS]: UI/Components 模块的状态栏图标配置组件，嵌入 SettingsView 的通用标签页 Form 中
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import AppKit
import SwiftUI

// ============================================================================
// 状态栏图标配置分组（6 卡片画廊 + 原生分组等宽分段微调行）
// ============================================================================

struct MenuBarIconPickerSection: View {
    @Bindable var appState: AppState

    private static let segmentedControlWidth: CGFloat = 240

    var body: some View {
        Section {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                ],
                spacing: 8
            ) {
                MenuBarIconOptionCard(
                    title: "默认图标",
                    subtitle: "ClickAgain 经典样式",
                    isSelected: appState.menuBarIconStyle == .classic
                ) {
                    Image(systemName: "dock.arrow.down.rectangle")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: 28, height: 28)
                } onSelect: {
                    withAnimation(.snappy(duration: 0.18)) {
                        appState.menuBarIconStyle = .classic
                    }
                }

                ForEach(StatusTrioPreset.allCases) { preset in
                    let isSelected = appState.menuBarIconStyle == .statusTrio
                        && appState.statusTrioIconOptions == preset.options
                    MenuBarIconOptionCard(
                        title: preset.title,
                        subtitle: preset.subtitle,
                        isSelected: isSelected
                    ) {
                        Image(nsImage: statusTrioPreviewImage(for: preset.options))
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 23, height: 23)
                            .frame(width: 28, height: 28)
                    } onSelect: {
                        withAnimation(.snappy(duration: 0.18)) {
                            appState.applyStatusTrioPreset(preset)
                        }
                    }
                }
            }
            .padding(.vertical, 2)

            if appState.menuBarIconStyle == .statusTrio {
                optionRow("外框形状") {
                    EqualWidthSegmentedControl(
                        options: TrioRingShape.allCases,
                        selection: $appState.statusTrioIconOptions.ringShape,
                        label: \.title
                    )
                    .frame(width: Self.segmentedControlWidth)
                }

                optionRow("中央内容") {
                    EqualWidthSegmentedControl(
                        options: TrioCenterContent.allCases,
                        selection: $appState.statusTrioIconOptions.centerContent,
                        label: \.title
                    )
                    .frame(width: Self.segmentedControlWidth)
                }

                optionRow("底部音量") {
                    EqualWidthSegmentedControl(
                        options: TrioFooterStyle.allCases,
                        selection: $appState.statusTrioIconOptions.footerStyle,
                        label: \.title
                    )
                    .frame(width: Self.segmentedControlWidth)
                }

                optionRow("顶部标识") {
                    EqualWidthSegmentedControl(
                        options: TrioTopMarker.allCases,
                        selection: $appState.statusTrioIconOptions.topMarker,
                        label: \.title
                    )
                    .frame(width: Self.segmentedControlWidth)
                }
            }
        } header: {
            Text("状态栏图标")
        } footer: {
            Text("点击状态栏图标仍打开 ClickAgain 控制面板。多样式图标几何设计致谢开源项目 Status Trio（详见“关于”页）。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func optionRow<Control: View>(
        _ title: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.body)
                .foregroundStyle(.primary)
            Spacer(minLength: 12)
            control()
        }
    }

    private func statusTrioPreviewImage(for options: StatusTrioIconOptions) -> NSImage {
        let snapshot = appState.menuBarIconStyle == .statusTrio
            ? appState.statusTrioSnapshot
            : .preview
        return StatusTrioIconRenderer.renderTemplateImage(
            snapshot: snapshot,
            options: options,
            pointSize: 23,
            scale: 2
        )
    }
}

// ============================================================================
// 等宽齐整分段选择器（解决 macOS NSSegmentedControl 宽度参差不齐问题）
// ============================================================================

private struct EqualWidthSegmentedControl<Option: Identifiable & Equatable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = (option == selection)
                Button {
                    withAnimation(.snappy(duration: 0.16)) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.85))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? Color.accentColor : Color.clear)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }
}

// ============================================================================
// 状态栏图标风格选择卡片
// ============================================================================

private struct MenuBarIconOptionCard<IconContent: View>: View {
    let title: String
    let subtitle: String
    let isSelected: Bool
    @ViewBuilder let iconContent: () -> IconContent
    let onSelect: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 9) {
                iconContent()
                    .background(
                        RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)
                }

                Spacer(minLength: 2)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                            ? Color.accentColor.opacity(0.10)
                            : Color.primary.opacity(isHovering ? 0.055 : 0.03)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor.opacity(0.42) : Color.primary.opacity(0.10),
                        lineWidth: isSelected ? 1.15 : 0.75
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
