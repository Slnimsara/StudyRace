import Foundation
import SwiftData

@Model
final class LocalSession {
    @Attribute(.unique) var id: UUID
    var userId: UUID
    var subjectId: UUID?
    var subjectName: String
    var subjectEmoji: String
    var startedAt: Date
    var endedAt: Date
    var durationSeconds: Int
    var modeRaw: String
    var isSynced: Bool

    init(
        id: UUID = UUID(),
        userId: UUID,
        subjectId: UUID? = nil,
        subjectName: String,
        subjectEmoji: String,
        startedAt: Date,
        endedAt: Date,
        durationSeconds: Int,
        modeRaw: String,
        isSynced: Bool = false
    ) {
        self.id = id
        self.userId = userId
        self.subjectId = subjectId
        self.subjectName = subjectName
        self.subjectEmoji = subjectEmoji
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.modeRaw = modeRaw
        self.isSynced = isSynced
    }

    func toStudySession() -> StudySession {
        StudySession(
            id: id,
            userId: userId,
            subjectId: subjectId,
            subjectName: subjectName,
            subjectEmoji: subjectEmoji,
            startedAt: startedAt,
            endedAt: endedAt,
            durationSeconds: durationSeconds,
            mode: TimerMode(rawValue: modeRaw) ?? .stopwatch
        )
    }

    static func from(_ session: StudySession, isSynced: Bool = false) -> LocalSession {
        LocalSession(
            id: session.id,
            userId: session.userId,
            subjectId: session.subjectId,
            subjectName: session.subjectName,
            subjectEmoji: session.subjectEmoji,
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            durationSeconds: session.durationSeconds,
            modeRaw: session.mode.rawValue,
            isSynced: isSynced
        )
    }
}
