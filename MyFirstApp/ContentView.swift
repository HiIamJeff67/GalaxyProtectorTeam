//
//  ContentView.swift
//  MyFirstApp
//
//  Created by HiIamJeff on 2025/9/17.
//

import SwiftUI
import Combine

// MARK: - Data Models

struct Enemy: Identifiable, Hashable {
    let id = UUID()
    var position: CGPoint
    var speed: CGFloat // points per second downward
    var radius: CGFloat = 16
}

struct Bullet: Identifiable, Hashable {
    let id = UUID()
    var position: CGPoint
    var speed: CGFloat // magnitude points per second
    var angle: CGFloat // radians, 0 = straight up, + right, - left (relative to vertical up)
    var size: CGSize = CGSize(width: 4, height: 10)
}

// MARK: - Game Model

@MainActor
final class GameModel: ObservableObject {
    // Published game state
    @Published var gameSize: CGSize = .zero
    @Published var playerX: CGFloat = 0
    @Published var targetX: CGFloat = 0 // 目標位置（只在迴圈中慢慢靠近）
    @Published var bullets: [Bullet] = []
    @Published var enemies: [Enemy] = []
    @Published var score: Int = 0
    
    // Player HP
    @Published var lives: Int = 5
    let maxLives: Int = 5
    @Published var isGameOver: Bool = false
    
    // Configuration
    let maxScore = 999
    let playerYInset: CGFloat = 50
    let playerMoveSpeed: CGFloat = 480 // 戰機水平移動速度（點/秒）
    let edgePadding: CGFloat = 20      // 左右邊界內縮，避免出界
    let bulletSpeed: CGFloat = 360     // pts/sec upwards
    let enemyBaseSpeed: CGFloat = 120  // pts/sec downwards
    let enemySpawnInterval: TimeInterval = 0.9
    let updateFPS: Double = 60.0
    
    // Tasks
    private var updateTask: Task<Void, Never>?
    private var spawnTask: Task<Void, Never>?
    private var fireTask: Task<Void, Never>?
    
    // Lifecycle
    func startIfNeeded() {
        guard !isGameOver, updateTask == nil, spawnTask == nil, fireTask == nil else { return }
        startLoops()
    }
    
    func stop() {
        updateTask?.cancel()
        spawnTask?.cancel()
        fireTask?.cancel()
        updateTask = nil
        spawnTask = nil
        fireTask = nil
    }
    
    func reset() {
        stop()
        bullets.removeAll()
        enemies.removeAll()
        score = 0
        lives = maxLives
        isGameOver = false
        // Center the player horizontally
        playerX = max(edgePadding, min(gameSize.width - edgePadding, gameSize.width / 2))
        targetX = playerX
        startLoops()
    }
    
    func updateGameSize(_ size: CGSize) {
        gameSize = size
        if playerX == 0 {
            let center = max(edgePadding, min(size.width - edgePadding, size.width / 2))
            playerX = center
            targetX = center
        } else {
            // 尺寸改變時，修正 targetX 與 playerX 不要超出邊界
            playerX = max(edgePadding, min(size.width - edgePadding, playerX))
            targetX = max(edgePadding, min(size.width - edgePadding, targetX))
        }
    }
    
    func setTargetX(_ x: CGFloat) {
        // 只更新目標，不直接瞬移
        guard gameSize.width > 0 else { return }
        targetX = max(edgePadding, min(gameSize.width - edgePadding, x))
    }
    
    // MARK: - Loops
    
    private func startLoops() {
        // Update / physics loop ~60 FPS
        updateTask = Task { @MainActor in
            let clock = ContinuousClock()
            var last = clock.now
            while !Task.isCancelled {
                let now = clock.now
                let delta: Duration = now - last
                last = now
                let comps = delta.components
                let dt = Double(comps.seconds) + Double(comps.attoseconds) / 1e18
                self.stepSimulation(deltaTime: max(0, dt))
                try? await Task.sleep(for: .milliseconds(Int(1000.0 / updateFPS)))
            }
        }
        
        // Enemy spawn loop
        spawnTask = Task { @MainActor in
            while !Task.isCancelled {
                self.spawnEnemy()
                try? await Task.sleep(for: .seconds(enemySpawnInterval))
            }
        }
        
        // Auto fire loop (interval scales with score)
        fireTask = Task { @MainActor in
            while !Task.isCancelled {
                self.fireBullet()
                let interval = self.currentFireInterval(for: self.score)
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }
    
    // MARK: - Game Actions
    
    private func spawnEnemy() {
        guard !isGameOver, gameSize.width > 0, gameSize.height > 0 else { return }
        let x = CGFloat.random(in: edgePadding...(gameSize.width - edgePadding))
        let speedJitter: CGFloat = CGFloat.random(in: -20...40)
        let enemy = Enemy(position: CGPoint(x: x, y: -20),
                          speed: max(60, enemyBaseSpeed + speedJitter),
                          radius: 18)
        enemies.append(enemy)
    }
    
    // Fire bullets in a compact, inside-out fan pattern depending on score
    private func fireBullet() {
        guard !isGameOver, gameSize.width > 0, gameSize.height > 0 else { return }
        let startY = max(0, gameSize.height - playerYInset - 16)
        
        let count = bulletsPerShot(for: score)
        let stepDeg: CGFloat = 6 // 每層 6 度，5 發時最外層 ±12 度，總幅度約 24 度
        let step = stepDeg * .pi / 180
        
        let angles: [CGFloat]
        if count == 1 {
            // 1 發：正中間
            angles = [0]
        } else if count % 2 == 1 {
            // 奇數：包含中間，再對稱往外加
            let pairs = (count - 1) / 2
            var arr: [CGFloat] = [0]
            for i in 1...pairs {
                arr.append(-CGFloat(i) * step)
                arr.append(+CGFloat(i) * step)
            }
            angles = arr
        } else {
            // 偶數：不含中間，從最內層 ±step 開始往外 ±2step...
            let pairs = count / 2
            var arr: [CGFloat] = []
            for i in 1...pairs {
                arr.append(-CGFloat(i) * step)
                arr.append(+CGFloat(i) * step)
            }
            angles = arr
        }
        
        for angle in angles {
            let bullet = Bullet(position: CGPoint(x: playerX, y: startY),
                                speed: bulletSpeed,
                                angle: angle,
                                size: CGSize(width: 4, height: 12))
            bullets.append(bullet)
        }
    }
    
    private func clampScore() {
        if score > maxScore { score = maxScore }
        if score < 0 { score = 0 }
    }
    
    // MARK: - Simulation
    
    private func stepSimulation(deltaTime dt: Double) {
        guard dt > 0 else { return }
        let dtCG = CGFloat(dt)
        
        // Move player toward targetX smoothly
        if gameSize.width > 0 {
            let maxStep = playerMoveSpeed * dtCG
            let dx = targetX - playerX
            if abs(dx) <= maxStep {
                playerX = targetX
            } else {
                playerX += maxStep * (dx > 0 ? 1 : -1)
            }
            playerX = max(edgePadding, min(gameSize.width - edgePadding, playerX))
        }
        
        // Move bullets with angle (0 = straight up)
        for i in bullets.indices {
            let a = bullets[i].angle
            let v = bullets[i].speed
            // Coordinate: y grows downward; straight up means dy negative
            let dx = sin(a) * v * dtCG
            let dy = -cos(a) * v * dtCG
            bullets[i].position.x += dx
            bullets[i].position.y += dy
        }
        // Remove off-screen bullets
        bullets.removeAll {
            $0.position.y + $0.size.height < -30 ||
            $0.position.y - $0.size.height > gameSize.height + 30 ||
            $0.position.x < -30 || $0.position.x > gameSize.width + 30
        }
        
        // Move enemies downwards
        for i in enemies.indices {
            enemies[i].position.y += enemies[i].speed * dtCG
        }
        // Remove enemies that passed the bottom and apply life damage
        if !enemies.isEmpty {
            let before = enemies.count
            enemies.removeAll { $0.position.y - $0.radius > gameSize.height + 40 }
            let removed = before - enemies.count
            if removed > 0 {
                applyDamage(removed)
            }
        }
        
        // Collision detection
        resolveCollisions()
        
        // Check game over
        if lives <= 0 && !isGameOver {
            isGameOver = true
            stop()
        }
    }
    
    private func resolveCollisions() {
        guard !bullets.isEmpty, !enemies.isEmpty else { return }
        
        var bulletsToRemove = Set<UUID>()
        var enemiesToRemove = Set<UUID>()
        
        for bullet in bullets {
            for enemy in enemies {
                let dx = bullet.position.x - enemy.position.x
                let dy = bullet.position.y - enemy.position.y
                // Treat bullet as small circle radius
                let bulletRadius: CGFloat = max(bullet.size.width, bullet.size.height) * 0.5
                let minDist = bulletRadius + enemy.radius
                if (dx * dx + dy * dy) <= (minDist * minDist) {
                    bulletsToRemove.insert(bullet.id)
                    enemiesToRemove.insert(enemy.id)
                }
            }
        }
        
        if !bulletsToRemove.isEmpty {
            bullets.removeAll { bulletsToRemove.contains($0.id) }
        }
        if !enemiesToRemove.isEmpty {
            enemies.removeAll { enemiesToRemove.contains($0.id) }
            // Increase score by number of enemies removed
            score += enemiesToRemove.count
            clampScore()
        }
    }
    
    // MARK: - Player state helpers
    
    private func applyDamage(_ amount: Int) {
        lives = max(0, lives - amount)
    }
    
    private func currentFireInterval(for score: Int) -> TimeInterval {
        // Base 1.0s, every +20 score faster by 0.1s, clamp to 0.2s
        let steps = max(0, score / 20)
        let interval = 1.0 - 0.1 * Double(steps)
        return max(0.2, interval)
    }
    
    private func bulletsPerShot(for score: Int) -> Int {
        // 1 normally; at 100 => 2, 200 => 3, 300 => 4, 400+ => 5 (cap)
        let extra = max(0, score / 100) // 0..n
        return min(1 + extra, 5)
    }
}

// MARK: - View

struct ContentView: View {
    @StateObject private var model = GameModel()
    
    // 視覺尺寸設定
    private let fighterSize = CGSize(width: 56, height: 40) // 可依圖片比例微調
    private let ufoSizeScale: CGFloat = 2.2 // 將 enemy.radius 放大為貼圖尺寸
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Background back to plain black
                Image("Background")
                    .resizable()
                    .scaledToFill()
                    .edgesIgnoringSafeArea(.all)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
                    .opacity(1.0)
                
                // Score (top-left)
                VStack {
                    HStack {
                        Text("Score: \(model.score)")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(8)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Spacer()
                    }
                    Spacer()
                }
                .padding([.top, .leading], 12)
                
                // Lives (top-right)
                VStack {
                    HStack {
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(0..<model.maxLives, id: \.self) { i in
                                Image(systemName: i < model.lives ? "heart.fill" : "heart")
                                    .foregroundStyle(i < model.lives ? Color.red : Color.red.opacity(0.35))
                                    .font(.system(size: 16, weight: .semibold))
                            }
                        }
                        .padding(8)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    Spacer()
                }
                .padding([.top, .trailing], 12)
                
                // Enemies (use ufo image)
                ForEach(model.enemies) { enemy in
                    Image("UFO")
                        .resizable()
                        .renderingMode(.original)
                        .frame(width: enemy.radius * ufoSizeScale, height: enemy.radius * ufoSizeScale)
                        .position(enemy.position)
                        .shadow(color: .white, radius: 4, x: 0, y: 2)
                }
                
                // Bullets
                ForEach(model.bullets) { bullet in
                    Rectangle()
                        .fill(Color.yellow)
                        .frame(width: bullet.size.width, height: bullet.size.height)
                        .rotationEffect(.radians(bullet.angle)) // 讓外觀跟方向一致
                        .position(bullet.position)
                        .shadow(color: .yellow.opacity(0.6), radius: 3, x: 0, y: 1)
                }
                
                // Player (use fighter image)
                Image("Fighter")
                    .resizable()
                    .renderingMode(.original)
                    .frame(width: fighterSize.width, height: fighterSize.height)
                    .shadow(color: .cyan.opacity(0.6), radius: 6, x: 0, y: 2)
                    .position(x: model.playerX, y: max(0, geo.size.height - model.playerYInset))
                
                // Reset button (bottom-left)
                VStack {
                    Spacer()
                    HStack {
                        Button {
                            model.reset()
                        } label: {
                            Text(model.isGameOver ? "Reset (Game Over)" : "Reset")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color.blue.opacity(0.8))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }
                }
                .padding([.bottom, .leading], 16)
                .zIndex(1)
                
                // Game Over overlay (always centered)
                if model.isGameOver {
                    VStack(spacing: 12) {
                        Text("Game Over")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Score: \(model.score)")
                            .font(.system(size: 20, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                        Button {
                            model.reset()
                        } label: {
                            Text("Play Again")
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(Color.green.opacity(0.85))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(24)
                    .background(Color.black.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .zIndex(2)
                }
                
                // Drag/tap overlay to set targetX (not instant move)
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(dragGesture(for: geo.size))
                    .allowsHitTesting(!model.isGameOver)
                    .zIndex(0)
            }
            .onAppear {
                model.updateGameSize(geo.size)
                model.startIfNeeded()
            }
            // React to size changes without using onChange
            .task(id: geo.size) {
                model.updateGameSize(geo.size)
            }
            .onDisappear {
                model.stop()
            }
        }
    }
    
    private func dragGesture(for size: CGSize) -> some Gesture {
        // 輕點或拖曳都只設定目標 X，讓戰機平滑移動
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                model.setTargetX(value.location.x)
            }
            .onEnded { value in
                model.setTargetX(value.location.x)
            }
    }
}

#Preview {
    ContentView()
}
