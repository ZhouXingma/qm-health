//
//  GrowthEvalConfig.swift
//  QmHealth
//
//  7 岁以下儿童身高/体重评估配置（/public/sys/config/getbycodesubcode）
//  - height_eval：height_percentile_data + height_standard_version
//  - weight_eval：weight_percentile_data + standard_version
//

import Foundation

struct GrowthEvalConfigDTO: Codable {
    var code: String?
    var subCode: String?
    var jsonConfig: GrowthEvalJSON?
}

struct GrowthEvalJSON: Codable {
    var evaluationRules: GrowthEvalRules
    var percentileData: GrowthPercentileData
    var standardMetadata: GrowthStandardMetadata

    enum CodingKeys: String, CodingKey {
        case evaluationRules = "evaluation_rules"
        case heightPercentileData = "height_percentile_data"
        case weightPercentileData = "weight_percentile_data"
        case headCircumferencePercentileData = "head_circumference_percentile_data"
        case bmiPercentileData = "bmi_percentile_data"
        case standardMetadata = "standard_metadata"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        evaluationRules = try container.decode(GrowthEvalRules.self, forKey: .evaluationRules)
        standardMetadata = try container.decode(GrowthStandardMetadata.self, forKey: .standardMetadata)
        if let data = try container.decodeIfPresent(GrowthPercentileData.self, forKey: .heightPercentileData) {
            percentileData = data
        } else if let data = try container.decodeIfPresent(GrowthPercentileData.self, forKey: .weightPercentileData) {
            percentileData = data
        } else if let data = try container.decodeIfPresent(GrowthPercentileData.self, forKey: .headCircumferencePercentileData) {
            percentileData = data
        } else {
            percentileData = try container.decode(GrowthPercentileData.self, forKey: .bmiPercentileData)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(evaluationRules, forKey: .evaluationRules)
        try container.encode(percentileData, forKey: .heightPercentileData)
        try container.encode(standardMetadata, forKey: .standardMetadata)
    }
}

struct GrowthEvalRules: Codable {
    var dynamicGrowthWarning: GrowthWarning?
    var indicators: [GrowthEvalIndicator]
    var methodology: String?
    var ruleDescription: String?

    enum CodingKeys: String, CodingKey {
        case dynamicGrowthWarning = "dynamic_growth_warning"
        case indicators
        case methodology
        case ruleDescription = "rule_description"
    }
}

struct GrowthWarning: Codable {
    var criteria: [String: String]?
    var rule: String?
}

struct GrowthEvalIndicator: Codable {
    var clinicalMeaning: String?
    var grade: String?
    var percentileRange: String?

    enum CodingKeys: String, CodingKey {
        case clinicalMeaning = "clinical_meaning"
        case grade
        case percentileRange = "percentile_range"
    }
}

struct GrowthPercentileData: Codable {
    var femaleGirls: GrowthGenderPercentiles?
    var maleBoys: GrowthGenderPercentiles?

    enum CodingKeys: String, CodingKey {
        case femaleGirls = "female_girls"
        case maleBoys = "male_boys"
    }

    func series(for gender: Sex) -> GrowthGenderPercentiles? {
        gender == .female ? femaleGirls : maleBoys
    }
}

struct GrowthGenderPercentiles: Codable {
    var descriptionText: String?
    var records: [GrowthPercentileRecord]

    enum CodingKeys: String, CodingKey {
        case descriptionText = "description"
        case records = "monthly_records"
    }
}

struct GrowthPercentileRecord: Codable {
    var ageMonths: Int
    var display: String?
    var p3: Double
    var p10: Double
    var p25: Double
    var p50: Double
    var p75: Double
    var p90: Double
    var p97: Double

    enum CodingKeys: String, CodingKey {
        case ageMonths = "age_months"
        case display
        case p3 = "P3"
        case p10 = "P10"
        case p25 = "P25"
        case p50 = "P50"
        case p75 = "P75"
        case p90 = "P90"
        case p97 = "P97"
    }
}

struct GrowthStandardMetadata: Codable {
    var versions: [String]?
    var measurementRule: String?
    var unit: String?

    enum CodingKeys: String, CodingKey {
        case versions
        case heightVersions = "height_standard_version"
        case standardVersions = "standard_version"
        case measurementRule = "measurement_rule"
        case unit
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        versions = try container.decodeIfPresent([String].self, forKey: .versions)
            ?? container.decodeIfPresent([String].self, forKey: .heightVersions)
            ?? container.decodeIfPresent([String].self, forKey: .standardVersions)
        measurementRule = try container.decodeIfPresent(String.self, forKey: .measurementRule)
        unit = try container.decodeIfPresent(String.self, forKey: .unit)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(versions, forKey: .versions)
        try container.encodeIfPresent(measurementRule, forKey: .measurementRule)
        try container.encodeIfPresent(unit, forKey: .unit)
    }
}
