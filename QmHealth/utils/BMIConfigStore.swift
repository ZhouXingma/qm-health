//
//  BMIConfigStore.swift
//  QmHealth
//
//  BMI 判定标准：按年龄月数 + 性别取阈值。
//  月龄在配置表两点之间时线性插值；18 岁以上统一取 age_months = 216 的阈值。
//

import SwiftUI

final class BMIConfigStore: ObservableObject {
    static let shared = BMIConfigStore()

    /// 成人统一使用的月龄（18 岁）
    static let adultAgeMonths = 216

    /// 后端下发的 BMI 配置；未加载时为空
    @Published private(set) var config: BMIConfigJSON?

    private var hasRequested = false
    private let cacheKey = "BMI_CONFIG_JSON_CACHE"

    private init() {
        if let data = UserDefaults.standard.data(forKey: cacheKey),
           let cached = try? JSONDecoder().decode(BMIConfigJSON.self, from: data) {
            config = cached
        }
    }

    /// 首次使用时拉取配置；失败静默，继续用缓存或空值
    func loadIfNeeded() {
        guard !hasRequested else { return }
        hasRequested = true
        SysConfigApi.getByCodeSubCode(code: "bmi", subCode: "bmi") { [weak self] dto in
            guard let self,
                  let json = dto?.jsonConfig,
                  !json.genderData.isEmpty else { return }
            self.config = json
            if let data = try? JSONEncoder().encode(json) {
                UserDefaults.standard.set(data, forKey: self.cacheKey)
            }
        } errorHandle: { _, _ in }
    }

    // MARK: - 当前用户

    /// 当前用户月龄：超过 18 岁按 216，生日缺失也按成人处理
    var currentUserAgeMonths: Int {
        min(CommUtils.ageMonths(GlobalModel.shared.currentUser?.birthday) ?? Self.adultAgeMonths,
            Self.adultAgeMonths)
    }

    var currentUserGender: Sex {
        CommUtils.getSex(GlobalModel.shared.currentUser?.gender) ?? .male
    }

    // MARK: - 阈值

    func boundsForCurrentUser() -> BMIBounds? {
        bounds(ageMonths: currentUserAgeMonths, gender: currentUserGender)
    }

    func bounds(ageMonths: Int, gender: Sex) -> BMIBounds? {
        guard let series = config?.series(for: gender).sorted(by: { $0.ageMonths < $1.ageMonths }),
              let first = series.first,
              let last = series.last else { return nil }

        let month = min(max(ageMonths, first.ageMonths), last.ageMonths)
        if month == first.ageMonths { return first.bounds }
        if month == last.ageMonths { return last.bounds }

        for index in 1..<series.count where month < series[index].ageMonths {
            let low = series[index - 1]
            let high = series[index]
            let ratio = Double(month - low.ageMonths) / Double(high.ageMonths - low.ageMonths)
            return BMIBounds(
                a: interpolate(low.bounds.a, high.bounds.a, ratio),
                b: nil,
                c: interpolate(low.bounds.c, high.bounds.c, ratio),
                d: interpolate(low.bounds.d, high.bounds.d, ratio)
            )
        }
        return last.bounds
    }

    // MARK: - 判定

    /// 判定规则：BMI < a 偏瘦；a ≤ BMI < c 正常；c ≤ BMI < d 超重；BMI ≥ d 肥胖
    func statusForCurrentUser(bmi: Double) -> (text: String, color: Color)? {
        guard let bounds = boundsForCurrentUser() else { return nil }
        if bmi < bounds.a { return ("偏瘦", .blue) }
        if bmi < bounds.c { return ("正常", .green) }
        if bmi < bounds.d { return ("超重", .orange) }
        return ("肥胖", .red)
    }

    private func interpolate(_ low: Double, _ high: Double, _ ratio: Double) -> Double {
        low + (high - low) * ratio
    }
}
