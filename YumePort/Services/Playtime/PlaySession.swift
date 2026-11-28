import Foundation

struct PlaySession: Codable, Equatable, Sendable {
    let id: UUID
    let gameID: UUID
    let startedAt: Date
    let seconds: TimeInterval
}

struct ActivePlaySession {
    let id = UUID()
    let gameID: UUID
    let startedAt = Date()
    let startUptime = ProcessInfo.processInfo.systemUptime

    var elapsed: TimeInterval {
        max(0, ProcessInfo.processInfo.systemUptime - startUptime)
    }

    func record(seconds: TimeInterval) -> PlaySession {
        PlaySession(id: id, gameID: gameID, startedAt: startedAt, seconds: max(0, seconds))
    }
}
