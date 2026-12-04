import XCTest
@testable import Snakedoku

final class ChapterTests: XCTestCase {
    func testLevelsMapToChapters() {
        XCTAssertEqual(Chapter(level: 1).number, 1)
        XCTAssertEqual(Chapter(level: 24).number, 1)
        XCTAssertEqual(Chapter(level: 25).number, 2)
        XCTAssertEqual(Chapter(level: 64).number, 3)
        XCTAssertEqual(Chapter.slot(of: 64), 15)
        XCTAssertTrue(Chapter.isLastPatch(24))
        XCTAssertFalse(Chapter.isLastPatch(25))
        XCTAssertEqual(Chapter(number: 3).levels, 49...72)
    }

    func testTitles() {
        XCTAssertEqual(Chapter(number: 1).title, "Nine's kitchen")
        XCTAssertEqual(Chapter(number: 10).title, "Coming home")
        XCTAssertEqual(Chapter(number: 11).title, "Winter quilt 1")
        XCTAssertEqual(Chapter(number: 15).title, "Winter quilt 2")
        XCTAssertEqual(Chapter(number: 1).palette.count, 6)
    }
}

final class PatchDesignTests: XCTestCase {
    private let store = PackStore(bundle: .main)

    func testStableHash() {
        XCTAssertEqual(PatchDesign.stableHash("L-1"), 2_725_752_107_901_890_649)
    }

    func testRunsFollowTheButtons() {
        for n in 1...200 {
            guard let puzzle = store.level(n) else { return XCTFail("level \(n)") }
            let design = PatchDesign(puzzle: puzzle, palette: Chapter(level: n).palette)
            XCTAssertEqual(design.runCount, puzzle.lastNumber - 1, puzzle.id)
            var previous = 0
            for cell in puzzle.solution {
                let run = design.run[cell]
                XCTAssertTrue(run == previous || run == previous + 1, puzzle.id)
                previous = run
            }
            for i in 1..<design.runCount {
                XCTAssertNotEqual(design.colorSlots[i], design.colorSlots[i - 1], puzzle.id)
                XCTAssertNotEqual(design.motifs[i], design.motifs[i - 1], puzzle.id)
            }
        }
    }

    func testSamePuzzleSamePatch() {
        guard let puzzle = store.level(64) else { return XCTFail("level 64") }
        let a = PatchDesign(puzzle: puzzle, palette: Chapter(level: 64).palette)
        let b = PatchDesign(puzzle: puzzle, palette: Chapter(level: 64).palette)
        XCTAssertEqual(a.colorSlots, b.colorSlots)
        XCTAssertEqual(a.motifs, b.motifs)
        XCTAssertEqual(a.run, b.run)
    }

    func testMelodyHasOneNotePerButtonAndResolves() {
        for n in 1...200 {
            guard let puzzle = store.level(n) else { return XCTFail("level \(n)") }
            let notes = PatchDesign.melody(for: puzzle)
            XCTAssertEqual(notes.count, puzzle.lastNumber, puzzle.id)
            XCTAssertEqual(notes.last, 72, puzzle.id)
            XCTAssertTrue(notes.allSatisfy { PatchDesign.scale.contains($0) }, puzzle.id)
        }
        guard let first = store.level(1) else { return XCTFail("level 1") }
        XCTAssertEqual(PatchDesign.melody(for: first), [69, 74, 72, 69, 67, 64, 67, 72])
    }
}

final class ProgressUpgradeTests: XCTestCase {
    func testOldFilesStillLoad() throws {
        let old = #"{"level":5,"levelsSolved":4,"hintsUsed":1,"daily":{"2026-12-01":{"seconds":80,"hints":0}}}"#
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(old.utf8))
        XCTAssertEqual(data.level, 5)
        XCTAssertEqual(data.levelsSolved, 4)
        XCTAssertEqual(data.daily["2026-12-01"]?.seconds, 80)
        XCTAssertEqual(data.needles, ProgressData.startingNeedles)
        XCTAssertFalse(data.seenPrologue)
        XCTAssertNil(data.run)
    }

    func testRoundTrip() throws {
        var data = ProgressData()
        data.level = 9
        data.needles = 1
        data.seenPrologue = true
        data.run = SavedRun(level: 9, path: [0, 1, 2], spools: 2)
        let decoded = try JSONDecoder().decode(ProgressData.self, from: JSONEncoder().encode(data))
        XCTAssertEqual(decoded, data)
    }

    func testNeedles() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        XCTAssertTrue(store.useNeedle())
        XCTAssertTrue(store.useNeedle())
        XCTAssertTrue(store.useNeedle())
        XCTAssertFalse(store.useNeedle())
        store.addNeedles(2)
        XCTAssertEqual(store.data.needles, 2)
    }

    func testFinishingAChapterFillsTheNeedleBox() {
        var seed = ProgressData()
        seed.level = 24
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertTrue(store.recordLevel(24, hints: 0))
        XCTAssertEqual(store.data.needles, ProgressData.startingNeedles + ProgressData.needlesPerChapter)
        XCTAssertFalse(store.recordLevel(24, hints: 0))
    }

    func testSavedRunClearsWhenTheLevelIsSolved() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.saveRun(level: 1, path: [0, 1], spools: 3)
        XCTAssertEqual(store.savedRun(for: 1)?.path, [0, 1])
        XCTAssertNil(store.savedRun(for: 2))
        store.recordLevel(1, hints: 0)
        XCTAssertNil(store.savedRun(for: 1))
    }
}
