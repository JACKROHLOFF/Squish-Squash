import Foundation

struct GameSettings: Codable {
    var theme: ThemeStyle = .nocturne
    var musicEnabled = true
    var soundEnabled = true
    var hapticsEnabled = true
}

struct GameRecord: Codable, Identifiable {
    let id: UUID
    let date: Date
    let score: Int
    let squashes: Int

    init(id: UUID = UUID(), date: Date = .now, score: Int, squashes: Int) {
        self.id = id
        self.date = date
        self.score = score
        self.squashes = squashes
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case score
        case squashes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        score = try container.decode(Int.self, forKey: .score)
        squashes = try container.decode(Int.self, forKey: .squashes)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(score, forKey: .score)
        try container.encode(squashes, forKey: .squashes)
    }
}

struct GameProgress: Codable {
    var highScore = 0
    var totalSquashes = 0
    var availableSquashes = 0
    var history: [GameRecord] = []

    mutating func record(score: Int, squashes: Int) {
        highScore = max(highScore, score)
        history.insert(GameRecord(score: score, squashes: squashes), at: 0)
        history = Array(history.prefix(8))
    }

    private enum CodingKeys: String, CodingKey {
        case highScore
        case totalSquashes
        case availableSquashes
        case history
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        highScore = try container.decode(Int.self, forKey: .highScore)
        totalSquashes = try container.decodeIfPresent(Int.self, forKey: .totalSquashes) ?? 0
        availableSquashes = try container.decodeIfPresent(Int.self, forKey: .availableSquashes) ?? 0
        history = try container.decodeIfPresent([GameRecord].self, forKey: .history) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(highScore, forKey: .highScore)
        try container.encode(totalSquashes, forKey: .totalSquashes)
        try container.encode(availableSquashes, forKey: .availableSquashes)
        try container.encode(history, forKey: .history)
    }
}

struct VegitableSpritesSnapshot: Codable {
    var kind: VegitableSpritesKind
    var x: Double
    var y: Double
    var dx: Double
    var dy: Double
    var rotation: Double
    var angularVelocity: Double
    var hasEnteredPlayfield: Bool

    init(
        kind: VegitableSpritesKind,
        x: Double,
        y: Double,
        dx: Double,
        dy: Double,
        rotation: Double,
        angularVelocity: Double,
        hasEnteredPlayfield: Bool
    ) {
        self.kind = kind
        self.x = x
        self.y = y
        self.dx = dx
        self.dy = dy
        self.rotation = rotation
        self.angularVelocity = angularVelocity
        self.hasEnteredPlayfield = hasEnteredPlayfield
    }

    private enum CodingKeys: String, CodingKey {
        case kind
        case x
        case y
        case dx
        case dy
        case rotation
        case angularVelocity
        case hasEnteredPlayfield
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(VegitableSpritesKind.self, forKey: .kind)
        x = try container.decode(Double.self, forKey: .x)
        y = try container.decode(Double.self, forKey: .y)
        dx = try container.decode(Double.self, forKey: .dx)
        dy = try container.decode(Double.self, forKey: .dy)
        rotation = try container.decode(Double.self, forKey: .rotation)
        angularVelocity = try container.decode(Double.self, forKey: .angularVelocity)
        hasEnteredPlayfield = try container.decodeIfPresent(Bool.self, forKey: .hasEnteredPlayfield) ?? true
    }
}

struct GameSnapshot: Codable {
    var theme: ThemeStyle
    var score: Int
    var runSquashes: Int
    var activeVegitableSprites: [VegitableSpritesSnapshot]
    var currentVegitableSprites: VegitableSpritesKind
    var currentVegitableSpritesX: Double
    var didUseShakeUp: Bool
    var elapsedTime: Double
    var usedWildSquash: Bool

    init(
        theme: ThemeStyle,
        score: Int,
        runSquashes: Int,
        activeVegitableSprites: [VegitableSpritesSnapshot],
        currentVegitableSprites: VegitableSpritesKind,
        currentVegitableSpritesX: Double,
        didUseShakeUp: Bool = false,
        elapsedTime: Double,
        usedWildSquash: Bool = false
    ) {
        self.theme = theme
        self.score = score
        self.runSquashes = runSquashes
        self.activeVegitableSprites = activeVegitableSprites
        self.currentVegitableSprites = currentVegitableSprites
        self.currentVegitableSpritesX = currentVegitableSpritesX
        self.didUseShakeUp = didUseShakeUp
        self.elapsedTime = elapsedTime
        self.usedWildSquash = usedWildSquash
    }

    private enum CodingKeys: String, CodingKey {
        case theme
        case score
        case runSquashes
        case activeVegitableSprites
        case currentVegitableSprites
        case currentVegitableSpritesX
        case didUseShakeUp
        case shakeCooldown
        case remainingFreeShakes
        case elapsedTime
        case usedWildSquash
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        theme = try container.decode(ThemeStyle.self, forKey: .theme)
        score = try container.decode(Int.self, forKey: .score)
        runSquashes = try container.decodeIfPresent(Int.self, forKey: .runSquashes) ?? 0
        activeVegitableSprites = try container.decode([VegitableSpritesSnapshot].self, forKey: .activeVegitableSprites)
        currentVegitableSprites = try container.decode(VegitableSpritesKind.self, forKey: .currentVegitableSprites)
        currentVegitableSpritesX = try container.decode(Double.self, forKey: .currentVegitableSpritesX)
        didUseShakeUp =
            try container.decodeIfPresent(Bool.self, forKey: .didUseShakeUp)
            ?? ((try container.decodeIfPresent(Int.self, forKey: .remainingFreeShakes) ?? 1) <= 0)
            || ((try container.decodeIfPresent(Double.self, forKey: .shakeCooldown) ?? 0) > 0)
        elapsedTime = try container.decodeIfPresent(Double.self, forKey: .elapsedTime) ?? 0
        usedWildSquash = try container.decodeIfPresent(Bool.self, forKey: .usedWildSquash) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(theme, forKey: .theme)
        try container.encode(score, forKey: .score)
        try container.encode(runSquashes, forKey: .runSquashes)
        try container.encode(activeVegitableSprites, forKey: .activeVegitableSprites)
        try container.encode(currentVegitableSprites, forKey: .currentVegitableSprites)
        try container.encode(currentVegitableSpritesX, forKey: .currentVegitableSpritesX)
        try container.encode(didUseShakeUp, forKey: .didUseShakeUp)
        try container.encode(elapsedTime, forKey: .elapsedTime)
        try container.encode(usedWildSquash, forKey: .usedWildSquash)
    }
}

final class PersistenceStore {
    static let shared = PersistenceStore()

    private let defaults = UserDefaults.standard
    private let settingsKey = "squish_squash.settings"
    private let progressKey = "squish_squash.progress"
    private let snapshotKey = "squish_squash.snapshot"

    private init() {}

    func loadSettings() -> GameSettings {
        decode(GameSettings.self, forKey: settingsKey) ?? GameSettings()
    }

    func saveSettings(_ settings: GameSettings) {
        encode(settings, forKey: settingsKey)
    }

    func loadProgress() -> GameProgress {
        decode(GameProgress.self, forKey: progressKey) ?? GameProgress()
    }

    func saveProgress(_ progress: GameProgress) {
        encode(progress, forKey: progressKey)
    }

    func loadSnapshot() -> GameSnapshot? {
        decode(GameSnapshot.self, forKey: snapshotKey)
    }

    func saveSnapshot(_ snapshot: GameSnapshot) {
        encode(snapshot, forKey: snapshotKey)
    }

    func clearSnapshot() {
        defaults.removeObject(forKey: snapshotKey)
    }

    private func encode<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    private func decode<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
