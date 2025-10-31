import Foundation
import AVFoundation

class AudioManager {
    static let shared = AudioManager()

    private var players: [String: AVAudioPlayer] = [:]

    private init() {
        setupAudioSession()
        preloadSounds()
    }

    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("⚠️ Failed to setup audio session: \(error)")
        }
    }

    private func preloadSounds() {
        let sounds = [
            "rip": "Game Big Gore Rip",
            "whoosh": "magic whoosh rip",
            "snap": "Snap Finger UI Click ",
            "spell": "Magic Spell",
            "whip": "26311 Whip single-full",
            "achievement": "Achievement",
            "failed": "Failure",
            "mysteryReveal": "Old Style Reveal"
        ]

        for (key, filename) in sounds {
            if let url = Bundle.main.url(forResource: filename, withExtension: "wav") {
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.prepareToPlay()

                    // whip 사운드는 볼륨 50%로 설정
                    if key == "whip" {
                        player.volume = 0.5
                    }

                    players[key] = player
                } catch {
                    print("⚠️ Failed to load sound \(filename): \(error)")
                }
            } else {
                print("⚠️ Sound file not found: \(filename).wav")
            }
        }
    }

    func playSound(_ name: String) {
        guard let player = players[name] else {
            print("⚠️ Sound not found: \(name)")
            return
        }

        player.currentTime = 0
        player.play()
    }

    func playRipSound() {
        playSound("rip")
    }

    func playWhooshSound() {
        playSound("whoosh")
    }

    func playSnapSound() {
        playSound("snap")
    }

    func playSpellSound() {
        playSound("spell")
    }

    func playWhipSound() {
        playSound("whip")
    }

    func playAchievementSound() {
        playSound("achievement")
    }

    func playFailedSound() {
        playSound("failed")
    }

    func playMysteryRevealSound() {
        playSound("mysteryReveal")
    }
}
