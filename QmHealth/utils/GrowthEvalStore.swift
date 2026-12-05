//
//  GrowthEvalStore.swift
//  QmHealth
//
//  7 岁以下身高/体重百分位评估。
//  与 P3/P25/P50/P75/P97 比较得到 5 个等级；月龄超出接口数据覆盖范围时不评估。
//

import SwiftUI

enum GrowthEvalKind {
    case height
    case weight
    case headCircumference
    case bmi

    var code: String {
        switch self {
        case .height: return "height_eval"
        case .weight: return "weight_eval"
        case .headCircumference: return "head_circumference_eval"
        case .bmi: return "bmi_eval"
        }
    }

    var cacheKey: String {
        switch self {
        case .height: return "HEIGHT_EVAL_CONFIG_CACHE"
        case .weight: return "WEIGHT_EVAL_CONFIG_CACHE"
        case .headCircumference: return "HEAD_CIRCUMFERENCE_EVAL_CONFIG_CACHE"
        case .bmi: return "BMI_EVAL_CONFIG_CACHE"
        }
    }

    var metricName: String {
        switch self {
        case .height: return "身高"
        case .weight: return "体重"
        case .headCircumference: return "头围"
        case .bmi: return "BMI"
        }
    }

    var unit: String {
        switch self {
        case .height, .headCircumference: return "cm"
        case .weight: return "kg"
        case .bmi: return "kg/m²"
        }
    }

    var currentLabel: String {
        switch self {
        case .height: return "当前身高"
        case .weight: return "当前体重"
        case .headCircumference: return "当前头围"
        case .bmi: return "当前 BMI"
        }
    }

    var sheetTitle: String {
        switch self {
        case .height: return "身高评估"
        case .weight: return "体重评估"
        case .headCircumference: return "头围评估"
        case .bmi: return "BMI 评估"
        }
    }
}

enum GrowthGrade: Int, CaseIterable {
    case high = 0
    case upper = 1
    case normal = 2
    case lower = 3
    case low = 4

    var rangeText: String {
        switch self {
        case .high: return "≥ P97"
        case .upper: return "P75 – P97"
        case .normal: return "P25 – P75"
        case .lower: return "P3 – P25"
        case .low: return "< P3"
        }
    }

    func shortText(for kind: GrowthEvalKind) -> String {
        switch kind {
        case .height:
            switch self {
            case .high: return "超高"
            case .upper: return "偏高"
            case .normal: return "中等"
            case .lower: return "偏矮"
            case .low: return "矮小"
            }
        case .weight:
            switch self {
            case .high: return "超重"
            case .upper: return "偏重"
            case .normal: return "中等"
            case .lower: return "偏轻"
            case .low: return "低体重"
            }
        case .headCircumference:
            switch self {
            case .high: return "偏大"
            case .upper: return "稍大"
            case .normal: return "中等"
            case .lower: return "偏小"
            case .low: return "过小"
            }
        case .bmi:
            switch self {
            case .high: return "上等"
            case .upper: return "中上等"
            case .normal: return "中等"
            case .lower: return "中下等"
            case .low: return "下等"
            }
        }
    }

    func color(for kind: GrowthEvalKind) -> Color {
        switch kind {
        case .height:
            switch self {
            case .high: return .orange
            case .upper: return .green
            case .normal: return .green
            case .lower: return .orange
            case .low: return .red
            }
        case .weight:
            switch self {
            case .high: return .red
            case .upper: return .orange
            case .normal: return .green
            case .lower: return .orange
            case .low: return .red
            }
        case .headCircumference:
            switch self {
            case .high: return .orange
            case .upper: return .green
            case .normal: return .green
            case .lower: return .orange
            case .low: return .red
            }
        case .bmi:
            switch self {
            case .high: return .red
            case .upper: return .orange
            case .normal: return .green
            case .lower: return .orange
            case .low: return .red
            }
        }
    }
}

struct GrowthEvaluation {
    let kind: GrowthEvalKind
    let value: Double
    let valueText: String
    let ageMonths: Int
    let ageLabel: String
    let referenceAgeLabel: String
    let genderText: String
    let percentile: GrowthPercentileRecord
    let grade: GrowthGrade
    let gradeText: String
    let percentileRange: String
    let clinicalMeaning: String
    let standardVersion: String?
    let methodology: String?
    let ruleDescription: String?
    let measurementRule: String?
    let dynamicWarning: GrowthWarning?
}

final class GrowthEvalStore: ObservableObject {
    static let height = GrowthEvalStore(kind: .height)
    static let weight = GrowthEvalStore(kind: .weight)
    static let headCircumference = GrowthEvalStore(kind: .headCircumference)
    static let bmi = GrowthEvalStore(kind: .bmi)

    let kind: GrowthEvalKind

    @Published private(set) var config: GrowthEvalJSON?

    private var hasRequested = false

    private init(kind: GrowthEvalKind) {
        self.kind = kind
        if let data = UserDefaults.standard.data(forKey: kind.cacheKey),
           let cached = try? JSONDecoder().decode(GrowthEvalJSON.self, from: data) {
            config = cached
        }
    }

    func loadIfNeeded() {
        guard !hasRequested else { return }
        hasRequested = true
        SysConfigApi.getGrowthEval(code: kind.code) { [weak self] dto in
            guard let self, let json = dto?.jsonConfig else { return }
            let hasData = (json.percentileData.maleBoys?.records.isEmpty == false)
                || (json.percentileData.femaleGirls?.records.isEmpty == false)
            guard hasData else { return }
            self.config = json
            if let data = try? JSONEncoder().encode(json) {
                UserDefaults.standard.set(data, forKey: self.kind.cacheKey)
            }
        } errorHandle: { _, _ in }
    }

    /// 月龄超出接口数据覆盖范围时返回 nil，不做评估
    func evaluate(value: Double, ageMonths: Int, gender: Sex) -> GrowthEvaluation? {
        guard value > 0,
              ageMonths >= 0,
              ageMonths < 84,
              let config,
              let series = config.percentileData.series(for: gender),
              !series.records.isEmpty else { return nil }

        let records = series.records.sorted { $0.ageMonths < $1.ageMonths }
        guard let firstRecord = records.first,
              let lastRecord = records.last,
              ageMonths >= firstRecord.ageMonths,
              ageMonths <= lastRecord.ageMonths else { return nil }

        let percentile = interpolatedRecord(records, month: ageMonths)

        let grade: GrowthGrade
        if value >= percentile.p97 {
            grade = .high
        } else if value >= percentile.p75 {
            grade = .upper
        } else if value >= percentile.p25 {
            grade = .normal
        } else if value >= percentile.p3 {
            grade = .lower
        } else {
            grade = .low
        }

        let indicator = config.evaluationRules.indicators.indices.contains(grade.rawValue)
            ? config.evaluationRules.indicators[grade.rawValue]
            : nil

        return GrowthEvaluation(
            kind: kind,
            value: value,
            valueText: Self.valueText(value),
            ageMonths: ageMonths,
            ageLabel: Self.ageLabel(ageMonths),
            referenceAgeLabel: Self.ageLabel(ageMonths),
            genderText: gender == .female ? "女童" : "男童",
            percentile: percentile,
            grade: grade,
            gradeText: indicator?.grade ?? grade.shortText(for: kind),
            percentileRange: indicator?.percentileRange ?? grade.rangeText,
            clinicalMeaning: indicator?.clinicalMeaning ?? "",
            standardVersion: config.standardMetadata.versions?.first,
            methodology: config.evaluationRules.methodology,
            ruleDescription: config.evaluationRules.ruleDescription,
            measurementRule: config.standardMetadata.measurementRule,
            dynamicWarning: config.evaluationRules.dynamicGrowthWarning
        )
    }

    private func interpolatedRecord(_ records: [GrowthPercentileRecord], month: Int) -> GrowthPercentileRecord {
        guard let first = records.first, let last = records.last else {
            return GrowthPercentileRecord(
                ageMonths: month,
                display: nil,
                p3: 0, p10: 0, p25: 0, p50: 0, p75: 0, p90: 0, p97: 0
            )
        }
        if month <= first.ageMonths { return first }
        if month >= last.ageMonths { return last }

        for index in 1..<records.count {
            let low = records[index - 1]
            let high = records[index]
            if month < high.ageMonths {
                let ratio = Double(month - low.ageMonths) / Double(high.ageMonths - low.ageMonths)
                return GrowthPercentileRecord(
                    ageMonths: month,
                    display: low.display,
                    p3: lerp(low.p3, high.p3, ratio),
                    p10: lerp(low.p10, high.p10, ratio),
                    p25: lerp(low.p25, high.p25, ratio),
                    p50: lerp(low.p50, high.p50, ratio),
                    p75: lerp(low.p75, high.p75, ratio),
                    p90: lerp(low.p90, high.p90, ratio),
                    p97: lerp(low.p97, high.p97, ratio)
                )
            }
        }
        return last
    }

    private func lerp(_ a: Double, _ b: Double, _ ratio: Double) -> Double {
        a + (b - a) * ratio
    }

    static func ageLabel(_ months: Int) -> String {
        if months < 12 { return "\(months)个月" }
        let years = months / 12
        let rest = months % 12
        return rest == 0 ? "\(years)岁" : "\(years)岁\(rest)个月"
    }

    static func valueText(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.001 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }
}
