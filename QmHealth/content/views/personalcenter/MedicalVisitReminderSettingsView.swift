//
//  MedicalVisitReminderSettingsView.swift
//  QmHealth
//
//  就诊提醒设置：总开关。
//

import SwiftUI

struct MedicalVisitReminderSettingsView: View {
    @Environment(\.dismiss) var dismiss

    @State private var enabled = MedicalVisitReminder.shared.isEnabled
    @State private var isRequestingAuth = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.card) {
                    sectionHeader(
                        title: "就诊提醒",
                        subtitle: "状态为「预约中」的就诊记录，到预约时间会弹出提醒"
                    )

                    toggleCard

                    sectionHeader(title: "说明", subtitle: nil)
                    notesCard

                    Spacer(minLength: 20)
                }
                .padding(.bottom, 30)
            }
            .pageBackground()
            .navigationTitle("就诊提醒")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .foregroundStyle(AppColor.primary)
                }
            }
        }
    }

    // MARK: - 总开关

    private var toggleCard: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(AppColor.primary.opacity(0.12))
                    .frame(width: 36, height: 36)

                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColor.primary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("开启就诊提醒")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppColor.textPrimary)

                Text("在预约就诊的时间提醒您")
                    .font(.system(size: 12))
                    .foregroundStyle(AppColor.textSecondary)
            }

            Spacer(minLength: 8)

            if isRequestingAuth {
                ProgressView()
                    .controlSize(.small)
            } else {
                Toggle("", isOn: $enabled)
                    .labelsHidden()
                    .tint(AppColor.primary)
                    .onChange(of: enabled) { _, value in
                        handleToggle(value)
                    }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                .fill(AppColor.content)
        )
        .appShadow(AppShadow.card)
        .padding(.horizontal, AppSpacing.screen)
    }

    // MARK: - 说明

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            noteLine(
                icon: "clock.badge.checkmark",
                text: "到预约就诊时间弹出横幅并响铃，开启专注模式也能收到。"
            )
            noteLine(
                icon: "calendar",
                text: "只提醒「预约中」的就诊记录；标记为「已就诊」后自动取消。"
            )
            noteLine(
                icon: "arrow.clockwise",
                text: "新增、修改或删除就诊记录后，提醒会自动重排。"
            )
            noteLine(
                icon: "speaker.slash.fill",
                text: "手机静音时只弹横幅、不响铃，这是系统对普通通知的限制。"
            )
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                .fill(AppColor.content)
        )
        .appShadow(AppShadow.card)
        .padding(.horizontal, AppSpacing.screen)
    }

    private func noteLine(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(AppColor.textSecondary)
                .frame(width: 16)

            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(AppColor.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 分组标题

    private func sectionHeader(title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.compact) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColor.textPrimary)

            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(AppColor.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppSpacing.screen)
    }

    // MARK: - 开关处理

    /// 打开时先要通知权限；用户拒绝则把开关回退，避免开关与实际能力不一致。
    private func handleToggle(_ value: Bool) {
        guard value else {
            MedicalVisitReminder.shared.isEnabled = false
            MedicalVisitReminder.shared.clearAll()
            return
        }

        isRequestingAuth = true
        MedicalVisitReminder.shared.requestAuthorization { granted in
            isRequestingAuth = false

            guard granted else {
                enabled = false
                MedicalVisitReminder.shared.isEnabled = false
                PopManager.shared.showSimplePop(
                    title: "无法开启就诊提醒",
                    description: "请在系统设置中允许 QmHealth 发送通知"
                )
                return
            }

            MedicalVisitReminder.shared.isEnabled = true
            MedicalVisitReminder.shared.refresh()
        }
    }
}

#Preview {
    MedicalVisitReminderSettingsView()
}
