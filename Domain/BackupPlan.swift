import Foundation

/// Decides what a restore does, without touching the store, so it can be tested anywhere.
enum BackupPlan {
    static let supportedVersion = 1

    enum Strategy: Equatable {
        case replaceExisting
        case keepBoth
    }

    enum RestoreError: Error, Equatable {
        /// The file was written by a newer version of Lugglyph. Ask the user to update the app.
        case newerVersion(Int)
    }

    struct Import: Equatable {
        var sourceID: UUID
        var destinationID: UUID
    }

    struct ImportedChild: Equatable {
        var sourceID: UUID
        var id: UUID
        var tripID: UUID
    }

    struct Result: Equatable {
        var imports: [Import] = []
        var conflicts: [UUID] = []
        var delete: [UUID] = []

        func destinationID(for sourceID: UUID) -> UUID? {
            imports.first { $0.sourceID == sourceID }?.destinationID
        }

        func reparentChild(_ childID: UUID, from sourceTripID: UUID) -> ImportedChild? {
            guard let tripID = destinationID(for: sourceTripID) else { return nil }
            return ImportedChild(sourceID: childID, id: UUID(), tripID: tripID)
        }
    }

    static func plan(version: Int, existing: [UUID], incoming: [UUID], strategy: Strategy) throws -> Result {
        guard version <= supportedVersion else { throw RestoreError.newerVersion(version) }
        // A damaged file may list the same trip twice; only the first copy is used.
        var seen = Set<UUID>()
        let unique = incoming.filter { seen.insert($0).inserted }
        let onDevice = Set(existing)
        let conflicts = unique.filter { onDevice.contains($0) }
        let conflictSet = Set(conflicts)
        let imports = unique.map { sourceID in
            let destinationID = strategy == .keepBoth && conflictSet.contains(sourceID) ? UUID() : sourceID
            return Import(sourceID: sourceID, destinationID: destinationID)
        }
        return Result(imports: imports,
                      conflicts: conflicts,
                      delete: strategy == .replaceExisting ? conflicts : [])
    }
}
