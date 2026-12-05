//
//  MedicalVisitReminder.swift
//  QmHealth
//  就诊提醒：纯本地通知实现，不依赖服务端推送。
//
//  流程：拉取状态为「预约中」的就诊记录 → 为每个未来的就诊时间排一条
//  .timeSensitive 本地通知，到点弹出横幅并响铃。
//

import Foundation
import UserNotifications

/// 就诊提醒调度器。
///
/// - 开关状态持久化在 UserDefaults（key 与个人中心的 @AppStorage 一致）。
/// - 拉取失败时保留既有调度，不清空，避免网络抖动导致提醒凭空消失。
/// - 通知代理统一由 `MedicineReminder` 注册，前台到达时同样会展示。
final class MedicalVisitReminder {
    static let shared = MedicalVisitReminder()

    private init() {}

    /// 用户开关。
    private static let enabledKey = "medicalVisitReminderEnabled"

    /// 通知标识前缀，重新调度时按前缀批量清理旧通知。
    private static let identifierPrefix = "medical-visit-reminder-"

    /// 待处理本地通知条数上限（系统对单个 App 只保留最早的 64 条）。
    private static let pendingLimit = 60

    /// 单次拉取的预约记录条数。
    private static let pageSize = 100

    private var isRefreshing = false

    var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Self.enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.enabledKey) }
    }

    // MARK: - 权限

    /// 请求通知权限；与用药提醒共用同一套系统授权。
    func requestAuthorization(_ completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                DispatchQueue.main.async { completion(granted) }
            }
    }

    /// 当前是否已获得通知权限（不弹框）。
    func hasAuthorization(_ completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let granted = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
            DispatchQueue.main.async { completion(granted) }
        }
    }

    // MARK: - 对外入口

    /// 全量刷新提醒。开关关闭或未登录时只做清理。
    /// 触发点：App 启动/回到前台、就诊记录增删改后、切换账号后。
    func refresh() {
        guard isEnabled, !TokenUtils.getToken().isEmpty else {
            clearAll()
            return
        }
        guard !isRefreshing else { return }
        isRefreshing = true

        var visits: [MedicalVisitResponse] = []
        var loaded = false
        var didFinish = false

        // 网络层在 401 等分支不会回调任何 handler，除 group 外还需超时兜底，
        // 否则 isRefreshing 会卡在 true，后续刷新全被上面的 guard 拒掉。
        let finish: () -> Void = { [weak self] in
            guard !didFinish else { return }
            didFinish = true

            guard let self else { return }
            self.isRefreshing = false
            // 拉取失败 → 保留既有调度，不动。
            guard loaded else { return }
            self.schedule(visits: visits)
        }

        let group = DispatchGroup()
        group.enter()
        BgResultNetWork<MedicalVisitPageParam, Page<MedicalVisitResponse>>.post(
            apiUrl(MEDICALVISIT_PAGE),
            params: MedicalVisitPageParam(
                startVisitDate: nil,
                endVisitDate: nil,
                status: MedicalVisitStatus.appointment.rawValue,
                pageNumber: 1,
                pageSize: Self.pageSize
            )
        )
        .complicationHand { (page: Page<MedicalVisitResponse>?) in
            visits = page?.datas ?? []
            loaded = true
            group.leave()
        }
        .errorHandle { _, _ in
            group.leave()
        }
        .responseDecodable()

        group.notify(queue: .main, execute: finish)
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: finish)
    }

    /// 清空本模块排入的全部待处理通知。
    func clearAll(_ completion: (() -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests
                .map(\.identifier)
                .filter { $0.hasPrefix(Self.identifierPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
            DispatchQueue.main.async { completion?() }
        }
    }

    // MARK: - 调度

    private func schedule(visits: [MedicalVisitResponse]) {
        let calendar = Calendar.current
        let now = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = DateUtils.DateFormat.ymdhms
        formatter.locale = Locale(identifier: "en_US_POSIX")

        let picked = visits
            .compactMap { visit -> (fireDate: Date, request: UNNotificationRequest)? in
                guard let fireDate = formatter.date(from: visit.visitDate),
                      fireDate > now else { return nil }
                let request = makeRequest(visit: visit, fireDate: fireDate, calendar: calendar)
                return (fireDate, request)
            }
            // 按触发时间排序后只保留最早的一批，避免超出系统的 pending 上限。
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(Self.pendingLimit)

        clearAll {
            let center = UNUserNotificationCenter.current()
            for item in picked {
                center.add(item.request)
            }
        }
    }

    private func makeRequest(
        visit: MedicalVisitResponse,
        fireDate: Date,
        calendar: Calendar
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "就诊提醒"

        let place = [visit.hospital, visit.department]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        content.subtitle = place.isEmpty ? "预约就诊时间到了" : place
        content.body = "\(visit.time) 就诊，医生：\(visit.doctorName)"
        content.sound = .default
        // 时间敏感：可穿透专注模式，静音下仍以横幅呈现。
        content.interruptionLevel = .timeSensitive
        content.threadIdentifier = "medical-visit-\(visit.id)"

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(
                year: calendar.component(.year, from: fireDate),
                month: calendar.component(.month, from: fireDate),
                day: calendar.component(.day, from: fireDate),
                hour: calendar.component(.hour, from: fireDate),
                minute: calendar.component(.minute, from: fireDate)
            ),
            repeats: false
        )

        return UNNotificationRequest(
            identifier: "\(Self.identifierPrefix)\(visit.id)",
            content: content,
            trigger: trigger
        )
    }
}
