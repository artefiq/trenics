import Foundation
import Testing
@testable import Trenics

@Suite struct ReviewTranslationStoreTests {
    let items = [TranslatableItem(id: "r1", text: "Hola"), TranslatableItem(id: "r2", text: "Bonjour")]

    @Test func startsIdleShowingOriginals() {
        let store = ReviewTranslationStore()
        #expect(!store.isTranslating)
        #expect(!store.isShowingTranslation)
        #expect(store.display("Hola", id: "r1") == "Hola")
    }

    @Test func translatingThenDone() {
        let store = ReviewTranslationStore()
        store.beginTranslating()
        #expect(store.isTranslating)
        store.finish(with: ["r1": "Hello"])
        #expect(!store.isTranslating)
        #expect(store.isShowingTranslation)
        #expect(store.display("Hola", id: "r1") == "Hello")
        #expect(store.hasTranslation(id: "r1"))
        // No translation for r2, so the original shows.
        #expect(store.display("Bonjour", id: "r2") == "Bonjour")
    }

    @Test func translatingThenFailed() {
        let store = ReviewTranslationStore()
        store.beginTranslating()
        store.fail("Language not supported")
        #expect(!store.isTranslating)
        #expect(!store.isShowingTranslation)
        #expect(store.errorMessage == "Language not supported")
        store.beginTranslating()
        #expect(store.errorMessage == nil)
    }

    @Test func toggleSwitchesBetweenOriginalAndTranslation() {
        let store = ReviewTranslationStore()
        store.finish(with: ["r1": "Hello"])
        store.showOriginal()
        #expect(store.display("Hola", id: "r1") == "Hola")
        #expect(!store.hasTranslation(id: "r1"))
        store.showTranslation()
        #expect(store.display("Hola", id: "r1") == "Hello")
    }

    @Test func coverage() {
        let store = ReviewTranslationStore()
        #expect(!store.isCovered(items))
        store.finish(with: ["r1": "Hello"])
        #expect(!store.isCovered(items))
        store.finish(with: ["r2": "Hello"])
        #expect(store.isCovered(items))
        #expect(!store.isCovered([]))
    }
}
