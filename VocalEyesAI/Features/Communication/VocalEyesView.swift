import Foundation
import SwiftUI

struct VocalEyesView: View {
    @ObservedObject var viewModel: VocalEyesViewModel
    let onOpenCalibration: () -> Void
    var onOpenDiagnostic: (() -> Void)? = nil
    var onConfirm: (() -> Void)? = nil
    var onStartGaze: (() -> Void)? = nil
    var onStopGaze: (() -> Void)? = nil
    var handsFreeDiagnostic: HandsFreeInputCoordinator? = nil
    @Environment(\.scenePhase) private var scenePhase
    @State private var gazeInputEnabled = true

    var body: some View {
        VStack(spacing: 4) {
            Button(action: onOpenCalibration) {
                Label("Calibrate", systemImage: "scope")
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .trailing)

            Button(gazeInputEnabled ? "Pause gaze" : "Resume gaze") {
                gazeInputEnabled.toggle()
                if gazeInputEnabled {
                    onStartGaze?()
                } else {
                    onStopGaze?()
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .trailing)

            if let onOpenDiagnostic {
                Button("Open Diagnostic", action: onOpenDiagnostic)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            HStack(alignment: .top, spacing: 6) {
                JoystickView(selection: viewModel.selection, look: viewModel.look, confirm: onConfirm ?? viewModel.confirm)
                LetterGridView(selection: viewModel.selection)
            }

            ComposerBar(text: viewModel.composedText, onBackspace: viewModel.backspace,
                        onSpeak: viewModel.speak, onSpace: viewModel.space)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.white.ignoresSafeArea())
        .overlay(alignment: .topLeading) {
            if let handsFreeDiagnostic {
                HandsFreeDiagnosticPanel(coordinator: handsFreeDiagnostic)
                    .padding(.top, 4)
            }
        }
        .task { onStartGaze?() }
        .onDisappear { onStopGaze?() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                if gazeInputEnabled { onStartGaze?() }
            } else {
                onStopGaze?()
            }
        }
    }
}

private struct HandsFreeDiagnosticPanel: View {
    @ObservedObject var coordinator: HandsFreeInputCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Gaze hold diagnostic").font(.headline)
                Spacer()
                if coordinator.isDiagnosticHoldActive {
                    Button("Finish hold") { coordinator.finishDiagnosticHold() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                } else {
                    Button("E hold") { coordinator.startDiagnosticHold(label: "E") }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button("G hold") { coordinator.startDiagnosticHold(label: "G") }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }

            if coordinator.isDiagnosticHoldActive {
                Text("Keep looking. This freezes automatically at stable 6-of-8, or tap Finish hold.")
                    .font(.caption)
            } else if let snapshot = coordinator.diagnosticSnapshot {
                Text("Hold: \(snapshot.label)").font(.subheadline.weight(.semibold))
                Text("Whole hold: \(snapshot.measurementCount) samples")
                Text(String(format: "Whole-hold mean from center: X %+.3f, Y %+.3f", snapshot.displacementFromCenterX, snapshot.displacementFromCenterY))
                Text("Phase: \(snapshot.boardPhase)\(snapshot.lockedBlock.map { ", locked \($0)" } ?? "")")
                    .font(.caption)
                Text("Final eight winner counts")
                    .font(.caption.weight(.semibold))
                ForEach(snapshot.finalEightWinnerCounts) { winner in
                    Text("\(winner.target.displayName): \(winner.count)")
                        .font(.caption)
                }
                Text(String(format: "Saved left distance: %@", formatted(snapshot.distanceToLeft)))
                Text(String(format: "Saved right distance: %@", formatted(snapshot.distanceToRight)))
                Text("Rolling 6-of-8: \(snapshot.rollingResult?.displayName ?? "no stable direction")")
                Text("Delivered to look(_:): \(snapshot.deliveredDirection.map(Self.displayName) ?? "none")")
                Text(snapshot.freezeReason).font(.caption.italic())
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Final eight samples: x/y, center/right distance, winner, rule")
                            .font(.caption.weight(.semibold))
                        ForEach(snapshot.finalEightSamples) { sample in
                            Text(sampleLine(sample))
                                .font(.system(size: 10, design: .monospaced))
                        }
                    }
                }
                .frame(maxHeight: 150)
            } else {
                Text("No completed hold yet.")
                    .font(.caption)
            }
        }
        .padding(8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
        .frame(maxWidth: 360, alignment: .leading)
    }

    private func formatted(_ value: Double?) -> String {
        guard let value else { return "unavailable" }
        return String(format: "%.3f", value)
    }

    private func sampleLine(_ sample: HandsFreeDiagnosticSample) -> String {
        let center = formatted(sample.distanceToCenter)
        let right = formatted(sample.distanceToRight)
        let winner = sample.provisionalWinner?.displayName ?? "none"
        let nearest = sample.nearestDirection?.displayName ?? "none"
        return "#\(sample.sampleSequence) (\(String(format: "%+.3f", sample.x)),\(String(format: "%+.3f", sample.y))) c:\(center) r:\(right) nearest:\(nearest) winner:\(winner) — \(sample.decisionRule)"
    }

    private static func displayName(_ movement: EyeMovement) -> String {
        switch movement {
        case .neutral: "center"
        case .up: "up"
        case .down: "down"
        case .left: "left"
        case .right: "right"
        case .upperLeft: "upper left"
        case .upperMiddle: "up"
        case .upperRight: "upper right"
        case .lowerLeft: "lower left"
        case .lowerMiddle: "down"
        case .lowerRight: "lower right"
        }
    }
}

#Preview(traits: .landscapeLeft) {
    VocalEyesView(viewModel: VocalEyesViewModel(), onOpenCalibration: {})
}
