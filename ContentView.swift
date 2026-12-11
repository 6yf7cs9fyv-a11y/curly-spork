import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import Observation

struct DemoTrack: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let artist: String
    let sourceLabel: String
    let url: URL
    let isSecurityScoped: Bool
}

@Observable
final class QuickPlayer {
    var tracks: [DemoTrack] = [
        DemoTrack(
            title: "SoundHelix Track 1",
            artist: "Open Stream Sample",
            sourceLabel: "直链 · MP3",
            url: URL(string: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3")!,
            isSecurityScoped: false
        ),
        DemoTrack(
            title: "SoundHelix Track 2",
            artist: "No Walls Audio",
            sourceLabel: "直链 · MP3",
            url: URL(string: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3")!,
            isSecurityScoped: false
        )
    ]
    
    var currentTrack: DemoTrack?
    var isPlaying = false
    var currentTime: Double = 0
    var duration: Double = 1
    
    private var player: AVPlayer?
    private var timer: Timer?
    private var activeSecurityURL: URL?
    
    func play(_ track: DemoTrack) {
        if let oldURL = activeSecurityURL {
            oldURL.stopAccessingSecurityScopedResource()
            activeSecurityURL = nil
        }
        
        if track.isSecurityScoped {
            if track.url.startAccessingSecurityScopedResource() {
                activeSecurityURL = track.url
            }
        }
        
        currentTrack = track
        timer?.invalidate()
        
        let item = AVPlayerItem(url: track.url)
        player = AVPlayer(playerItem: item)
        player?.play()
        isPlaying = true
        currentTime = 0
        
        startTimer()
    }
    
    func addLocalFiles(urls: [URL]) {
        for url in urls {
            let fileName = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension.uppercased()
            let formatText = ext.isEmpty ? "本地音频" : "本地 · \(ext)"
            
            let newTrack = DemoTrack(
                title: fileName,
                artist: "iPhone 本地文件",
                sourceLabel: formatText,
                url: url,
                isSecurityScoped: true
            )
            if !tracks.contains(where: { $0.url == url }) {
                tracks.insert(newTrack, at: 0)
            }
        }
    }
    
    func togglePlay() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }
    
    func seek(to seconds: Double) {
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        currentTime = seconds
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, let player = self.player else { return }
            if let cur = player.currentItem?.currentTime().seconds, cur.isFinite {
                self.currentTime = cur
            }
            if let total = player.currentItem?.duration.seconds, total.isFinite, total > 0 {
                self.duration = total
            }
        }
    }
}

struct ContentView: View {
    @State private var player = QuickPlayer()
    @State private var showFullPlayer = false
    @State private var isImportingFiles = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationStack {
            List(player.tracks) { track in
                Button {
                    player.play(track)
                } label: {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(.tint.opacity(0.15))
                            .frame(width: 44, height: 44)
                            .overlay {
                                Image(systemName: player.currentTrack?.id == track.id && player.isPlaying ? "waveform" : "music.note")
                                    .foregroundStyle(.tint)
                            }
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.title)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                Text(track.artist)
                                Text("·")
                                Text(track.sourceLabel)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(.quaternary, in: Capsule())
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                    }
                    .padding(.vertical, 2)
                }
            }
            .navigationTitle("自由之声")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isImportingFiles = true
                    } label: {
                        Label("导入本地音乐", systemImage: "folder.badge.plus")
                    }
                }
            }
            .fileImporter(
                isPresented: $isImportingFiles,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    player.addLocalFiles(urls: urls)
                    if let firstURL = urls.first,
                       let firstTrack = player.tracks.first(where: { $0.url == firstURL }) {
                        player.play(firstTrack)
                    }
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
            .alert("导入失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .safeAreaInset(edge: .bottom) {
                if let current = player.currentTrack {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(current.title)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                            Text(current.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        Button {
                            player.togglePlay()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title3)
                        }
                        
                        Button {
                            showFullPlayer = true
                        } label: {
                            Image(systemName: "chevron.up")
                                .font(.callout.bold())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                    .padding(.bottom, 6)
                }
            }
            .sheet(isPresented: $showFullPlayer) {
                FullScreenPlayerSheet(player: player)
            }
        }
    }
}

struct FullScreenPlayerSheet: View {
    @Bindable var player: QuickPlayer
    
    var body: some View {
        VStack(spacing: 24) {
            Capsule()
                .fill(.secondary.opacity(0.4))
                .frame(width: 36, height: 5)
                .padding(.top, 8)
            
            Spacer()
            
            RoundedRectangle(cornerRadius: 24)
                .fill(.tint.opacity(0.15))
                .frame(width: 220, height: 220)
                .overlay {
                    Image(systemName: "music.quarternote.3")
                        .font(.system(size: 64))
                        .foregroundStyle(.tint)
                }
            
            if let track = player.currentTrack {
                VStack(spacing: 6) {
                    Text(track.title)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(track.sourceLabel)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.quaternary, in: Capsule())
                }
            }
            
            VStack(spacing: 6) {
                Slider(
                    value: Binding(
                        get: { player.currentTime },
                        set: { player.seek(to: $0) }
                    ),
                    in: 0...max(player.duration, 1)
                )
                HStack {
                    Text(formatSeconds(player.currentTime))
                    Spacer()
                    Text(formatSeconds(player.duration))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            
            Button {
                player.togglePlay()
            } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 64))
            }
            
            Spacer()
        }
        .padding(.horizontal, 24)
    }
    
    private func formatSeconds(_ value: Double) -> String {
        guard value.isFinite else { return "0:00" }
        let total = max(0, Int(value))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
