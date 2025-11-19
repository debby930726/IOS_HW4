import SwiftUI
import Combine
import AVFoundation

@Observable
class GameModel {
    // Game constants
    let shooterSize: CGSize = .init(width: 60, height: 60)
    let ballRadius: CGFloat = 10
    let keeperSize: CGSize = .init(width: 100, height: 20)
    let goalHeight: CGFloat = 30
    let shotSpeed: CGFloat = 420
    let keeperSpeed: CGFloat = 140
    let speedIncreasePerGoal: CGFloat = 0.06
    let maxSpeedMultiplier: CGFloat = 2.5
    let winningScore: Int = 10
    
    // Game state
    enum GameState {
        case start
        case playing
        case won
    }
    
    var gameState: GameState = .start
    var score: Int = 0
    var shooterPosition: CGPoint = .zero
    var ballPosition: CGPoint? = nil
    var ballVelocity: CGPoint = .zero
    var isShooting: Bool = false
    var keeperX: CGFloat = 0
    var keeperDirection: CGFloat = 1
    var obstacles: [Obstacle] = []
    var lastUpdateTime: Date = .now
    
    // Banners
    var showGoalBanner: Bool = false
    var showBlockedBanner: Bool = false
    var showStolenBanner: Bool = false
    
    // Timer
    var elapsedTime: TimeInterval = 0
    var gameTimer: Timer?
    
    struct Obstacle: Identifiable {
        let id = UUID()
        var x: CGFloat
        var y: CGFloat
        var size: CGSize
        var speed: CGFloat
    }
    
    func startNewGame() {
        score = 0
        isShooting = false
        ballPosition = nil
        ballVelocity = .zero
        keeperX = 0
        keeperDirection = 1
        showGoalBanner = false
        showBlockedBanner = false
        showStolenBanner = false
        lastUpdateTime = .now
        shooterPosition = .zero
        obstacles = []
        elapsedTime = 0
        startGameTimer()
    }
    
    func startGameTimer() {
        gameTimer?.invalidate()
        gameTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, self.gameState == .playing else { return }
            self.elapsedTime += 0.1
        }
    }
    
    func stopGameTimer() {
        gameTimer?.invalidate()
        gameTimer = nil
    }
    
    func currentSpeedMultiplier() -> CGFloat {
        let raw = 1.0 + speedIncreasePerGoal * CGFloat(score)
        return min(raw, maxSpeedMultiplier)
    }
    
    func makeObstacles(in playRect: CGRect, keeperY: CGFloat) -> [Obstacle] {
        var result: [Obstacle] = []
        let bottomY = playRect.maxY - 80
        let topY = keeperY + 60
        guard bottomY > topY else { return result }
        
        let lanes = 4
        let dy = (bottomY - topY) / CGFloat(lanes + 1)
        let widths: [CGFloat] = [140, 100, 160, 120]
        let heights: [CGFloat] = [16, 16, 16, 16]
        let speeds: [CGFloat] = [100, -160, 140, -120]
        
        for i in 0..<lanes {
            let y = topY + dy * CGFloat(i + 1)
            let w = widths[i % widths.count]
            let h = heights[i % heights.count]
            let speed = speeds[i % speeds.count]
            let startX = i % 2 == 0 ? playRect.minX + w/2 + 10 : playRect.maxX - w/2 - 10
            result.append(Obstacle(x: startX, y: y, size: CGSize(width: w, height: h), speed: speed))
        }
        return result
    }
    
    func showGoal() {
        showBlockedBanner = false
        showStolenBanner = false
        showGoalBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            self.showGoalBanner = false
        }
    }
    
    func showBlocked() {
        showGoalBanner = false
        showStolenBanner = false
        showBlockedBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            self.showBlockedBanner = false
        }
    }
    
    func showStolen() {
        showGoalBanner = false
        showBlockedBanner = false
        showStolenBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            self.showStolenBanner = false
        }
    }
    
    deinit {
        stopGameTimer()
    }
}

// Audio Manager
class AudioManager {
    static let shared = AudioManager()
    private var bgmPlayer: AVAudioPlayer?
    
    func playBackgroundMusic() {
        guard let url = Bundle.main.url(forResource: "bgm", withExtension: "mp3") else {
            print("BGM file not found")
            return
        }
        do {
            bgmPlayer = try AVAudioPlayer(contentsOf: url)
            bgmPlayer?.numberOfLoops = -1
            bgmPlayer?.volume = 0.3
            bgmPlayer?.play()
        } catch {
            print("Failed to play background music: \(error)")
        }
    }
    
    func stopBackgroundMusic() {
        bgmPlayer?.stop()
    }
}

// Main Content View
struct ContentView: View {
    @State private var gameModel = GameModel()
    @State private var showingGameScreen = false
    @State private var showingWinScreen = false
    
    var body: some View {
        ZStack {
            startScreen
        }
        .fullScreenCover(isPresented: $showingGameScreen) {
            GameScreenView()
                .environment(gameModel)
                .onDisappear {
                    if gameModel.score >= gameModel.winningScore {
                        showingWinScreen = true
                    }
                }
        }
        .sheet(isPresented: $showingWinScreen) {
            WinScreenView(onReplay: {
                showingWinScreen = false
                gameModel.startNewGame()
                gameModel.gameState = .playing
                showingGameScreen = true
            }, onBackToStart: {
                showingWinScreen = false
                gameModel.gameState = .start
            })
            .environment(gameModel)
        }
        .onAppear {
            AudioManager.shared.playBackgroundMusic()
        }
    }
    
    private var startScreen: some View {
        ZStack {
            Image("wallpaper")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
            
            Color.black.opacity(0.25)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                Text("Reo的射門訓練")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                    .shadow(radius: 4)
                
                Text("目標：進 10 球就成功！！！")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.95))
                    .shadow(radius: 2)
                
                Button {
                    gameModel.startNewGame()
                    gameModel.gameState = .playing
                    showingGameScreen = true
                } label: {
                    Text("開始訓練")
                        .font(.title2.bold())
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.9), lineWidth: 2))
                        .foregroundStyle(.white)
                        .shadow(radius: 3)
                }
            }
            .padding()
        }
    }
}

// Win Screen View
struct WinScreenView: View {
    @Environment(GameModel.self) private var gameModel
    let onReplay: () -> Void
    let onBackToStart: () -> Void
    
    var body: some View {
        ZStack {
            Image("wallpaper2")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
            
            Color.black.opacity(0.25)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                Text("訓練成功！")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                
                Text("進球數：\(gameModel.score)")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.95))
                
                Text("用時：\(String(format: "%.1f", gameModel.elapsedTime)) 秒")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))
                
                Button {
                    onReplay()
                } label: {
                    Text("再玩一次")
                        .font(.title2.bold())
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.8), lineWidth: 2))
                        .foregroundStyle(.white)
                }
                
                Button(role: .cancel) {
                    onBackToStart()
                } label: {
                    Text("回到開始畫面")
                        .font(.headline)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(.white.opacity(0.15), in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            .padding()
        }
    }
}

// Game Screen View
struct GameScreenView: View {
    @Environment(GameModel.self) private var gameModel
    @Environment(\.dismiss) private var dismiss
    private let playPadding: CGFloat = 16
    private let ballUpdateFPS: Double = 1.0 / 120.0
    
    var body: some View {
        GeometryReader { geo in
            let playRect = CGRect(
                x: playPadding,
                y: playPadding,
                width: geo.size.width - playPadding * 2,
                height: geo.size.height - playPadding * 2
            )
            let keeperY = playRect.minY + gameModel.goalHeight + gameModel.keeperSize.height/2 + 8
            
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(LinearGradient(colors: [Color.green.opacity(0.5), Color.green.opacity(0.7)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.4), lineWidth: 2)
                    )
                
                VStack(spacing: 0) {
                    ZStack {
                        Rectangle()
                            .fill(Color.white.opacity(0.15))
                            .frame(height: gameModel.goalHeight)
                            .overlay(Rectangle().stroke(Color.white, lineWidth: 2))
                        Text("GOAL")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Spacer()
                }
                
                keeperView
                    .frame(width: gameModel.keeperSize.width, height: gameModel.keeperSize.height)
                    .position(x: clamp(gameModel.keeperX, playRect.minX + gameModel.keeperSize.width/2, playRect.maxX - gameModel.keeperSize.width/2), y: keeperY)
                
                ForEach(gameModel.obstacles) { obs in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.brown.opacity(0.9))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.6), lineWidth: 1))
                        .frame(width: obs.size.width, height: obs.size.height)
                        .position(x: obs.x, y: obs.y)
                        .shadow(radius: 2, x: 0, y: 1)
                }
                
                shooterView
                    .frame(width: gameModel.shooterSize.width, height: gameModel.shooterSize.height)
                    .position(gameModel.shooterPosition == .zero ? initialShooterPosition(in: playRect) : gameModel.shooterPosition)
                    .gesture(dragGesture(in: playRect, keeperY: keeperY))
                    .onAppear {
                        gameModel.shooterPosition = initialShooterPosition(in: playRect)
                        gameModel.keeperX = playRect.midX
                        gameModel.lastUpdateTime = .now
                        if gameModel.obstacles.isEmpty {
                            gameModel.obstacles = gameModel.makeObstacles(in: playRect, keeperY: keeperY)
                        }
                    }
                
                if let ballPos = gameModel.ballPosition {
                    Circle()
                        .fill(.orange)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .frame(width: gameModel.ballRadius * 2, height: gameModel.ballRadius * 2)
                        .position(ballPos)
                        .shadow(radius: 2, x: 0, y: 1)
                }
                
                VStack {
                    HStack {
                        Button {
                            gameModel.stopGameTimer()
                            dismiss()
                        } label: {
                            Image(systemName: "house.fill")
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(.black.opacity(0.3), in: Circle())
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Score: \(gameModel.score)/\(gameModel.winningScore)")
                                .font(.headline)
                            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                                Text("Time: \(String(format: "%.1f", gameModel.elapsedTime))s")
                                    .font(.caption)
                            }
                        }
                        .padding(8)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                        
                        Spacer()
                    }
                    .padding()
                    
                    Spacer()
                    
                    if gameModel.showGoalBanner {
                        banner(text: "Goal!", color: .green)
                            .transition(.scale.combined(with: .opacity))
                    } else if gameModel.showBlockedBanner {
                        banner(text: "Blocked!", color: .red)
                            .transition(.scale.combined(with: .opacity))
                    } else if gameModel.showStolenBanner {
                        banner(text: "球被搶走！", color: .orange)
                            .transition(.scale.combined(with: .opacity))
                    }
                    
                    Spacer().frame(height: 12)
                }
            }
            .padding(playPadding)
            .onReceive(Timer.publish(every: ballUpdateFPS, on: .main, in: .common).autoconnect()) { now in
                gameLoop(now: now, playRect: playRect, keeperY: keeperY)
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }
    
    private var shooterView: some View {
        Image("reo")
            .resizable()
            .scaledToFit()
            .shadow(radius: 3, x: 0, y: 2)
    }
    
    private var keeperView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(.black.opacity(0.8))
            Text("GK")
                .font(.caption.bold())
                .foregroundStyle(.white)
        }
        .shadow(radius: 3, x: 0, y: 2)
    }
    
    private func banner(text: String, color: Color) -> some View {
        Text(text)
            .font(.title.bold())
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(color.opacity(0.9), in: Capsule())
            .foregroundStyle(.white)
    }
    
    private func dragGesture(in playRect: CGRect, keeperY: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !gameModel.isShooting else { return }
                let clampedPoint = clamp(point: value.location, to: playRect.insetBy(dx: gameModel.shooterSize.width/2, dy: gameModel.shooterSize.height/2))
                
                let shooterRectAtNewPos = CGRect(
                    x: clampedPoint.x - gameModel.shooterSize.width/2,
                    y: clampedPoint.y - gameModel.shooterSize.height/2,
                    width: gameModel.shooterSize.width,
                    height: gameModel.shooterSize.height
                )
                
                var hitObstacle = false
                for obs in gameModel.obstacles {
                    let obsRect = CGRect(x: obs.x - obs.size.width/2,
                                         y: obs.y - obs.size.height/2,
                                         width: obs.size.width,
                                         height: obs.size.height)
                    if shooterRectAtNewPos.intersects(obsRect) {
                        hitObstacle = true
                        break
                    }
                }
                
                if hitObstacle {
                    gameModel.shooterPosition = initialShooterPosition(in: playRect)
                    gameModel.isShooting = false
                    gameModel.ballPosition = nil
                    gameModel.showStolen()
                } else {
                    gameModel.shooterPosition = clampedPoint
                }
            }
            .onEnded { _ in
                guard !gameModel.isShooting else { return }
                gameModel.isShooting = true
                gameModel.ballPosition = CGPoint(x: gameModel.shooterPosition.x, y: gameModel.shooterPosition.y - gameModel.shooterSize.height/2 - gameModel.ballRadius - 2)
                gameModel.ballVelocity = CGPoint(x: 0, y: -gameModel.shotSpeed)
                gameModel.shooterPosition = initialShooterPosition(in: playRect)
            }
    }
    
    private func gameLoop(now: Date, playRect: CGRect, keeperY: CGFloat) {
        let dt = max(0, now.timeIntervalSince(gameModel.lastUpdateTime))
        gameModel.lastUpdateTime = now
        
        let multiplier = gameModel.currentSpeedMultiplier()
        
        let minX = playRect.minX + gameModel.keeperSize.width/2
        let maxX = playRect.maxX - gameModel.keeperSize.width/2
        var newKeeperX = gameModel.keeperX + gameModel.keeperDirection * gameModel.keeperSpeed * multiplier * CGFloat(dt)
        if newKeeperX <= minX {
            newKeeperX = minX
            gameModel.keeperDirection = 1
        } else if newKeeperX >= maxX {
            newKeeperX = maxX
            gameModel.keeperDirection = -1
        }
        gameModel.keeperX = newKeeperX
        
        if !gameModel.obstacles.isEmpty {
            let leftLimit = playRect.minX
            let rightLimit = playRect.maxX
            for i in gameModel.obstacles.indices {
                var obs = gameModel.obstacles[i]
                obs.x += obs.speed * multiplier * CGFloat(dt)
                let halfWidth = obs.size.width / 2
                if obs.x - halfWidth <= leftLimit {
                    obs.x = leftLimit + halfWidth
                    obs.speed = abs(obs.speed)
                } else if obs.x + halfWidth >= rightLimit {
                    obs.x = rightLimit - halfWidth
                    obs.speed = -abs(obs.speed)
                }
                gameModel.obstacles[i] = obs
            }
        }
        
        guard gameModel.isShooting, var ballPos = gameModel.ballPosition else { return }
        ballPos.x += gameModel.ballVelocity.x * CGFloat(dt)
        ballPos.y += gameModel.ballVelocity.y * CGFloat(dt)
        
        let keeperRect = CGRect(
            x: gameModel.keeperX - gameModel.keeperSize.width/2,
            y: keeperY - gameModel.keeperSize.height/2,
            width: gameModel.keeperSize.width,
            height: gameModel.keeperSize.height
        )
        if circleIntersectsRect(center: ballPos, radius: gameModel.ballRadius, rect: keeperRect) {
            gameModel.isShooting = false
            gameModel.ballPosition = nil
            gameModel.showBlocked()
            return
        }
        
        for obs in gameModel.obstacles {
            let rect = CGRect(x: obs.x - obs.size.width/2, y: obs.y - obs.size.height/2, width: obs.size.width, height: obs.size.height)
            if circleIntersectsRect(center: ballPos, radius: gameModel.ballRadius, rect: rect) {
                gameModel.isShooting = false
                gameModel.ballPosition = nil
                gameModel.shooterPosition = initialShooterPosition(in: playRect)
                gameModel.showStolen()
                return
            }
        }
        
        if ballPos.y - gameModel.ballRadius <= playRect.minY {
            gameModel.score += 1
            gameModel.isShooting = false
            gameModel.ballPosition = nil
            gameModel.showGoal()
            if gameModel.score >= gameModel.winningScore {
                gameModel.stopGameTimer()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    dismiss()
                }
            }
            return
        }
        
        if ballPos.x - gameModel.ballRadius < playRect.minX || ballPos.x + gameModel.ballRadius > playRect.maxX {
            gameModel.isShooting = false
            gameModel.ballPosition = nil
            return
        }
        
        gameModel.ballPosition = ballPos
    }
    
    private func initialShooterPosition(in playRect: CGRect) -> CGPoint {
        CGPoint(x: playRect.midX, y: playRect.maxY - gameModel.shooterSize.height/2 - 8)
    }
    
    private func clamp(_ value: CGFloat, _ minVal: CGFloat, _ maxVal: CGFloat) -> CGFloat {
        min(max(value, minVal), maxVal)
    }
    
    private func clamp(point: CGPoint, to rect: CGRect) -> CGPoint {
        CGPoint(
            x: clamp(point.x, rect.minX, rect.maxX),
            y: clamp(point.y, rect.minY, rect.maxY)
        )
    }
    
    private func circleIntersectsRect(center: CGPoint, radius: CGFloat, rect: CGRect) -> Bool {
        let closestX = clamp(center.x, rect.minX, rect.maxX)
        let closestY = clamp(center.y, rect.minY, rect.maxY)
        let dx = center.x - closestX
        let dy = center.y - closestY
        return (dx*dx + dy*dy) <= (radius * radius)
    }
}

#Preview {
    ContentView()
}
