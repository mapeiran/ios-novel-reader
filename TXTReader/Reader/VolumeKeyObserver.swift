import UIKit
import AVFoundation
import MediaPlayer

/// 音量键翻页：监听 AVAudioSession.outputVolume，翻页后重置回中值以便连续翻页
final class VolumeKeyObserver {
    private let volumeView = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 1, height: 1))
    private var observation: NSKeyValueObservation?
    private var attached = false
    private var isResetting = false

    var onVolumeUp: (() -> Void)?
    var onVolumeDown: (() -> Void)?

    func attach(to view: UIView) {
        guard !attached else { return }
        attached = true
        volumeView.alpha = 0.01
        view.addSubview(volumeView)

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)

        observation = session.observe(\.outputVolume, options: [.old, .new]) { [weak self] _, change in
            guard let self, let old = change.oldValue, let new = change.newValue, old != new else { return }
            if self.isResetting { return }
            if new > old { self.onVolumeUp?() } else { self.onVolumeDown?() }

            DispatchQueue.main.async {
                self.isResetting = true
                self.resetVolume()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.isResetting = false }
            }
        }
    }

    func detach() {
        guard attached else { return }
        observation?.invalidate()
        observation = nil
        volumeView.removeFromSuperview()
        attached = false
    }

    private func resetVolume() {
        if let slider = volumeView.subviews.compactMap({ $0 as? UISlider }).first {
            slider.value = 0.5
        }
    }
}
