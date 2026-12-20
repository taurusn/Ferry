import Foundation
import Testing
@testable import FerryKit

@Suite("Leaving a Code conversation")
@MainActor struct CodeComposersTests {
    let first = CodeSessionRef(account: "work", sessionID: "same")
    let second = CodeSessionRef(account: "other", sessionID: "same")
    let codex = CodeSessionRef(account: CodeSessionRef.codexAccount, sessionID: "same")

    @Test func fileOnlyDraftIsScopedToTheCodexThread() {
        var book = CodeComposers<String>()
        let url = URL(fileURLWithPath: "/tmp/sample.md")
        let other = CodeSessionRef(account: CodeSessionRef.codexAccount, sessionID: "other")
        book.select(codex)
        book.current.documents = [url]
        #expect(book.current.hasDraft)
        book.select(nil)
        book.select(other)
        #expect(book.current.documents.isEmpty)
        book.select(codex)
        #expect(book.current.documents == [url])
        book.discard { $0.isCodex }
        #expect(book.current.documents.isEmpty)
    }

    @Test func backAndAnAlertKeepIndependentDrafts() {
        var book = CodeComposers<String>()
        book.select(first)
        book.current.draft = "one"
        book.current.photos = ["first photo"]
        book.select(nil)
        book.select(codex)
        #expect(book.current.canRestore)
        book.current.draft = "two"
        book.select(second)
        #expect(book.current.canRestore)
        book.select(first)
        #expect(book.current.photos == ["first photo"])
        #expect(book.current.draft == "one")
        book.select(codex)
        #expect(book.current.draft == "two")
        #expect(book.current.photos.isEmpty)
    }

    @Test func lateLoadAndSendHaveOneOwner() {
        var book = CodeComposers<String>()
        book.select(first)
        let picker = book.current
        picker.photosPreparing = 1
        book.select(codex)
        let sending = book.current
        sending.saying = true
        book.select(second)
        book.current.draft = "keep this"
        picker.photosPreparing -= 1
        picker.photos.append("late photo")
        sending.saying = false
        sending.sayFailure = "connection closed"
        #expect(book.current.draft == "keep this")
        #expect(book.current.photos.isEmpty && book.current.sayFailure == nil)
        book.select(first)
        #expect(book.current.photos == ["late photo"])
        book.select(codex)
        #expect(book.current.sayFailure == "connection closed")
    }

    @Test func revocationMacSwitchAndLateWritesCannotRestoreASecret() {
        var book = CodeComposers<String>()
        book.select(first)
        book.current.draft = "retained"
        book.select(codex)
        let old = book.current
        old.draft = "removed"
        book.discard { $0.isCodex }
        old.draft = "late"
        #expect(book.current.canRestore)
        #expect(book.editor(for: first)?.draft == "retained")
        book = CodeComposers()
        book.select(first)
        #expect(book.current.canRestore && book.editor(for: codex) == nil)
    }

    @Test func continuationAndConflictingDestination() {
        var book = CodeComposers<String>()
        let next = CodeSessionRef(account: first.account, sessionID: "next")
        book.select(first)
        book.current.draft = "a"
        book.continued(in: next)
        #expect(book.current.draft == "a")
        book.select(first)
        book.current.draft = "b"
        book.continued(in: next)
        #expect(book.current.draft == "a")
        #expect(book.editor(for: first)?.draft == "b")
    }

    @Test func clearedDraftDoesNotRemainInTheList() {
        var book = CodeComposers<String>()
        book.select(first)
        book.current.draft = "x"
        book.current.draft = ""
        book.select(nil)
        #expect(book.editor(for: first) == nil)
    }
}
