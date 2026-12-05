//
//  BMIConfig.swift
//  QmHealth
//
//  BMI 判定标准配置（/public/sys/config/getbycodesubcode，code=bmi，subCode=bmi）
//  儿童按年龄月数取阈值，18 岁以上统一取 age_months = 216 的阈值，男女分开。
//

import Foundation

struct SysConfigByCodeSubCodeRequest: Encodable {
    let code: String
    let subCode: String
}

class SysConfigByCodeSubCodeDTO: Codable {
    var pkId: Int?
    var code: String?
    var subCode: String?
    var jsonConfig: BMIConfigJSON?
}

struct BMIConfigJSON: Codable {
    var standardVersions: [String]
    var genderData: [String: [BMIAgeBounds]]
    var judgmentRule: String?
    var unit: String?

    enum CodingKeys: String, CodingKey {
        case standardVersions = "bmi_standard_version"
        case genderData = "gender_data"
        case judgmentRule = "judgment_rule"
        case unit
    }

    func series(for gender: Sex) -> [BMIAgeBounds] {
        genderData[gender == .female ? "female" : "male"] ?? []
    }
}

struct BMIAgeBounds: Codable {
    var ageMonths: Int
    var bounds: BMIBounds

    enum CodingKeys: String, CodingKey {
        case ageMonths = "age_months"
        case bounds
    }
}

struct BMIBounds: Codable {
    /// 消瘦上限
    var a: Double
    /// 中位数（成人无此概念，后端给 -1 或 null）
    var b: Double?
    /// 正常上限（超重起点）
    var c: Double
    /// 肥胖起点
    var d: Double
}
