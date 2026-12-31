import SwiftUI
import SpriteKit

/// The farm itself, edge to edge. Drag anywhere to walk (a thumbstick appears under the finger and
/// disappears on release, so nothing sits on top of the farm), pinch to zoom.
struct FarmStage: View {
    let scene: FarmScene
    @AppStorage(AppKeys.didWalk) private var didWalk = false
    @GestureState private var drag: DragGesture.Value?
    @GestureState private var pinching = false

    private let reach: CGFloat = 52

    /// Knob offset from where the finger went down, capped at `reach`.
    private var push: CGSize {
        guard let t = drag?.translation, !pinching else { return .zero }
        let length = hypot(t.width, t.height)
        let k = length > reach ? reach / length : 1
        return CGSize(width: t.width * k, height: t.height * k)
    }

    var body: some View {
        ZStack {
            SpriteView(scene: scene, preferredFramesPerSecond: 60, options: [.ignoresSiblingOrder])
            if let start = drag?.startLocation, !pinching {
                stick.position(start)
            }
        }
        .gesture(DragGesture(minimumDistance: 0).updating($drag) { value, state, _ in state = value })
        .simultaneousGesture(
            MagnifyGesture()
                .updating($pinching) { _, state, _ in state = true }
                .onChanged { scene.pinch($0.magnification) }
        )
        .ignoresSafeArea()
        .onChange(of: push) { _, p in
            scene.moveInput = CGVector(dx: p.width / reach, dy: -p.height / reach)
        }
        .onChange(of: pinching) { _, on in if !on { scene.endPinch() } }
        .onAppear { scene.onWalk = { if !didWalk { didWalk = true } } }
    }

    private var stick: some View {
        ZStack {
            Circle()
                .fill(Palette.outline.opacity(0.18))
                .overlay(Circle().strokeBorder(Palette.outline.opacity(0.5), lineWidth: 3))
                .frame(width: reach * 2 + 56, height: reach * 2 + 56)
            Circle()
                .fill(Palette.cream.opacity(0.9))
                .overlay(Circle().strokeBorder(Palette.outline, lineWidth: 3))
                .frame(width: 56, height: 56)
                .offset(push)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One-line tip that goes away for good after the first steps.
struct WalkHint: View {
    @AppStorage(AppKeys.didWalk) private var didWalk = false

    var body: some View {
        if !didWalk {
            Text("화면을 누른 채 끌면 걸어요")
                .font(.px(17, bold: true))
                .foregroundStyle(Palette.outline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Palette.cream)
                .pixelBorder(3, shadow: 3)
        }
    }
}
