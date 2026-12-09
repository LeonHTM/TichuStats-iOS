//
//  GameSummaryChartView.swift
//  TichuStats
//
//  Created by Leon on 02.05.2026.
//

import SwiftUI
import Charts

struct ScorePoint: Identifiable {
    let round: Int
    let value: Int
    let team: String

    var id: String { "\(team)-\(round)" }
}

struct GameSummaryChartView: View {
    var currentGameId: Int?
    @Binding var isSelecting: Bool

    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var network = NetworkService.shared

    @State private var selectedRound: Int?

    // Only rounds that count toward the win (boolWinRound == true), ordered
    private var winRounds: [Round] {
        (network.roundsByGame[currentGameId ?? 0] ?? [])
            .filter { $0.gameId == currentGameId && $0.boolWinRound }
            .sorted { $0.roundOrder < $1.roundOrder }
    }

    // MARK: - Build cumulative score
    private func cumulativePoints(forTeam teamNumber: Int, rounds: [Round]) -> [Int] {
        var list: [Int] = [0]
        var counter = 0
        for round in rounds {
            if teamNumber == 1 {
                counter += round.tichuPointsTeam1 + round.roundPointsTeam1
            } else {
                counter += round.tichuPointsTeam2 + round.roundPointsTeam2
            }
            list.append(counter)
        }
        return list
    }

    // MARK: - Chart Data
    private var chartData: [ScorePoint] {
        let rounds = winRounds
        let team1Points = cumulativePoints(forTeam: 1, rounds: rounds)
        let team2Points = cumulativePoints(forTeam: 2, rounds: rounds)

        let team1Data = team1Points.enumerated().map {
            ScorePoint(round: $0.offset, value: $0.element, team: String(format:String(localized: "general.team"),String(1)))
        }

        let team2Data = team2Points.enumerated().map {
            ScorePoint(round: $0.offset, value: $0.element, team: String(format:String(localized: "general.team"),String(2)))
        }

        return team1Data + team2Data
    }

    // MARK: - Y-Axis Domain
    private func yDomain(for data: [ScorePoint]) -> ClosedRange<Int> {
        let values = data.map { $0.value }
        guard let minVal = values.min(), let maxVal = values.max() else {
            return 0...100
        }
        return minVal == maxVal ? minVal...(maxVal + 100) : minVal...maxVal
    }

    // MARK: - Selection helpers
    private func snappedRound(in data: [ScorePoint]) -> Int? {
        guard let selectedRound,
              let maxRound = data.map(\.round).max() else { return nil }
        return min(max(selectedRound, 0), maxRound)
    }

    private func value(for team: String, round: Int, in data: [ScorePoint]) -> Int {
        data.first { $0.team == team && $0.round == round }?.value ?? 0
    }

    private var onAccent: Color {
        colorScheme == .dark ? .black : .white
    }

    var body: some View {
        let data = chartData
        let selected = snappedRound(in: data)

        Chart {
            if let selected {
                RuleMark(x: .value("Round", selected))
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .annotation(
                        position: .top,
                        spacing: 9,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        selectionBox(round: selected, data: data)
                    }
                    .zIndex(0)
            }

            ForEach(data) { point in
                LineMark(
                    x: .value("Round", point.round),
                    y: .value("Score", point.value)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 3))
                .foregroundStyle(by: .value(String(localized:"general.team"), point.team))
                .zIndex(1)

                PointMark(
                    x: .value("Round", point.round),
                    y: .value("Score", point.value)
                )
                .symbolSize(point.round == selected ? 70 : 40)
                .foregroundStyle(by: .value(String(localized:"general.team"), point.team))
                .zIndex(1)
            }
        }
        .chartBackground { proxy in
            GeometryReader { geo in
                if let selected,
                   let plotFrame = proxy.plotFrame,   // iOS 17+
                   let x = proxy.position(forX: selected) {
                    let frame = geo[plotFrame]
                    let extra: CGFloat = 20

                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: 2, height: frame.height + extra)
                        .position(x: frame.minX + x,
                                  y: frame.minY - extra / 2 + frame.height / 2)
                        .allowsHitTesting(false)
                }
            }
        }
        .chartXSelection(value: $selectedRound)
        .onChange(of: selectedRound) { _, newValue in
            isSelecting = newValue != nil
        }
        .onDisappear { isSelecting = false }
        .chartYScale(domain: yDomain(for: data))
        .chartForegroundStyleScale([
            String(format:String(localized: "general.team"),String(1)): .accent,
            String(format:String(localized: "general.team"),String(2)): .primary
        ])
        .chartXAxis {
            AxisMarks(values: .stride(by: 1)) { _ in
                AxisTick()
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisTick()
                AxisValueLabel()
                AxisGridLine()
            }
            AxisMarks(position: .leading) { _ in
                    AxisValueLabel {
                        Color.clear.frame(width: 1, height: 1)
                    }
                }
        }
        .animation(.easeInOut, value: data.count)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal)
    }

    // MARK: - Selection box
    @ViewBuilder
    private func selectionBox(round: Int, data: [ScorePoint]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(round == 0 ? String(localized:"round.start") : String(format: String(localized: "round.round"), String(round)))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(onAccent.opacity(0.7))
                .fontWeight(.bold)

            scoreRow(label: String(format:String(localized: "general.team"),String(1)), filled: false,
                     score: value(for: String(format:String(localized: "general.team"),String(1)), round: round, in: data))
            scoreRow(label: String(format:String(localized: "general.team"),String(2)), filled: true,
                     score: value(for: String(format:String(localized: "general.team"),String(2)), round: round, in: data))
        }
        .frame(minWidth: 90, alignment: .leading)
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.accentColor)
                .shadow(radius: 2)
        )
    }

    private func scoreRow(label: String, filled: Bool, score: Int) -> some View {
        HStack(spacing: 6) {
            if filled{
                Circle()
                    .frame(width: 8, height: 8)
                    .background(Circle().fill(filled ? Color.primary : .clear))
            }else{
                Circle()
                    .strokeBorder(lineWidth: 1)
                    .background(Circle().fill(filled ? Color.primary : .clear))
                    .frame(width: 8, height: 8)
            }
                
                

            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(Color.secondary)

            Spacer(minLength: 8)

            Text("\(score)")
                .font(.system(size: 16, weight: .bold))
                .monospacedDigit()
        }
        
    }
}
