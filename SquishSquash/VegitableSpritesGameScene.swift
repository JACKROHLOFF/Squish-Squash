import SpriteKit
import SwiftUI
import UIKit

final class VegitableSpritesGameScene: SKScene, SKPhysicsContactDelegate {
    var onScoreChanged: ((Int) -> Void)?
    var onSquashCountChanged: ((Int) -> Void)?
    var onCurrentVegitableSpritesChanged: ((VegitableSpritesKind) -> Void)?
    var onElapsedTimeChanged: ((TimeInterval) -> Void)?
    var onGameOver: ((Int, Int) -> Void)?

    var isHapticsEnabled = true

    private enum PhysicsCategory {
        static let vegitableSprites: UInt32 = 1 << 0
        static let bounds: UInt32 = 1 << 1
    }

    private enum PhysicsTuning {
        static let boardScale: CGFloat = 0.92
        static let spriteScaleMultiplier: CGFloat = 1.03
        static let tabletScale: CGFloat = 1.18
        static let gravityY: CGFloat = -10
        static let vegitableSpritesFriction: CGFloat = 0.09
        static let vegitableSpritesRestitution: CGFloat = 0.02
        static let vegitableSpritesLinearDamping: CGFloat = 0.012
        static let vegitableSpritesAngularDamping: CGFloat = 0.24
        static let edgeGrip: CGFloat = 0.18
        static let edgeBounce: CGFloat = 0
        static let baseBodyMass: CGFloat = 0.1
        static let areaCurve: CGFloat = 1.03
        static let mergeLift: CGFloat = 0.06
        static let mergeKick: CGFloat = 0.252
        static let mergeRise: CGFloat = 8.4
        static let mergeHorizontalBlend: CGFloat = 0.26
        static let mergeVerticalBlend: CGFloat = 0.26
        static let mergeDetectionScaleMultiplier: CGFloat = 1.12
        static let mergeDetectionHorizontalPadding: CGFloat = 6
        static let mergeDetectionVerticalPadding: CGFloat = 14
        static let mergeVisibleFrameProbePadding: CGFloat = 8
        static let recentContactLifetime: TimeInterval = 0.18
        static let mergeProbeLifetime: TimeInterval = 0.18
        static let shockwaveImpulse: CGFloat = 0.12
        static let shockwaveLiftFloor: CGFloat = 0.22
        static let shockwaveRadiusMultiplier: CGFloat = 1.15
        static let maxShockwaveTargets = 8
        static let spawnPause: TimeInterval = 0.08
        static let dropLaunchVelocityY: CGFloat = -145
        static let mergeSpawnVelocityY: CGFloat = -60
        static let barrierThickness: CGFloat = 28
        static let containmentCorrectionTolerance: CGFloat = 1.5
        static let gameOverNearZeroSpeed: CGFloat = 24
        static let gameOverNearZeroAngularSpeed: CGFloat = 1.1
        static let gameOverHoldDuration: TimeInterval = 0.45
        static let maxLinearSpeed: CGFloat = 760
        static let maxAngularSpeed: CGFloat = 9
        /// Physics hull from texture alpha, as a fraction of the layout box.
        static let physicsOutlineScale: CGFloat = 0.955
        static let shakeUpImpulseX: ClosedRange<CGFloat> = -110 ... 110
        static let shakeUpImpulseY: ClosedRange<CGFloat> = 240 ... 380
        static let shakeUpAngularImpulse: ClosedRange<CGFloat> = -0.22 ... 0.22
    }

    /// Root node holds physics and renders the already-trimmed texture directly.
    private final class VegitableSpritesNode: SKNode {
        let token: Int
        let kind: VegitableSpritesKind
        var isQueuedForMerge = false
        var hasEnteredPlayfield = false

        private let contentSprite: SKSpriteNode

        /// Axis-aligned box for the trimmed art at gameplay scale (same as `contentSprite.size`).
        var layoutSize: CGSize { contentSprite.size }

        /// Texture used for rendering and for `SKPhysicsBody(texture:size:)` (trimmed crop when available).
        var textureForPhysics: SKTexture? { contentSprite.texture }

        init(kind: VegitableSpritesKind, token: Int, diameter: CGFloat) {
            self.kind = kind
            self.token = token

            let trimmed = BundleAsset.trimmedTexture(named: kind.resourceName)
            let boxSize: CGSize
            let sprite: SKSpriteNode

            if let texture = trimmed {
                boxSize = Self.sizeFitting(texture: texture, maxDimension: diameter, kind: kind)
                sprite = SKSpriteNode(texture: texture, color: .clear, size: boxSize)
            } else {
                boxSize = CGSize(width: diameter, height: diameter)
                sprite = SKSpriteNode(texture: nil, color: UIColor(kind.fallbackColor), size: boxSize)
            }

            self.contentSprite = sprite
            super.init()

            name = "vegitableSprites-\(kind.rawValue)-\(token)"
            zPosition = 20

            addChild(sprite)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        private static func sizeFitting(texture: SKTexture, maxDimension: CGFloat, kind: VegitableSpritesKind) -> CGSize {
            let textureSize = texture.size()
            guard textureSize.width > 0, textureSize.height > 0 else {
                return CGSize(width: maxDimension, height: maxDimension)
            }

            let adjustedMaxDimension = maxDimension * (kind == .tier3 ? 1.2 : 1)
            let scale = adjustedMaxDimension / max(textureSize.width, textureSize.height)
            return CGSize(
                width: textureSize.width * scale,
                height: textureSize.height * scale
            )
        }
    }

    private struct MergeRequest {
        let identifier: String
        let first: VegitableSpritesNode
        let second: VegitableSpritesNode
        let point: CGPoint
    }

    private struct RecentMergeCandidate {
        let identifier: String
        let firstToken: Int
        let secondToken: Int
        let point: CGPoint
        let expiresAt: TimeInterval
    }

    private let backgroundLayer = SKNode()
    private let physicsLayer = SKNode()
    private let vegitableSpritesLayer = SKNode()
    private let effectsLayer = SKNode()
    private var physicsBodyCache: [String: SKPhysicsBody] = [:]
    private let mergePulseAction = SKAction.sequence([
        SKAction.scale(to: 1.08, duration: 0.08),
        SKAction.scale(to: 1.0, duration: 0.12)
    ])
    private let burstGlowAction = SKAction.sequence([
        SKAction.group([
            SKAction.scale(to: 1.85, duration: 0.12),
            SKAction.fadeOut(withDuration: 0.12)
        ]),
        SKAction.removeFromParent()
    ])

    private var playRect = CGRect.zero
    private var groundY: CGFloat = 0
    private var warningLineY: CGFloat = 0
    private var previewY: CGFloat = 0
    private var gameOverLineY: CGFloat = 0
    private var currentPreviewX: CGFloat = 0
    private var currentPreview: VegitableSpritesNode?
    private var currentVegitableSpritesKind: VegitableSpritesKind = .tier0
    private var nextSpawnDelay: TimeInterval = 0
    private var hasPreparedScene = false
    private var isPreparingScene = false
    private var lastUpdateTimestamp: TimeInterval = 0
    private var lastFrameDeltaTime: TimeInterval = 0
    private var pendingSnapshot: GameSnapshot?
    private var theme: ThemeStyle
    private var mergeQueue: [MergeRequest] = []
    private var queuedMergeIDs: Set<String> = []
    private var recentMergeCandidates: [String: RecentMergeCandidate] = [:]
    private var mergeProbeToken: Int?
    private var mergeProbeExpiresAt: TimeInterval = 0
    private var nextToken = 1
    private var gameOver = false
    private var gameOverThreatStartTime: TimeInterval?
    private var didUseShakeUp = false
    private var debugDropChoice: DebugDropChoice = .random
    private var isDebugModeEnabled = false

    private(set) var score = 0 {
        didSet { onScoreChanged?(score) }
    }

    private(set) var runSquashes = 0 {
        didSet { onSquashCountChanged?(runSquashes) }
    }

    private(set) var elapsedTime: TimeInterval = 0
    private var lastReportedElapsedSecond = -1

    init(theme: ThemeStyle) {
        self.theme = theme
        super.init(size: CGSize(width: 390, height: 844))
        anchorPoint = .zero
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        if backgroundLayer.parent == nil {
            addChild(backgroundLayer)
            addChild(physicsLayer)
            addChild(vegitableSpritesLayer)
            addChild(effectsLayer)
        }

        prepareSceneIfNeeded()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        guard hasPreparedScene, size.width > 0, size.height > 0 else { return }
        buildWorld()
        preloadPhysicsBodies()
        updatePreviewPosition()
    }

    private func prepareSceneIfNeeded() {
        guard !hasPreparedScene, !isPreparingScene else { return }
        isPreparingScene = true

        BundleAsset.preloadGameplaySpriteTextures { [weak self] in
            guard let self else { return }

            self.physicsWorld.gravity = CGVector(dx: 0, dy: PhysicsTuning.gravityY)
            self.physicsWorld.contactDelegate = self
            self.buildWorld()
            self.preloadPhysicsBodies()

            if let pendingSnapshot = self.pendingSnapshot {
                self.restore(from: pendingSnapshot)
                self.pendingSnapshot = nil
            } else {
                self.spawnPreview(force: true)
            }

            self.hasPreparedScene = true
            self.isPreparingScene = false
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let deltaTime = lastUpdateTimestamp == 0 ? 0 : currentTime - lastUpdateTimestamp
        lastUpdateTimestamp = currentTime
        lastFrameDeltaTime = max(0, deltaTime)

        guard deltaTime >= 0, !gameOver else { return }

        elapsedTime += deltaTime
        reportElapsedTimeIfNeeded()

        if nextSpawnDelay > 0 {
            nextSpawnDelay -= deltaTime
            if nextSpawnDelay <= 0 {
                spawnPreview(force: false)
            }
        }

    }

    override func didSimulatePhysics() {
        guard !gameOver else { return }

        let activeNodes = activeVegitableSpritesNodes()
        let activeNodesByToken = Dictionary(uniqueKeysWithValues: activeNodes.map { ($0.token, $0) })

        clampVegitableSpritesVelocities(activeNodes)
        enforceBoardContainment(activeNodes)
        processRecentMergeCandidates(activeNodesByToken: activeNodesByToken)
        processMergeProbe(activeNodes: activeNodes, activeNodesByToken: activeNodesByToken)
        processMergeQueue(activeNodes: activeNodes)
        updateGameOverState(activeNodes: activeNodes)
    }

    func load(snapshot: GameSnapshot?) {
        pendingSnapshot = snapshot
    }

    func applyTheme(_ theme: ThemeStyle) {
        let previousGroundY = groundY
        self.theme = theme
        buildWorld()
        guard previousGroundY > 0 else { return }

        shiftActiveVegitableSpritesVertically(by: groundY - previousGroundY)
        let activeNodes = activeVegitableSpritesNodes()
        updateGameOverState(activeNodes: activeNodes)
    }

    func configureDebugMode(_ configuration: DebugRunConfiguration?) {
        isDebugModeEnabled = configuration != nil
        debugDropChoice = configuration?.preferredDropChoice ?? .random
        refreshPreviewForDebugSelectionIfNeeded()
    }

    func setDebugDropChoice(_ choice: DebugDropChoice) {
        guard isDebugModeEnabled else { return }
        debugDropChoice = choice
        refreshPreviewForDebugSelectionIfNeeded()
    }

    func enableWildSquash() -> Bool {
        guard !gameOver, let preview = currentPreview, preview.kind != .tierWild else { return false }

        let position = preview.position
        preview.removeFromParent()
        currentVegitableSpritesKind = .tierWild

        let wildSquash = makePreviewVegitableSprites(kind: .tierWild)
        wildSquash.position = position
        currentPreview = wildSquash
        vegitableSpritesLayer.addChild(wildSquash)
        onCurrentVegitableSpritesChanged?(.tierWild)
        return true
    }

    func triggerShakeUp() -> Bool {
        guard !gameOver, !didUseShakeUp else { return false }

        activeVegitableSpritesNodes().forEach { vegitableSprites in
            let impulse = CGVector(
                dx: CGFloat.random(in: PhysicsTuning.shakeUpImpulseX),
                dy: CGFloat.random(in: PhysicsTuning.shakeUpImpulseY)
            )
            vegitableSprites.physicsBody?.applyImpulse(impulse)
            vegitableSprites.physicsBody?.applyAngularImpulse(CGFloat.random(in: PhysicsTuning.shakeUpAngularImpulse))
        }

        didUseShakeUp = true
        if isHapticsEnabled {
            HapticsManager.shared.playShake()
        }
        return true
    }

    func makeSnapshot() -> GameSnapshot? {
        guard !gameOver else { return nil }

        let vegitableSpritesStates = activeVegitableSpritesNodes().compactMap { vegitableSprites -> VegitableSpritesSnapshot? in
            guard let body = vegitableSprites.physicsBody else { return nil }
            return VegitableSpritesSnapshot(
                kind: vegitableSprites.kind,
                x: vegitableSprites.position.x,
                y: vegitableSprites.position.y,
                dx: body.velocity.dx,
                dy: body.velocity.dy,
                rotation: vegitableSprites.zRotation,
                angularVelocity: body.angularVelocity,
                hasEnteredPlayfield: vegitableSprites.hasEnteredPlayfield
            )
        }

        return GameSnapshot(
            theme: theme,
            score: score,
            runSquashes: runSquashes,
            activeVegitableSprites: vegitableSpritesStates,
            currentVegitableSprites: currentVegitableSpritesKind,
            currentVegitableSpritesX: Double(currentPreview?.position.x ?? currentPreviewX),
            didUseShakeUp: didUseShakeUp,
            elapsedTime: elapsedTime
        )
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        updatePreview(with: touches)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        updatePreview(with: touches)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        updatePreview(with: touches)
        dropPreview()
    }

    func didBegin(_ contact: SKPhysicsContact) {
        guard !gameOver else { return }

        guard
            let first = contact.bodyA.node as? VegitableSpritesNode,
            let second = contact.bodyB.node as? VegitableSpritesNode,
            first.parent != nil,
            second.parent != nil
        else { return }

        guard shouldMerge(first, second) else { return }

        registerRecentMergeContact(first: first, second: second, at: contact.contactPoint)

        guard mergeDetectionBoundsIntersect(first, second) else { return }
        enqueueMerge(first: first, second: second, at: contact.contactPoint)
    }

    private func buildWorld() {
        backgroundLayer.removeAllChildren()
        physicsLayer.removeAllChildren()

        let sideInset = max(size.width * 0.03, 10)
        groundY = size.height * 0.174
        let warningTarget = size.height * 0.83
        warningLineY = min(size.height * 0.93, max(groundY + 104, warningTarget))
        previewY = min(size.height * 0.97, warningLineY + max(34, size.height * 0.04))
        gameOverLineY = min(size.height * 0.99, previewY + max(18, size.height * 0.018))
        playRect = CGRect(
            x: sideInset,
            y: groundY,
            width: size.width - (sideInset * 2),
            height: warningLineY - groundY
        )

        buildBackground()
        buildWarningLine()
        buildBounds()
        updatePreviewPosition()
    }

    private func buildBackground() {
        if let image = BundleAsset.image(named: theme.gameplayBackdropResource, folder: .sprites) {
            let texture = SKTexture(image: image)
            let backdrop = SKSpriteNode(texture: texture)
            let scale = max(size.width / backdrop.size.width, size.height / backdrop.size.height)
            backdrop.setScale(scale)
            backdrop.position = CGPoint(x: size.width / 2, y: size.height / 2)
            backdrop.zPosition = 0
            backgroundLayer.addChild(backdrop)
        } else {
            let fallback = SKShapeNode(rectOf: size)
            fallback.position = CGPoint(x: size.width / 2, y: size.height / 2)
            fallback.fillColor = theme.boardFillColor
            fallback.strokeColor = .clear
            backgroundLayer.addChild(fallback)
        }

        let floorHeight = max(size.height * 0.12, 84)
        let floorRect = CGRect(
            x: 0,
            y: 0,
            width: size.width,
            height: groundY + floorHeight
        )
        let floor = SKShapeNode(rect: floorRect)
        floor.fillColor = theme.groundColor
        floor.strokeColor = .clear
        floor.zPosition = 1
        backgroundLayer.addChild(floor)

        let floorLip = SKShapeNode(
            rect: CGRect(
                x: 0,
                y: groundY - 3,
                width: size.width,
                height: 6
            )
        )
        floorLip.fillColor = theme.boardStrokeColor
        floorLip.strokeColor = .clear
        floorLip.alpha = 0.9
        floorLip.zPosition = 2
        backgroundLayer.addChild(floorLip)
    }

    private func buildWarningLine() {
        let haze = SKShapeNode(
            rect: CGRect(
                x: -2,
                y: warningLineY - 4,
                width: size.width + 4,
                height: 8
            )
        )
        haze.fillColor = SKColor(red: 0.94, green: 0.32, blue: 0.16, alpha: 0.12)
        haze.strokeColor = .clear
        haze.zPosition = 5
        backgroundLayer.addChild(haze)

        let line = SKShapeNode(
            rect: CGRect(
                x: -2,
                y: warningLineY - 1.5,
                width: size.width + 4,
                height: 3
            )
        )
        line.fillColor = SKColor(red: 0.94, green: 0.32, blue: 0.16, alpha: 0.88)
        line.strokeColor = .clear
        line.zPosition = 6
        backgroundLayer.addChild(line)
    }

    private func buildBounds() {
        let barrierThickness = PhysicsTuning.barrierThickness
        let floorY = groundY + 2

        let floor = SKNode()
        floor.physicsBody = SKPhysicsBody(
            rectangleOf: CGSize(
                width: playRect.width + (barrierThickness * 2),
                height: barrierThickness
            ),
            center: CGPoint(
                x: playRect.midX,
                y: floorY - (barrierThickness / 2)
            )
        )
        configureBoundary(floor.physicsBody)
        physicsLayer.addChild(floor)

        let left = SKNode()
        left.physicsBody = SKPhysicsBody(
            rectangleOf: CGSize(
                width: barrierThickness,
                height: size.height + barrierThickness
            ),
            center: CGPoint(
                x: playRect.minX + 1 - (barrierThickness / 2),
                y: size.height / 2
            )
        )
        configureBoundary(left.physicsBody)
        physicsLayer.addChild(left)

        let right = SKNode()
        right.physicsBody = SKPhysicsBody(
            rectangleOf: CGSize(
                width: barrierThickness,
                height: size.height + barrierThickness
            ),
            center: CGPoint(
                x: playRect.maxX - 1 + (barrierThickness / 2),
                y: size.height / 2
            )
        )
        configureBoundary(right.physicsBody)
        physicsLayer.addChild(right)
    }

    private func configureBoundary(_ body: SKPhysicsBody?) {
        body?.isDynamic = false
        body?.categoryBitMask = PhysicsCategory.bounds
        body?.collisionBitMask = PhysicsCategory.vegitableSprites
        body?.contactTestBitMask = 0
        body?.friction = PhysicsTuning.edgeGrip
        body?.restitution = PhysicsTuning.edgeBounce
    }

    private func updatePreview(with touches: Set<UITouch>) {
        guard !gameOver, let location = touches.first?.location(in: self), let preview = currentPreview else { return }

        currentPreviewX = min(
            max(location.x, playRect.minX + preview.layoutSize.width / 2),
            playRect.maxX - preview.layoutSize.width / 2
        )
        updatePreviewPosition()
    }

    private func updatePreviewPosition() {
        guard let currentPreview else { return }

        let halfWidth = currentPreview.layoutSize.width / 2
        currentPreview.position = CGPoint(
            x: min(max(currentPreviewX, playRect.minX + halfWidth), playRect.maxX - halfWidth),
            y: previewY
        )
    }

    private func dropPreview() {
        guard !gameOver, let preview = currentPreview else { return }

        preview.physicsBody = makePhysicsBody(for: preview)
        preview.physicsBody?.velocity = CGVector(dx: 0, dy: PhysicsTuning.dropLaunchVelocityY)
        preview.position.y = previewY - (preview.layoutSize.height * 0.42)
        currentPreview = nil
        currentPreviewX = preview.position.x
        nextSpawnDelay = PhysicsTuning.spawnPause
        beginMergeProbe(for: preview)

        AudioManager.shared.playEffect(.drop)
    }

    private func spawnPreview(force: Bool) {
        guard !gameOver else { return }
        guard force || currentPreview == nil else { return }

        let kind = nextPreviewKind()
        currentVegitableSpritesKind = kind

        let preview = makePreviewVegitableSprites(kind: kind)
        let halfWidth = preview.layoutSize.width / 2
        if currentPreviewX == 0 {
            currentPreviewX = size.width / 2
        }
        preview.position = CGPoint(
            x: min(max(currentPreviewX, playRect.minX + halfWidth), playRect.maxX - halfWidth),
            y: previewY
        )
        vegitableSpritesLayer.addChild(preview)
        currentPreview = preview
        onCurrentVegitableSpritesChanged?(kind)
    }

    private func makePreviewVegitableSprites(kind: VegitableSpritesKind) -> VegitableSpritesNode {
        let preview = VegitableSpritesNode(kind: kind, token: nextToken, diameter: vegitableSpritesDiameter(for: kind))
        nextToken += 1
        preview.alpha = 1
        preview.zPosition = 30
        return preview
    }

    private func randomSpawnKind() -> VegitableSpritesKind {
        VegitableSpritesKind.spawnPool.randomElement() ?? .tier0
    }

    private func nextPreviewKind() -> VegitableSpritesKind {
        debugDropChoice.vegitableKind ?? randomSpawnKind()
    }

    private func refreshPreviewForDebugSelectionIfNeeded() {
        guard !gameOver, let preview = currentPreview else { return }

        let previewPosition = preview.position
        preview.removeFromParent()

        let kind = nextPreviewKind()
        currentVegitableSpritesKind = kind

        let replacement = makePreviewVegitableSprites(kind: kind)
        replacement.position = previewPosition
        currentPreview = replacement
        vegitableSpritesLayer.addChild(replacement)
        onCurrentVegitableSpritesChanged?(kind)
    }

    private func registerRecentMergeContact(
        first: VegitableSpritesNode,
        second: VegitableSpritesNode,
        at point: CGPoint
    ) {
        let identifier = mergeIdentifier(for: first, and: second)
        recentMergeCandidates[identifier] = RecentMergeCandidate(
            identifier: identifier,
            firstToken: first.token,
            secondToken: second.token,
            point: point,
            expiresAt: elapsedTime + PhysicsTuning.recentContactLifetime
        )
    }

    private func enqueueMerge(first: VegitableSpritesNode, second: VegitableSpritesNode, at point: CGPoint? = nil) {
        let identifier = mergeIdentifier(for: first, and: second)
        guard queuedMergeIDs.insert(identifier).inserted else { return }
        mergeQueue.append(
            MergeRequest(
                identifier: identifier,
                first: first,
                second: second,
                point: point ?? CGPoint(
                    x: (first.position.x + second.position.x) / 2,
                    y: (first.position.y + second.position.y) / 2
                )
            )
        )
    }

    private func clampVegitableSpritesVelocities(_ activeNodes: [VegitableSpritesNode]) {
        for veg in activeNodes {
            guard let body = veg.physicsBody else { continue }
            let v = body.velocity
            let speed = hypot(v.dx, v.dy)
            if speed > PhysicsTuning.maxLinearSpeed {
                let s = PhysicsTuning.maxLinearSpeed / speed
                body.velocity = CGVector(dx: v.dx * s, dy: v.dy * s)
            }
            let av = body.angularVelocity
            if abs(av) > PhysicsTuning.maxAngularSpeed {
                body.angularVelocity = PhysicsTuning.maxAngularSpeed * (av > 0 ? 1 : -1)
            }
        }
    }

    private func enforceBoardContainment(_ activeNodes: [VegitableSpritesNode]) {
        let floorY = groundY + 2
        let leftWallX = playRect.minX + 1
        let rightWallX = playRect.maxX - 1
        let correctionTolerance = PhysicsTuning.containmentCorrectionTolerance

        for vegitableSprites in activeNodes {
            guard let body = vegitableSprites.physicsBody else { continue }
            if body.isResting || isNearZeroGameOverVelocity(body) { continue }

            let frame = containmentBounds(for: vegitableSprites)
            var correctedPosition = vegitableSprites.position
            var correctedVelocity = body.velocity
            var didCorrect = false

            let leftPenetration = leftWallX - frame.minX
            let rightPenetration = frame.maxX - rightWallX
            let floorPenetration = floorY - frame.minY

            if leftPenetration > correctionTolerance {
                correctedPosition.x += leftPenetration
                correctedVelocity.dx = max(0, correctedVelocity.dx)
                didCorrect = true
            } else if rightPenetration > correctionTolerance {
                correctedPosition.x -= rightPenetration
                correctedVelocity.dx = min(0, correctedVelocity.dx)
                didCorrect = true
            }

            if floorPenetration > correctionTolerance {
                correctedPosition.y += floorPenetration
                correctedVelocity.dy = max(0, correctedVelocity.dy)
                body.angularVelocity *= 0.85
                didCorrect = true
            }

            guard didCorrect else { continue }
            vegitableSprites.position = correctedPosition
            body.velocity = correctedVelocity
        }
    }

    private func processRecentMergeCandidates(activeNodesByToken: [Int: VegitableSpritesNode]) {
        guard !recentMergeCandidates.isEmpty else { return }

        let now = elapsedTime
        var remainingCandidates: [String: RecentMergeCandidate] = [:]

        for candidate in recentMergeCandidates.values {
            guard now <= candidate.expiresAt else { continue }
            guard !queuedMergeIDs.contains(candidate.identifier) else { continue }
            guard
                let first = activeNodesByToken[candidate.firstToken],
                let second = activeNodesByToken[candidate.secondToken],
                shouldMerge(first, second)
            else { continue }

            if mergeDetectionBoundsIntersect(first, second) {
                enqueueMerge(first: first, second: second, at: candidate.point)
                continue
            }

            remainingCandidates[candidate.identifier] = candidate
        }

        recentMergeCandidates = remainingCandidates
    }

    private func beginMergeProbe(for vegitableSprites: VegitableSpritesNode) {
        mergeProbeToken = vegitableSprites.token
        mergeProbeExpiresAt = elapsedTime + PhysicsTuning.mergeProbeLifetime
    }

    private func processMergeProbe(
        activeNodes: [VegitableSpritesNode],
        activeNodesByToken: [Int: VegitableSpritesNode]
    ) {
        guard let mergeProbeToken else { return }
        guard elapsedTime <= mergeProbeExpiresAt else {
            self.mergeProbeToken = nil
            return
        }
        guard let probe = activeNodesByToken[mergeProbeToken], !probe.isQueuedForMerge else {
            self.mergeProbeToken = nil
            return
        }

        let probeFrame = visibleFrame(for: probe).insetBy(
            dx: -PhysicsTuning.mergeVisibleFrameProbePadding,
            dy: -PhysicsTuning.mergeVisibleFrameProbePadding
        )

        for candidate in activeNodes where candidate.token != probe.token {
            guard shouldMerge(probe, candidate) else { continue }
            guard mergeDetectionBoundsIntersect(probe, candidate) else { continue }
            guard probeFrame.intersects(
                visibleFrame(for: candidate).insetBy(
                    dx: -PhysicsTuning.mergeVisibleFrameProbePadding,
                    dy: -PhysicsTuning.mergeVisibleFrameProbePadding
                )
            ) else { continue }
            enqueueMerge(first: probe, second: candidate)
            self.mergeProbeToken = nil
            return
        }
    }

    private func shouldMerge(_ first: VegitableSpritesNode, _ second: VegitableSpritesNode) -> Bool {
        if first.isQueuedForMerge || second.isQueuedForMerge {
            return false
        }

        if first.kind == .tierWild && second.kind == .tier10 {
            return false
        }

        if second.kind == .tierWild && first.kind == .tier10 {
            return false
        }

        if first.kind == .tierWild || second.kind == .tierWild {
            return true
        }

        return first.kind == second.kind && first.kind.mergeSuccessor != nil
    }

    private func processMergeQueue(activeNodes: [VegitableSpritesNode]) {
        guard !mergeQueue.isEmpty else { return }

        let requests = mergeQueue
        mergeQueue.removeAll()
        var shouldPlayMergeHaptic = false
        var shouldPlayMergeAudio = false
        var shouldPlayVictoryAudio = false

        for request in requests {
            queuedMergeIDs.remove(request.identifier)

            guard
                request.first.parent != nil,
                request.second.parent != nil,
                !request.first.isQueuedForMerge,
                !request.second.isQueuedForMerge
            else { continue }

            let result = performMerge(
                first: request.first,
                second: request.second,
                at: request.point,
                activeNodes: activeNodes
            )
            shouldPlayMergeHaptic = shouldPlayMergeHaptic || result.didMerge
            shouldPlayMergeAudio = shouldPlayMergeAudio || result.playedMergeAudio
            shouldPlayVictoryAudio = shouldPlayVictoryAudio || result.playedVictoryAudio
        }

        if isHapticsEnabled, shouldPlayMergeHaptic {
            HapticsManager.shared.playMerge(isSquash: shouldPlayVictoryAudio)
        }

        if shouldPlayVictoryAudio {
            AudioManager.shared.playEffect(.victory)
        } else if shouldPlayMergeAudio {
            AudioManager.shared.playEffect(.merge)
        }
    }

    @discardableResult
    private func performMerge(
        first: VegitableSpritesNode,
        second: VegitableSpritesNode,
        at point: CGPoint,
        activeNodes: [VegitableSpritesNode]
    ) -> (didMerge: Bool, playedMergeAudio: Bool, playedVictoryAudio: Bool) {
        let resultKind: VegitableSpritesKind
        let mergedDX =
            ((first.physicsBody?.velocity.dx ?? 0) + (second.physicsBody?.velocity.dx ?? 0))
            * PhysicsTuning.mergeHorizontalBlend
        let mergedDY =
            ((first.physicsBody?.velocity.dy ?? 0) + (second.physicsBody?.velocity.dy ?? 0))
            * PhysicsTuning.mergeVerticalBlend
        let mergedVelocity = CGVector(
            dx: mergedDX,
            dy: max(PhysicsTuning.mergeRise, mergedDY + PhysicsTuning.mergeRise)
        )

        if first.kind == .tierWild || second.kind == .tierWild {
            let anchor = first.kind == .tierWild ? second.kind : first.kind
            guard let merged = anchor.mergeSuccessor else { return (false, false, false) }
            resultKind = merged
        } else {
            guard let merged = first.kind.mergeSuccessor else { return (false, false, false) }
            resultKind = merged
        }

        first.isQueuedForMerge = true
        second.isQueuedForMerge = true
        first.physicsBody = nil
        second.physicsBody = nil

        let burst = makeBurst(at: point)
        effectsLayer.addChild(burst)

        score += resultKind.mergeScore

        first.removeFromParent()
        second.removeFromParent()

        let mergedPosition = CGPoint(
            x: point.x,
            y: point.y + (vegitableSpritesDiameter(for: resultKind) * PhysicsTuning.mergeLift)
        )
        let mergedVegitableSprites = spawnDynamicVegitableSprites(kind: resultKind, at: mergedPosition)
        mergedVegitableSprites.physicsBody?.velocity = CGVector(
            dx: mergedVelocity.dx,
            dy: max(PhysicsTuning.mergeSpawnVelocityY, mergedVelocity.dy)
        )
        mergedVegitableSprites.physicsBody?.applyImpulse(CGVector(dx: 0, dy: PhysicsTuning.mergeKick))
        beginMergeProbe(for: mergedVegitableSprites)
        applyMergePop(around: mergedPosition, mergedVegitableSprites: mergedVegitableSprites, activeNodes: activeNodes)
        mergedVegitableSprites.run(mergePulseAction)
        if resultKind == .tier10 {
            runSquashes += 1
        }
        return (true, resultKind != .tier10, resultKind == .tier10)
    }

    private func spawnDynamicVegitableSprites(
        kind: VegitableSpritesKind,
        at point: CGPoint,
        hasEnteredPlayfield: Bool = true
    ) -> VegitableSpritesNode {
        let vegitableSprites = VegitableSpritesNode(kind: kind, token: nextToken, diameter: vegitableSpritesDiameter(for: kind))
        nextToken += 1
        vegitableSprites.position = point
        vegitableSprites.hasEnteredPlayfield = hasEnteredPlayfield
        vegitableSprites.physicsBody = makePhysicsBody(for: vegitableSprites)
        vegitableSpritesLayer.addChild(vegitableSprites)
        return vegitableSprites
    }

    private func shiftActiveVegitableSpritesVertically(by deltaY: CGFloat) {
        guard deltaY != 0 else { return }

        for vegitableSprites in activeVegitableSpritesNodes() {
            let halfWidth = vegitableSprites.layoutSize.width / 2
            let halfHeight = vegitableSprites.layoutSize.height / 2
            vegitableSprites.position = CGPoint(
                x: min(max(vegitableSprites.position.x, playRect.minX + halfWidth), playRect.maxX - halfWidth),
                y: max(groundY + halfHeight, vegitableSprites.position.y + deltaY)
            )
        }
    }

    private func makePhysicsBody(for vegitableSprites: VegitableSpritesNode) -> SKPhysicsBody {
        let renderedSize = CGSize(
            width: vegitableSprites.layoutSize.width * abs(vegitableSprites.xScale),
            height: vegitableSprites.layoutSize.height * abs(vegitableSprites.yScale)
        )
        let cacheKey =
            "\(vegitableSprites.kind.rawValue):\(Int(renderedSize.width.rounded())):\(Int(renderedSize.height.rounded()))"

        if let cached = physicsBodyCache[cacheKey]?.copy() as? SKPhysicsBody {
            return cached
        }

        let body = outlinedPhysicsBody(for: vegitableSprites, renderedSize: renderedSize)
        configurePhysicsBody(body, for: vegitableSprites.kind)
        physicsBodyCache[cacheKey] = body
        return physicsBodyCache[cacheKey]?.copy() as? SKPhysicsBody ?? body
    }

    private func preloadPhysicsBodies() {
        for kind in VegitableSpritesKind.allCases {
            let probe = VegitableSpritesNode(
                kind: kind,
                token: -kind.tierIndex - 1,
                diameter: vegitableSpritesDiameter(for: kind)
            )
            _ = makePhysicsBody(for: probe)
        }
    }

    private func outlinedPhysicsBody(for vegitableSprites: VegitableSpritesNode, renderedSize size: CGSize) -> SKPhysicsBody {
        guard size.width > 1, size.height > 1 else {
            return SKPhysicsBody(circleOfRadius: 1)
        }

        let s = PhysicsTuning.physicsOutlineScale
        let physicsSize = CGSize(width: size.width * s, height: size.height * s)

        if let texture = vegitableSprites.textureForPhysics {
            let body = SKPhysicsBody(texture: texture, size: physicsSize)
            if body.area > 0 { return body }
        }

        let radius = min(size.width, size.height) / 2 * s
        return SKPhysicsBody(circleOfRadius: max(radius, 1))
    }

    private func configurePhysicsBody(_ body: SKPhysicsBody, for kind: VegitableSpritesKind) {
        body.allowsRotation = true
        body.mass = massScaledByArea(for: kind, colliderArea: max(body.area, 1))
        body.restitution = PhysicsTuning.vegitableSpritesRestitution
        body.friction = PhysicsTuning.vegitableSpritesFriction
        body.linearDamping = PhysicsTuning.vegitableSpritesLinearDamping
        body.angularDamping = PhysicsTuning.vegitableSpritesAngularDamping
        body.usesPreciseCollisionDetection = kind.tierIndex <= 2 || kind == .tierWild
        body.categoryBitMask = PhysicsCategory.vegitableSprites
        body.collisionBitMask = PhysicsCategory.vegitableSprites | PhysicsCategory.bounds
        body.contactTestBitMask = PhysicsCategory.vegitableSprites
    }

    private func massScaledByArea(for kind: VegitableSpritesKind, colliderArea area: CGFloat) -> CGFloat {
        let referenceRadius = vegitableSpritesDiameter(for: .tier0) / 2
        let referenceArea = CGFloat.pi * referenceRadius * referenceRadius
        let normalizedArea = max(1, area / max(referenceArea, 1))
        let areaMass = pow(normalizedArea, PhysicsTuning.areaCurve)

        return PhysicsTuning.baseBodyMass * areaMass * kind.densityMultiplier
    }

    private func applyMergePop(
        around origin: CGPoint,
        mergedVegitableSprites: VegitableSpritesNode,
        activeNodes: [VegitableSpritesNode]
    ) {
        let influenceRadius = max(mergedVegitableSprites.layoutSize.width, mergedVegitableSprites.layoutSize.height) * PhysicsTuning.shockwaveRadiusMultiplier
        let influenceRadiusSquared = influenceRadius * influenceRadius
        var affectedCount = 0

        for vegitableSprites in activeNodes where vegitableSprites !== mergedVegitableSprites {
            let dx = vegitableSprites.position.x - origin.x
            let dy = vegitableSprites.position.y - origin.y
            let distanceSquared = (dx * dx) + (dy * dy)

            guard distanceSquared > 0, distanceSquared < influenceRadiusSquared else { continue }

            let distance = sqrt(distanceSquared)
            affectedCount += 1

            let falloff = 1 - (distance / influenceRadius)
            let impulse = PhysicsTuning.shockwaveImpulse * falloff
            let unitX = dx / distance
            let unitY = dy / distance
            vegitableSprites.physicsBody?.applyImpulse(
                CGVector(
                    dx: unitX * impulse,
                    dy: max(PhysicsTuning.shockwaveLiftFloor, unitY) * impulse
                )
            )

            if affectedCount >= PhysicsTuning.maxShockwaveTargets {
                break
            }
        }
    }

    private func updateGameOverState(activeNodes: [VegitableSpritesNode]) {
        let trackedVegitableSprites = activeNodes.filter { vegitableSprites in
            if visibleFrame(for: vegitableSprites).minY <= warningLineY {
                vegitableSprites.hasEnteredPlayfield = true
            }
            return vegitableSprites.hasEnteredPlayfield
        }

        let hasSettledOverflow = trackedVegitableSprites.contains { vegitableSprites in
            let frame = visibleFrame(for: vegitableSprites)
            guard frame.maxY > gameOverLineY else { return false }
            guard let body = vegitableSprites.physicsBody else { return true }
            return body.isResting || isNearZeroGameOverVelocity(body)
        }

        guard hasSettledOverflow else {
            gameOverThreatStartTime = nil
            return
        }

        if let gameOverThreatStartTime {
            guard elapsedTime - gameOverThreatStartTime >= PhysicsTuning.gameOverHoldDuration else { return }
            endGame()
            return
        }

        gameOverThreatStartTime = elapsedTime
    }

    private func isNearZeroGameOverVelocity(_ body: SKPhysicsBody) -> Bool {
        let speed = hypot(body.velocity.dx, body.velocity.dy)
        return speed < PhysicsTuning.gameOverNearZeroSpeed
            && abs(body.angularVelocity) < PhysicsTuning.gameOverNearZeroAngularSpeed
    }

    private func endGame() {
        guard !gameOver else { return }

        gameOver = true
        currentPreview?.removeFromParent()
        currentPreview = nil
        physicsWorld.speed = 0

        AudioManager.shared.playEffect(.gameOver)
        if isHapticsEnabled {
            HapticsManager.shared.playGameOver()
        }
        onGameOver?(score, runSquashes)
    }

    private func reportElapsedTimeIfNeeded(force: Bool = false) {
        let wholeSeconds = Int(elapsedTime.rounded(.down))
        guard force || wholeSeconds != lastReportedElapsedSecond else { return }
        lastReportedElapsedSecond = wholeSeconds
        onElapsedTimeChanged?(elapsedTime)
    }

    private func restore(from snapshot: GameSnapshot) {
        theme = snapshot.theme
        buildWorld()

        vegitableSpritesLayer.removeAllChildren()
        score = snapshot.score
        runSquashes = snapshot.runSquashes
        didUseShakeUp = snapshot.didUseShakeUp
        elapsedTime = snapshot.elapsedTime
        gameOverThreatStartTime = nil
        recentMergeCandidates.removeAll()
        mergeProbeToken = nil
        mergeProbeExpiresAt = 0
        reportElapsedTimeIfNeeded(force: true)

        for item in snapshot.activeVegitableSprites {
            let vegitableSprites = spawnDynamicVegitableSprites(
                kind: item.kind,
                at: CGPoint(x: item.x, y: item.y),
                hasEnteredPlayfield: item.hasEnteredPlayfield
            )
            vegitableSprites.zRotation = item.rotation
            vegitableSprites.physicsBody?.velocity = CGVector(dx: item.dx, dy: item.dy)
            vegitableSprites.physicsBody?.angularVelocity = item.angularVelocity
        }

        currentVegitableSpritesKind = snapshot.currentVegitableSprites
        currentPreviewX = snapshot.currentVegitableSpritesX
        let preview = makePreviewVegitableSprites(kind: snapshot.currentVegitableSprites)
        vegitableSpritesLayer.addChild(preview)
        currentPreview = preview
        onCurrentVegitableSpritesChanged?(snapshot.currentVegitableSprites)
        updatePreviewPosition()
    }

    private func activeVegitableSpritesNodes() -> [VegitableSpritesNode] {
        vegitableSpritesLayer.children
            .compactMap { $0 as? VegitableSpritesNode }
            .filter { $0.physicsBody != nil }
    }

    private func activeNode(token: Int) -> VegitableSpritesNode? {
        activeVegitableSpritesNodes().first { $0.token == token }
    }

    private func visibleFrame(for vegitableSprites: VegitableSpritesNode) -> CGRect {
        let size = scaledLayoutSize(for: vegitableSprites)
        let radius = max(hypot(size.width, size.height) / 2, 1)
        return CGRect(
            x: vegitableSprites.position.x - radius,
            y: vegitableSprites.position.y - radius,
            width: radius * 2,
            height: radius * 2
        )
    }

    private func mergeDetectionBoundsIntersect(_ first: VegitableSpritesNode, _ second: VegitableSpritesNode) -> Bool {
        mergeDetectionBounds(for: first).intersects(mergeDetectionBounds(for: second))
    }

    private func mergeIdentifier(for first: VegitableSpritesNode, and second: VegitableSpritesNode) -> String {
        [first.token, second.token]
            .sorted()
            .map(String.init)
            .joined(separator: ":")
    }

    private func mergeDetectionBounds(for vegitableSprites: VegitableSpritesNode) -> CGRect {
        detectionBounds(
            for: vegitableSprites,
            scale: PhysicsTuning.physicsOutlineScale * PhysicsTuning.mergeDetectionScaleMultiplier
        )
    }

    private func containmentBounds(for vegitableSprites: VegitableSpritesNode) -> CGRect {
        detectionBounds(for: vegitableSprites, scale: PhysicsTuning.physicsOutlineScale)
    }

    private func detectionBounds(for vegitableSprites: VegitableSpritesNode, scale: CGFloat) -> CGRect {
        let size = scaledLayoutSize(for: vegitableSprites)
        let horizontalPadding = scale > PhysicsTuning.physicsOutlineScale
            ? PhysicsTuning.mergeDetectionHorizontalPadding
            : 0
        let verticalPadding = scale > PhysicsTuning.physicsOutlineScale
            ? PhysicsTuning.mergeDetectionVerticalPadding
            : 0
        let detectionSize = CGSize(
            width: (size.width * scale) + (horizontalPadding * 2),
            height: (size.height * scale) + (verticalPadding * 2)
        )

        return CGRect(
            x: vegitableSprites.position.x - (detectionSize.width / 2),
            y: vegitableSprites.position.y - (detectionSize.height / 2),
            width: detectionSize.width,
            height: detectionSize.height
        )
    }

    private func scaledLayoutSize(for vegitableSprites: VegitableSpritesNode) -> CGSize {
        CGSize(
            width: vegitableSprites.layoutSize.width * abs(vegitableSprites.xScale),
            height: vegitableSprites.layoutSize.height * abs(vegitableSprites.yScale)
        )
    }

    private func makeBurst(at point: CGPoint) -> SKNode {
        let glow = SKShapeNode(circleOfRadius: 16)
        glow.position = point
        glow.zPosition = 40
        glow.fillColor = SKColor(red: 1.0, green: 0.83, blue: 0.34, alpha: 0.28)
        glow.strokeColor = SKColor(red: 1.0, green: 0.56, blue: 0.18, alpha: 0.58)
        glow.lineWidth = 2
        glow.run(burstGlowAction)
        return glow
    }

    private func vegitableSpritesDiameter(for kind: VegitableSpritesKind) -> CGFloat {
        let baseDiameter = kind.diameter(forSceneHeight: size.height) * PhysicsTuning.boardScale
        let idiomScale: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? PhysicsTuning.tabletScale : 1
        return baseDiameter * idiomScale * PhysicsTuning.spriteScaleMultiplier
    }
}
