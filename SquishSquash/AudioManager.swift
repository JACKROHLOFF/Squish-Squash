import AVFoundation
import Combine
import Foundation

@MainActor
final class AudioManager: NSObject, ObservableObject {
    static let shared = AudioManager()

    enum Effect: String, CaseIterable {
        case drop = "sfx_drop"
        case merge = "sfx_merge"
        case tap = "sfx_tap"
        case gameOver = "sfx_game_over"
        case victory = "sfx_victory"
    }

    private var settings = GameSettings()
    private var musicPlayer: AVAudioPlayer?
    private var effectPlayersByEffect: [Effect: [AVAudioPlayer]] = [:]
    private var effectURLs: [Effect: URL] = [:]

    private override init() {
        super.init()
        configureAudioSession()
    }

    func apply(settings: GameSettings) {
        self.settings = settings
        preloadEffectURLsIfNeeded()
        if !settings.musicEnabled {
            stopMusic()
        }
    }

    func playMusic(for theme: ThemeStyle) {
        guard settings.musicEnabled else {
            stopMusic()
            return
        }

        guard let url = BundleAsset.audioURL(named: theme.musicResource) else { return }
        guard musicPlayer?.url != url else {
            if musicPlayer?.isPlaying == false {
                musicPlayer?.play()
            }
            return
        }

        do {
            musicPlayer = try AVAudioPlayer(contentsOf: url)
            musicPlayer?.numberOfLoops = -1
            musicPlayer?.volume = 0.42
            musicPlayer?.prepareToPlay()
            musicPlayer?.play()
        } catch {
            musicPlayer = nil
        }
    }

    func stopMusic() {
        musicPlayer?.stop()
    }

    func playEffect(_ effect: Effect) {
        guard settings.soundEnabled else { return }
        preloadEffectURLsIfNeeded()
        guard let player = dequeuePlayer(for: effect) else { return }
        player.currentTime = 0
        player.play()
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            return
        }
    }

    private func preloadEffectURLsIfNeeded() {
        guard effectURLs.count < Effect.allCases.count else { return }

        for effect in Effect.allCases where effectURLs[effect] == nil {
            effectURLs[effect] = BundleAsset.audioURL(named: effect.rawValue)
        }
    }

    private func dequeuePlayer(for effect: Effect) -> AVAudioPlayer? {
        if let reusable = effectPlayersByEffect[effect]?.first(where: { !$0.isPlaying }) {
            return reusable
        }

        guard let url = effectURLs[effect] else { return nil }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = 0.9
            player.prepareToPlay()
            effectPlayersByEffect[effect, default: []].append(player)
            return player
        } catch {
            return nil
        }
    }
}

extension AudioManager: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        player.currentTime = 0
    }
}
