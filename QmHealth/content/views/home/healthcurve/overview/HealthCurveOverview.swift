import SwiftUI
import Foundation

struct HealthCurveOverview: View {
    // BMI 判定标准（按月龄 + 性别）
    @ObservedObject private var bmiConfig = BMIConfigStore.shared
    // 7 岁以下身高/体重评估
    @ObservedObject private var heightEvalStore = GrowthEvalStore.height
    @ObservedObject private var weightEvalStore = GrowthEvalStore.weight
    @ObservedObject private var headEvalStore = GrowthEvalStore.headCircumference
    @ObservedObject private var bmiEvalStore = GrowthEvalStore.bmi

    // MARK: - 数据
    @State private var heightCm: String = ""
    @State private var heightDate: Date? = nil

    @State private var weightKg: String = ""
    @State private var weightDate: Date? = nil

    @State private var waistCm: String = ""
    @State private var waistDate: Date? = nil

    @State private var hipCm: String = ""
    @State private var hipDate: Date? = nil

    @State private var headCm: String = ""
    @State private var headDate: Date? = nil

    @State private var chestCm: String = ""
    @State private var chestDate: Date? = nil

    @State private var thighCm: String = ""
    @State private var thighDate: Date? = nil

    @State private var calfCm: String = ""
    @State private var calfDate: Date? = nil

    @State private var bodyFatRate: String = ""
    @State private var bodyFatDate: Date? = nil

    // BMI数值
    @State private var bmi: Double? = nil
    @State private var whr: Double? = nil

    // 当前弹出的页面（同一个 sheet，挂在页面根容器上）
    @State private var sheetContent: SheetContent = .bmiInfo
    @State private var showSheet = false

    private enum SheetContent {
        case bmiInfo
        case whrInfo
        case heightEval
        case weightEval
        case headCircumferenceEval
        case bmiEval
        case indicator(code: String, value: String)
    }

    private let metricColumns = Array(
        repeating: GridItem(.flexible(), spacing: 14, alignment: .leading),
        count: 3
    )

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd"
        return f
    }()

    private static let shortDateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    // MARK: - 计算属性
    // BMI状态
    private var bmiStatus: (text: String, color: Color)? {
        guard let bmiValue = bmi else { return nil }
        return bmiConfig.statusForCurrentUser(bmi: bmiValue)
    }
    // 当前用户的 BMI 阈值
    private var bmiBounds: BMIBounds? {
        bmiConfig.boundsForCurrentUser()
    }
    // 仪表显示范围（随阈值浮动）
    private var bmiAxis: (min: Double, max: Double) {
        let bounds = bmiBoundsForDisplay
        let minV = max(5, (bounds.a - 4).rounded(.down))
        let maxV = max(minV + 10, (bounds.d + 5).rounded(.up))
        return (minV, maxV)
    }
    // 配置未加载时按成人标准展示
    private var bmiBoundsForDisplay: BMIBounds {
        bmiBounds ?? BMIBounds(a: 18.5, b: nil, c: 24, d: 28)
    }
    private var bmiText: String {
        bmi.map { String(format: "%.1f", $0) } ?? "--"
    }
    private var bmiRangeText: String {
        let bounds = bmiBoundsForDisplay
        return "参考范围 \(formatBMI(bounds.a)) – \(formatBMI(bounds.c))"
    }
    private func formatBMI(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
    // 腰臀比状态
    private var whrStatus: (text: String, color: Color)? {
        guard let whrValue = whr else { return nil }
        return whrStatusAndColor(whrValue: whrValue)
    }
    private var whrText: String {
        whr.map { String(format: "%.2f", $0) } ?? "--"
    }
    private var whrBasedDate: Date? {
        [waistDate, hipDate].compactMap { $0 }.max()
    }
    // 7 岁以下身高评估
    private var heightEvaluation: GrowthEvaluation? {
        guard let height = Double(heightCm), height > 0 else { return nil }
        let ageMonths = bmiConfig.currentUserAgeMonths
        guard ageMonths < 84 else { return nil }
        return heightEvalStore.evaluate(
            value: height,
            ageMonths: ageMonths,
            gender: bmiConfig.currentUserGender
        )
    }
    // 7 岁以下体重评估
    private var weightEvaluation: GrowthEvaluation? {
        guard let weight = Double(weightKg), weight > 0 else { return nil }
        let ageMonths = bmiConfig.currentUserAgeMonths
        guard ageMonths < 84 else { return nil }
        return weightEvalStore.evaluate(
            value: weight,
            ageMonths: ageMonths,
            gender: bmiConfig.currentUserGender
        )
    }
    // 3 岁以下头围评估
    private var headEvaluation: GrowthEvaluation? {
        guard let head = Double(headCm), head > 0 else { return nil }
        let ageMonths = bmiConfig.currentUserAgeMonths
        guard ageMonths < 84 else { return nil }
        return headEvalStore.evaluate(
            value: head,
            ageMonths: ageMonths,
            gender: bmiConfig.currentUserGender
        )
    }
    // 7 岁以下 BMI 百分位评估（BMI 可计算且月龄在数据范围内）
    private var bmiEvaluation: GrowthEvaluation? {
        guard let bmi else { return nil }
        let ageMonths = bmiConfig.currentUserAgeMonths
        guard ageMonths < 84 else { return nil }
        return bmiEvalStore.evaluate(
            value: bmi,
            ageMonths: ageMonths,
            gender: bmiConfig.currentUserGender
        )
    }

    // 身体数据
    private var coreMetrics: [BodyMetric] {
        [
            BodyMetric(code: "height", name: "身高", unit: "cm", value: heightCm, measureTime: heightDate),
            BodyMetric(code: "weight", name: "体重", unit: "kg", value: weightKg, measureTime: weightDate),
            BodyMetric(code: "body_fat_rate", name: "体脂率", unit: "%", value: bodyFatRate, measureTime: bodyFatDate)
        ]
    }
    private var girthMetrics: [BodyMetric] {
        [
            BodyMetric(code: "waist", name: "腰围", unit: "cm", value: waistCm, measureTime: waistDate),
            BodyMetric(code: "hip", name: "臀围", unit: "cm", value: hipCm, measureTime: hipDate),
            BodyMetric(code: "chest_circumference", name: "胸围", unit: "cm", value: chestCm, measureTime: chestDate),
            BodyMetric(code: "head_circumference", name: "头围", unit: "cm", value: headCm, measureTime: headDate),
            BodyMetric(code: "thigh_circumference", name: "大腿围", unit: "cm", value: thighCm, measureTime: thighDate),
            BodyMetric(code: "calf_circumference", name: "小腿围", unit: "cm", value: calfCm, measureTime: calfDate)
        ]
    }
    private var latestMeasureDate: Date? {
        (coreMetrics + girthMetrics).compactMap { $0.measureTime }.max()
    }

    // MARK: - UI
    var body: some View {
        ZStack {
            Color("background").ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    bmiHero()

                    sectionHeader()
                    VStack(spacing: 12) {
                        groupCard(title: "核心") {
                            metricGrid(coreMetrics)
                        }
                        groupCard(title: "围度") {
                            metricGrid(girthMetrics)
                        }
                        whrCard()
                    }

                    tipsSection()
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .refreshable {
                initData()
            }
        }
        .sheet(isPresented: $showSheet) {
            switch sheetContent {
            case .bmiInfo:
                bmiInfoSheet
            case .whrInfo:
                whrInfoSheet
            case .heightEval:
                growthEvalSheet(heightEvaluation)
            case .weightEval:
                growthEvalSheet(weightEvaluation)
            case .headCircumferenceEval:
                growthEvalSheet(headEvaluation)
            case .bmiEval:
                growthEvalSheet(bmiEvaluation)
            case .indicator(let code, let value):
                HealthIndicatorDetail(code: .constant(code), lastedValue: .constant(value))
            }
        }
        .onAppear() {
            initData()
        }
    }

    // MARK: - BMI 仪表
    private func bmiHero() -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("体重指数 BMI")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color("text_secondary"))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)

            BMIGaugeView(
                bmi: bmi,
                bounds: bmiBoundsForDisplay,
                axisMin: bmiAxis.min,
                axisMax: bmiAxis.max,
                markerColor: bmiStatus?.color ?? Color("text_secondary")
            )
            .frame(width: 320, height: 202)
            .overlay(alignment: .top) {
                VStack(spacing: 2) {
                    Text(bmiText)
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color("text_primary"))
                    Text("kg/m²")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color("text_secondary").opacity(0.7))
                }
                .padding(.top, 84)
            }
            .background(
                RadialGradient(
                    colors: [Color.theme(.primary).opacity(0.14), Color.clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: 170
                )
                .frame(width: 360, height: 260)
                .blur(radius: 6)
                .allowsHitTesting(false)
            )
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Button {
                    sheetContent = .bmiInfo
                    showSheet = true
                } label: {
                    Chip(
                        text: bmiStatus?.text ?? "--",
                        color: bmiStatus?.color ?? Color("text_secondary")
                    )
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("BMI 说明")

                Text(bmiRangeText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color("text_secondary").opacity(0.75))
                    .monospacedDigit()

                if let evaluation = bmiEvaluation {
                    let color = evaluation.grade.color(for: .bmi)
                    let text = evaluation.grade.shortText(for: .bmi)
                    Button {
                        sheetContent = .bmiEval
                        showSheet = true
                    } label: {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(color)
                                .frame(width: 5, height: 5)
                            Text(text)
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundStyle(color)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(color.opacity(0.12), in: Capsule())
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("BMI 百分位评估：\(text)，查看详情")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
        }
    }

    // MARK: - 分组标题
    private func sectionHeader() -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("身体数据")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))
            Spacer()
            Text(sectionHeaderMeta)
                .font(.system(size: 10.5))
                .foregroundStyle(Color("text_secondary").opacity(0.7))
        }
        .padding(.top, 24)
        .padding(.bottom, 12)
    }
    private var sectionHeaderMeta: String {
        let count = coreMetrics.count + girthMetrics.count
        guard let latest = latestMeasureDate else { return "\(count) 项" }
        return "\(count) 项 · 最近更新 \(Self.shortDateFormatter.string(from: latest))"
    }

    // MARK: - 卡片
    private func groupCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color("text_secondary"))
            content()
        }
        .modifier(HealthCurveCardModifier())
    }

    private func metricGrid(_ metrics: [BodyMetric]) -> some View {
        LazyVGrid(columns: metricColumns, alignment: .leading, spacing: 18) {
            ForEach(metrics) { metric in
                switch metric.code {
                case "height":
                    metricWithBadgeCell(metric, evaluation: heightEvaluation) {
                        sheetContent = .heightEval
                        showSheet = true
                    }
                case "weight":
                    metricWithBadgeCell(metric, evaluation: weightEvaluation) {
                        sheetContent = .weightEval
                        showSheet = true
                    }
                case "head_circumference":
                    metricWithBadgeCell(metric, evaluation: headEvaluation) {
                        sheetContent = .headCircumferenceEval
                        showSheet = true
                    }
                default:
                    Button {
                        openDetail(metric)
                    } label: {
                        metricCell(metric)
                    }
                    .buttonStyle(MetricPressButtonStyle())
                    .accessibilityLabel("\(metric.name) \(displayValue(metric.value)) \(metric.unit)，查看详情")
                }
            }
        }
    }

    private func metricCell(_ metric: BodyMetric) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            metricName(metric)
            metricValueContent(metric)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func metricWithBadgeCell(
        _ metric: BodyMetric,
        evaluation: GrowthEvaluation?,
        badgeAction: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                metricName(metric)
                if let evaluation {
                    let color = evaluation.grade.color(for: evaluation.kind)
                    let text = evaluation.grade.shortText(for: evaluation.kind)
                    Button(action: badgeAction) {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(color)
                                .frame(width: 5, height: 5)
                            Text(text)
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundStyle(color)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(color.opacity(0.12), in: Capsule())
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(evaluation.kind.metricName)评估：\(text)，查看详情")
                }
                Spacer(minLength: 0)
            }

            Button {
                openDetail(metric)
            } label: {
                metricValueContent(metric)
            }
            .buttonStyle(MetricPressButtonStyle())
            .accessibilityLabel("\(metric.name) \(displayValue(metric.value)) \(metric.unit)，查看详情")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metricName(_ metric: BodyMetric) -> some View {
        Text(metric.name)
            .font(.system(size: 11.5))
            .foregroundStyle(Color("text_secondary"))
            .frame(height: 18, alignment: .leading)
    }

    private func metricValueContent(_ metric: BodyMetric) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(displayValue(metric.value))
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color("text_primary"))
                Text(metric.unit)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color("text_secondary").opacity(0.55))
            }
            .padding(.top, 5)
            Text(metric.measureTime.map { Self.shortDateTimeFormatter.string(from: $0) } ?? "--")
                .font(.system(size: 10.5))
                .foregroundStyle(Color("text_secondary").opacity(0.7))
                .monospacedDigit()
                .padding(.top, 5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func displayValue(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "--" : trimmed
    }

    private func openDetail(_ metric: BodyMetric) {
        sheetContent = .indicator(code: metric.code, value: metric.value)
        showSheet = true
    }

    // MARK: - 腰臀比模块
    private func whrCard() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("腰臀比 WHR")
                    .font(.system(size: 12))
                    .foregroundStyle(Color("text_secondary"))
                Chip(
                    text: whrStatus?.text ?? "--",
                    color: whrStatus?.color ?? Color("text_secondary")
                )
                Spacer()
                HStack(spacing: 3) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 12))
                    Text("说明")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Color.theme(.primary))
                .frame(width: 60, height: 36, alignment: .trailing)
                .contentShape(Rectangle())
                .highPriorityGesture(TapGesture().onEnded {
                    sheetContent = .whrInfo
                    showSheet = true
                })
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("腰臀比说明")
            }

            HStack(spacing: 16) {
                Text(whrText)
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color("text_primary"))

                GeometryReader { proxy in
                    let width = proxy.size.width
                    ZStack(alignment: .leading) {
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(Color.green.opacity(0.8))
                                .frame(width: width * 0.9, height: 10)
                            Rectangle()
                                .fill(Color.orange.opacity(0.85))
                                .frame(width: width * 0.1, height: 10)
                        }
                        .mask(Capsule())

                        if let whrValue = whr, let whrStatusInfo = whrStatus {
                            let x = CGFloat(min(max(whrValue, 0), 1)) * width
                            Circle()
                                .fill(Color.white)
                                .overlay(Circle().stroke(whrStatusInfo.color, lineWidth: 3))
                                .frame(width: 16, height: 16)
                                .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
                                .offset(x: max(0, min(x - 8, width - 16)))
                        }
                    }
                    .frame(height: 16)
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 20)
            }

            Text("基于最新腰围 / 臀围 · \(whrBasedDate.map { Self.shortDateTimeFormatter.string(from: $0) } ?? "--")")
                .font(.system(size: 10.5))
                .foregroundStyle(Color("text_secondary").opacity(0.7))
                .monospacedDigit()
        }
        .modifier(HealthCurveCardModifier())
    }

    // MARK: - 健康提示
    private func tipsSection() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("健康提示")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))
                .padding(.bottom, 2)
            VStack(alignment: .leading, spacing: 8) {
                bullet("BMI 为快速筛查指标，建议结合体脂率、腰围、血压等综合评估。")
                bullet("腰围与腰臀比可反映内脏脂肪分布，固定时间、同方法测量便于对比。")
                bullet("腰臀比 > 0.90 风险增高。")
            }
            .font(.system(size: 12))
            .foregroundStyle(Color("text_secondary"))
            .lineSpacing(2)
        }
        .padding(.top, 16)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(Color("text_secondary"))
                .frame(width: 4, height: 4)
                .padding(.top, 7)
            Text(text)
        }
    }

    // MARK: - 说明弹窗内容
    private var bmiInfoSheet: some View {
        InfoSheetContainer(title: "BMI 说明") {
            VStack(alignment: .leading, spacing: 18) {
                bmiSummaryCard
                bmiRangeSection
                if let versions = bmiConfig.config?.standardVersions, !versions.isEmpty {
                    bmiStandardsSection(versions)
                }
                bmiNoteSection
            }
            .padding(.bottom, 10)
        }
    }

    private var bmiSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("当前 BMI")
                        .font(.system(size: 12))
                        .foregroundStyle(Color("text_secondary"))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(bmiText)
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color("text_primary"))
                        Text("kg/m²")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color("text_secondary").opacity(0.7))
                    }
                }
                Spacer()
                Chip(
                    text: bmiStatus?.text ?? "--",
                    color: bmiStatus?.color ?? Color("text_secondary")
                )
                .font(.system(size: 12, weight: .semibold))
            }

            BMIBandView(
                bmi: bmi,
                bounds: bmiBoundsForDisplay,
                axisMin: bmiAxis.min,
                axisMax: bmiAxis.max,
                markerColor: bmiStatus?.color ?? Color("text_secondary")
            )
            .frame(height: 16)

            Text("参考范围 \(formatBMI(bmiBoundsForDisplay.a)) – \(formatBMI(bmiBoundsForDisplay.c))")
                .font(.system(size: 11.5))
                .foregroundStyle(Color("text_secondary").opacity(0.75))
                .monospacedDigit()

            Text("BMI = 体重(kg) ÷ 身高(m)²")
                .font(.system(size: 11.5))
                .foregroundStyle(Color("text_secondary").opacity(0.65))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color("content_bg"))
        )
    }

    private var bmiRangeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("判定区间")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(spacing: 4) {
                bmiRangeRow(color: .blue, title: "偏瘦", range: "< \(formatBMI(bmiBoundsForDisplay.a))")
                bmiRangeRow(
                    color: .green,
                    title: "正常",
                    range: "\(formatBMI(bmiBoundsForDisplay.a)) – \(formatBMI(bmiBoundsForDisplay.c))"
                )
                bmiRangeRow(
                    color: .orange,
                    title: "超重",
                    range: "\(formatBMI(bmiBoundsForDisplay.c)) – \(formatBMI(bmiBoundsForDisplay.d))"
                )
                bmiRangeRow(color: .red, title: "肥胖", range: "≥ \(formatBMI(bmiBoundsForDisplay.d))")
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )
        }
    }

    private func bmiRangeRow(color: Color, title: String, range: String) -> some View {
        let isCurrent = bmiStatus?.text == title
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 4, height: 24)

            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isCurrent ? color : Color("text_primary"))

            Spacer()

            Text(range)
                .font(.system(size: 12))
                .foregroundStyle(Color("text_secondary"))
                .monospacedDigit()

            if isCurrent {
                Text("当前")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(color.opacity(0.12), in: Capsule())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isCurrent ? color.opacity(0.08) : Color.clear)
        )
    }

    private func bmiStandardsSection(_ versions: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("判定依据")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(alignment: .leading, spacing: 14) {
                ForEach(versions, id: \.self) { version in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.theme(.primary))
                            .padding(.top, 1)
                        Text(version)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color("text_secondary"))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )
        }
    }

    private var bmiNoteSection: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color.theme(.primary))
            VStack(alignment: .leading, spacing: 6) {
                Text("成人按上表判定；儿童与青少年按年龄、性别取对应阈值。")
                Text("BMI 仅用于快速筛查，无法区分肌肉与脂肪含量，建议结合体脂率、腰围、血压、血脂综合评估。")
            }
            .font(.system(size: 12))
            .foregroundStyle(Color("text_secondary"))
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.theme(.primary).opacity(0.07))
        )
    }

    // MARK: - 身高/体重评估弹层
    @ViewBuilder
    private func growthEvalSheet(_ evaluation: GrowthEvaluation?) -> some View {
        if let evaluation {
            InfoSheetContainer(title: evaluation.kind.sheetTitle) {
                VStack(alignment: .leading, spacing: 18) {
                    growthSummaryCard(evaluation)
                    growthReferenceCard(evaluation)
                    growthGradeSection(evaluation)
                    growthBasisSection(evaluation)
                    if let warning = evaluation.dynamicWarning {
                        growthWarningSection(warning)
                    }
                }
                .padding(.bottom, 10)
            }
        } else {
            InfoSheetContainer(title: "评估") {
                Text("暂无可用的评估数据")
                    .font(.system(size: 13))
                    .foregroundStyle(Color("text_secondary"))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func growthSummaryCard(_ evaluation: GrowthEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(evaluation.kind.currentLabel)
                        .font(.system(size: 12))
                        .foregroundStyle(Color("text_secondary"))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(evaluation.valueText)
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color("text_primary"))
                        Text(evaluation.kind.unit)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color("text_secondary").opacity(0.7))
                    }
                }
                Spacer()
                Chip(
                    text: evaluation.grade.shortText(for: evaluation.kind),
                    color: evaluation.grade.color(for: evaluation.kind)
                )
                .font(.system(size: 12, weight: .semibold))
            }
            Text("\(evaluation.ageLabel) · \(evaluation.genderText)")
                .font(.system(size: 11.5))
                .foregroundStyle(Color("text_secondary").opacity(0.75))
            Text(evaluation.percentileRange)
                .font(.system(size: 11.5))
                .foregroundStyle(Color("text_secondary").opacity(0.65))
                .monospacedDigit()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color("content_bg"))
        )
    }

    private func growthReferenceCard(_ evaluation: GrowthEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("本年龄参考值（\(evaluation.referenceAgeLabel)）")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(spacing: 10) {
                growthPercentileRow("P3", evaluation.percentile.p3, unit: evaluation.kind.unit)
                growthPercentileRow("P25", evaluation.percentile.p25, unit: evaluation.kind.unit)
                growthPercentileRow("P50", evaluation.percentile.p50, unit: evaluation.kind.unit)
                growthPercentileRow("P75", evaluation.percentile.p75, unit: evaluation.kind.unit)
                growthPercentileRow("P97", evaluation.percentile.p97, unit: evaluation.kind.unit)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )
        }
    }

    private func growthPercentileRow(_ label: String, _ value: Double, unit: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Color("text_secondary"))
            Spacer()
            Text(String(format: "%.1f", value))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color("text_primary"))
            Text(unit)
                .font(.system(size: 10.5))
                .foregroundStyle(Color("text_secondary").opacity(0.6))
        }
    }

    private func growthGradeSection(_ evaluation: GrowthEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("评估等级")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(spacing: 4) {
                ForEach(GrowthGrade.allCases, id: \.rawValue) { grade in
                    growthGradeRow(grade, kind: evaluation.kind, current: evaluation.grade)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(evaluation.grade.color(for: evaluation.kind))
                VStack(alignment: .leading, spacing: 4) {
                    Text(evaluation.gradeText)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(evaluation.grade.color(for: evaluation.kind))
                    if !evaluation.clinicalMeaning.isEmpty {
                        Text(evaluation.clinicalMeaning)
                            .font(.system(size: 12))
                            .foregroundStyle(Color("text_secondary"))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(evaluation.grade.color(for: evaluation.kind).opacity(0.07))
            )
        }
    }

    private func growthGradeRow(_ grade: GrowthGrade, kind: GrowthEvalKind, current: GrowthGrade) -> some View {
        let isCurrent = grade.rawValue == current.rawValue
        let color = grade.color(for: kind)
        let text = grade.shortText(for: kind)
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 4, height: 24)

            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isCurrent ? color : Color("text_primary"))

            Spacer()

            Text(grade.rangeText)
                .font(.system(size: 12))
                .foregroundStyle(Color("text_secondary"))
                .monospacedDigit()

            if isCurrent {
                Text("当前")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(color.opacity(0.12), in: Capsule())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isCurrent ? color.opacity(0.08) : Color.clear)
        )
    }

    private func growthBasisSection(_ evaluation: GrowthEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("判定依据")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(alignment: .leading, spacing: 12) {
                if let methodology = evaluation.methodology {
                    growthBasisRow(title: "方法", text: methodology)
                }
                if let rule = evaluation.ruleDescription {
                    growthBasisRow(title: "说明", text: rule)
                }
                if let standard = evaluation.standardVersion {
                    growthBasisRow(title: "标准", text: standard)
                }
                if let measurement = evaluation.measurementRule {
                    growthBasisRow(title: "测量", text: measurement)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )
        }
    }

    private func growthBasisRow(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.theme(.primary))
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Color("text_secondary"))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func growthWarningSection(_ warning: GrowthWarning) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("生长速度提示")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(alignment: .leading, spacing: 10) {
                if let rule = warning.rule, !rule.isEmpty {
                    Text(rule)
                        .font(.system(size: 12))
                        .foregroundStyle(Color("text_secondary"))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let criteria = warning.criteria, !criteria.isEmpty {
                    ForEach(criteria.sorted(by: { $0.key < $1.key }), id: \.key) { item in
                        HStack {
                            Text(heightWarningLabel(item.key))
                                .font(.system(size: 12))
                                .foregroundStyle(Color("text_secondary"))
                            Spacer()
                            Text(item.value)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color("text_primary"))
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.theme(.primary).opacity(0.07))
            )
        }
    }

    private func heightWarningLabel(_ key: String) -> String {
        switch key {
        case "0_to_1_year": return "0–1 岁"
        case "1_to_3_years": return "1–3 岁"
        case "3_years_to_pre_puberty": return "3 岁至青春期前"
        default: return key
        }
    }

    private var whrInfoSheet: some View {
        InfoSheetContainer(title: "腰臀比（WHR）说明") {
            VStack(alignment: .leading, spacing: 18) {
                whrSummaryCard
                whrRangeSection
                whrCalcSection
                whrNoteSection
            }
            .padding(.bottom, 10)
        }
    }

    private var whrSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("当前腰臀比")
                        .font(.system(size: 12))
                        .foregroundStyle(Color("text_secondary"))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(whrText)
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color("text_primary"))
                        Text("WHR")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color("text_secondary").opacity(0.7))
                    }
                }
                Spacer()
                Chip(
                    text: whrStatus?.text ?? "--",
                    color: whrStatus?.color ?? Color("text_secondary")
                )
                .font(.system(size: 12, weight: .semibold))
            }

            whrBandView
                .frame(height: 16)

            HStack {
                Text("0.60")
                Spacer()
                Text("1.00")
            }
            .font(.system(size: 10))
            .foregroundStyle(Color("text_secondary").opacity(0.55))
            .monospacedDigit()

            Text("基于最新腰围 / 臀围 · \(whrBasedDate.map { Self.shortDateTimeFormatter.string(from: $0) } ?? "--")")
                .font(.system(size: 11.5))
                .foregroundStyle(Color("text_secondary").opacity(0.75))
                .monospacedDigit()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color("content_bg"))
        )
    }

    // 0.60 – 1.00 的评估带，0.90 为正常 / 偏高分界
    private var whrBandView: some View {
        let axisLower = 0.60
        let axisUpper = 1.00
        let split = CGFloat((0.90 - axisLower) / (axisUpper - axisLower))
        return GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.green.opacity(0.8))
                        .frame(width: width * split, height: 10)
                    Rectangle()
                        .fill(Color.orange.opacity(0.85))
                        .frame(width: width * (1 - split), height: 10)
                }
                .mask(Capsule())

                if let whrValue = whr, whrValue > 0 {
                    let ratio = CGFloat(min(max((whrValue - axisLower), 0), axisUpper - axisLower) / (axisUpper - axisLower))
                    let x = ratio * width
                    Circle()
                        .fill(Color.white)
                        .overlay(
                            Circle().stroke(whrStatus?.color ?? Color("text_secondary"), lineWidth: 3)
                        )
                        .frame(width: 16, height: 16)
                        .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
                        .offset(x: max(0, min(x - 8, width - 16)))
                }
            }
            .frame(height: 16)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 20)
    }

    private var whrRangeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("判定区间")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(spacing: 4) {
                whrRangeRow(color: .green, title: "正常", range: "≤ 0.90")
                whrRangeRow(color: .orange, title: "偏高", range: "> 0.90")
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )
        }
    }

    private func whrRangeRow(color: Color, title: String, range: String) -> some View {
        let isCurrent = whrStatus?.text == title
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 4, height: 24)

            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isCurrent ? color : Color("text_primary"))

            Spacer()

            Text(range)
                .font(.system(size: 12))
                .foregroundStyle(Color("text_secondary"))
                .monospacedDigit()

            if isCurrent {
                Text("当前")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(color.opacity(0.12), in: Capsule())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isCurrent ? color.opacity(0.08) : Color.clear)
        )
    }

    private var whrCalcSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("计算方法")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("text_primary"))

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "function")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.theme(.primary))
                    Text("WHR = 腰围 ÷ 臀围")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color("text_primary"))
                        .monospacedDigit()
                }

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "ruler")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.theme(.primary))
                        .padding(.top, 1)
                    Text("示例：腰围 82cm、臀围 95cm，则 WHR = 82 ÷ 95 ≈ 0.86")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color("text_secondary"))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color("content_bg"))
            )
        }
    }

    private var whrNoteSection: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color.theme(.primary))
            VStack(alignment: .leading, spacing: 6) {
                Text("WHR 反映脂肪分布与腹型肥胖风险，数值越高，腹部脂肪堆积越明显。")
                Text("测量时松紧适中，建议在同一时间段复测，便于前后对比。")
            }
            .font(.system(size: 12))
            .foregroundStyle(Color("text_secondary"))
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.theme(.primary).opacity(0.07))
        )
    }

    // 通用信息弹窗容器
    fileprivate struct InfoSheetContainer<Content: View>: View {
        var title: String
        @ViewBuilder var content: Content

        @Environment(\.dismiss) private var dismiss

        var body: some View {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        content
                    }
                    .padding(16)
                }
                .background(Color("background").ignoresSafeArea())
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { dismiss() }
                    }
                }
            }
        }
    }

    // MARK: - 辅助方法
    /// 初始化数据
    private func initData() {
        bmiConfig.loadIfNeeded()
        heightEvalStore.loadIfNeeded()
        weightEvalStore.loadIfNeeded()
        headEvalStore.loadIfNeeded()
        bmiEvalStore.loadIfNeeded()
        loadData()
    }
    /// 加载数据
    private func loadData() {
        let param = UsersHealthIndicatorLastedStatusParam(
            indicatorCodes: [
                "height", "weight", "waist", "hip",
                "chest_circumference", "head_circumference",
                "thigh_circumference", "calf_circumference", "body_fat_rate"
            ]
        )
        BgResultNetWork<UsersHealthIndicatorLastedStatusParam, [String:UsersHealthIndicatorLastedStatusDTO]>.post(apiUrl(HEALTH_INDICATOR_LAST_STATUS), params: param)
            .complicationHand { (r:[String:UsersHealthIndicatorLastedStatusDTO]?) in
                if let result = r {
                    showHeight(result["height"])
                    showWeight(result["weight"])
                    showWaist(result["waist"])
                    showHip(result["hip"])
                    showChest(result["chest_circumference"])
                    showHead(result["head_circumference"])
                    showThigh(result["thigh_circumference"])
                    showCalf(result["calf_circumference"])
                    showBodyFatRate(result["body_fat_rate"])
                }
            }.finalHandleFunc{ _ in
                computerBmi()
                computerWhr()
            }.responseDecodable()
    }
    /// 显示身高
    private func showHeight(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            heightCm = value.indicatorValue
            heightDate = value.measureTime
        } else {
            heightCm = ""
            heightDate = nil
        }
    }
    /// 显示体重
    private func showWeight(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            weightKg = value.indicatorValue
            weightDate = value.measureTime
        } else {
            weightKg = ""
            weightDate = nil
        }
    }
    /// 显示腰围
    private func showWaist(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            waistCm = value.indicatorValue
            waistDate = value.measureTime
        } else {
            waistCm = ""
            waistDate = nil
        }
    }
    /// 显示臀围
    private func showHip(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            hipCm = value.indicatorValue
            hipDate = value.measureTime
        } else {
            hipCm = ""
            hipDate = nil
        }
    }
    /// 显示头围
    private func showHead(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            headCm = value.indicatorValue
            headDate = value.measureTime
        } else {
            headCm = ""
            headDate = nil
        }
    }
    /// 显示胸围
    private func showChest(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            chestCm = value.indicatorValue
            chestDate = value.measureTime
        } else {
            chestCm = ""
            chestDate = nil
        }
    }
    /// 显示大腿围
    private func showThigh(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            thighCm = value.indicatorValue
            thighDate = value.measureTime
        } else {
            thighCm = ""
            thighDate = nil
        }
    }
    /// 显示小腿围
    private func showCalf(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            calfCm = value.indicatorValue
            calfDate = value.measureTime
        } else {
            calfCm = ""
            calfDate = nil
        }
    }
    /// 显示体脂率
    private func showBodyFatRate(_ valueOption : UsersHealthIndicatorLastedStatusDTO?) {
        if let value = valueOption {
            bodyFatRate = value.indicatorValue
            bodyFatDate = value.measureTime
        } else {
            bodyFatRate = ""
            bodyFatDate = nil
        }
    }

    private func computerBmi() {
        let heightOpt = Double(heightCm)
        let weightOpt = Double(weightKg)
        if let height = heightOpt, let weight = weightOpt {
            self.bmi = computerBmiValue(height: height, weight: weight)
        } else {
            bmi = nil
        }
    }

    private func computerWhr() {
        let waistOpt = Double(waistCm)
        let hipOpt = Double(hipCm)
        if let waist = waistOpt, let hip = hipOpt {
            if hip <= 0 {
                whr = nil
                return
            }
            self.whr = (waist / hip).rounded(toPlaces: 2)
        } else {
            self.whr = nil
        }
    }
}

// MARK: - 指标数据
private struct BodyMetric: Identifiable {
    let code: String
    let name: String
    let unit: String
    let value: String
    let measureTime: Date?

    var id: String { code }
}

// MARK: - 卡片样式
private struct HealthCurveCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.init(top: 14, leading: 16, bottom: 16, trailing: 16))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color("content_bg"))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.black.opacity(0.025), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.035), radius: 2, x: 0, y: 1)
    }
}

// MARK: - 指标点击反馈
private struct MetricPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}

// MARK: - BMI 半圆仪表
private struct BMIGaugeView: View {
    let bmi: Double?
    let bounds: BMIBounds
    let axisMin: Double
    let axisMax: Double
    let markerColor: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height * 0.842)
            let radius = size.width * 0.3375
            let lineWidth: CGFloat = 10

            func point(at t: Double) -> CGPoint {
                let angle = Double.pi * (1 + t)
                return CGPoint(
                    x: center.x + radius * cos(angle),
                    y: center.y + radius * sin(angle)
                )
            }

            func arcPath(from t0: Double, to t1: Double) -> Path {
                var path = Path()
                let steps = max(2, Int(abs(t1 - t0) * 180))
                for i in 0...steps {
                    let t = t0 + (t1 - t0) * Double(i) / Double(steps)
                    let p = point(at: t)
                    if i == 0 {
                        path.move(to: p)
                    } else {
                        path.addLine(to: p)
                    }
                }
                return path
            }

            // 轨道
            context.stroke(
                arcPath(from: 0, to: 1),
                with: .color(Color(.systemGray5)),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )

            let range = max(0.001, axisMax - axisMin)
            func fraction(_ value: Double) -> Double {
                min(max((value - axisMin) / range, 0), 1)
            }

            let a = fraction(bounds.a)
            let c = fraction(bounds.c)
            let d = fraction(bounds.d)

            let segments: [(Double, Double, Color)] = [
                (0, a, Color.blue.opacity(0.72)),
                (a, c, Color.green.opacity(0.85)),
                (c, d, Color.orange.opacity(0.85)),
                (d, 1, Color.red.opacity(0.82))
            ]
            let segmentStyle = StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
            for (start, end, color) in segments where end > start {
                context.stroke(arcPath(from: start, to: end), with: .color(color), style: segmentStyle)
            }

            // 当前值指针
            guard let bmi else { return }
            let t = fraction(bmi)
            let marker = point(at: t)
            let rect = CGRect(x: marker.x - 8.5, y: marker.y - 8.5, width: 17, height: 17)
            context.fill(Path(ellipseIn: rect), with: .color(.white))
            context.stroke(Path(ellipseIn: rect), with: .color(markerColor), lineWidth: 3)
        }
    }
}

// MARK: - BMI 横向分段条（说明弹层）
private struct BMIBandView: View {
    let bmi: Double?
    let bounds: BMIBounds
    let axisMin: Double
    let axisMax: Double
    let markerColor: Color

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let range = max(0.001, axisMax - axisMin)
            let a = min(max((bounds.a - axisMin) / range, 0), 1)
            let c = max(a, min(max((bounds.c - axisMin) / range, 0), 1))
            let d = max(c, min(max((bounds.d - axisMin) / range, 0), 1))

            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.blue.opacity(0.72))
                        .frame(width: width * a)
                    Rectangle()
                        .fill(Color.green.opacity(0.85))
                        .frame(width: width * (c - a))
                    Rectangle()
                        .fill(Color.orange.opacity(0.85))
                        .frame(width: width * (d - c))
                    Rectangle()
                        .fill(Color.red.opacity(0.82))
                        .frame(width: width * (1 - d))
                }
                .frame(height: 10)
                .clipShape(Capsule())

                if let bmi {
                    let t = CGFloat(min(max((bmi - axisMin) / range, 0), 1))
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().stroke(markerColor, lineWidth: 3))
                        .frame(width: 16, height: 16)
                        .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
                        .offset(x: max(0, min(width * t - 8, width - 16)))
                }
            }
            .frame(height: 16)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 16)
    }
}

#Preview {
    HealthCurveOverview()
        .preferredColorScheme(.light)
}
