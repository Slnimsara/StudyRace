import Foundation
import BackgroundTasks

enum BackgroundRefresh {
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Config.backgroundRefreshID, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: Config.backgroundRefreshID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            Log.debug("Background refresh scheduling skipped: \(error.localizedDescription)")
        }
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let lock = NSLock()
        var completed = false

        func finish(_ success: Bool) {
            lock.lock()
            if completed {
                lock.unlock()
                return
            }
            completed = true
            lock.unlock()
            task.setTaskCompleted(success: success)
        }

        task.expirationHandler = {
            finish(false)
        }
        Task { @MainActor in
            await AppState.shared.backgroundRefresh()
            finish(true)
        }
    }
}
