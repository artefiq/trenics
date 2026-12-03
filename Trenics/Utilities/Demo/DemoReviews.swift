import Foundation

/// The written reviews behind demo mode, per app, newest first.
nonisolated extension DemoStory {
    struct Review: Sendable {
        let daysAgo: Int
        let rating: Int
        let title: String
        let body: String
        let territory: String
        var response: String?
    }

    static let reviews: [String: [Review]] = [
        // Habit Garden: happy, and getting happier.
        "6400000001": [
            Review(daysAgo: 1, rating: 5, title: "Finally sticking with it", body: "Three weeks of morning walks thanks to the gentle reminders.", territory: "USA"),
            Review(daysAgo: 2, rating: 5, title: "Love the new widgets", body: "The lock screen widget in 2.4 is exactly what I wanted.", territory: "GBR"),
            Review(daysAgo: 3, rating: 4, title: "Great, one wish", body: "Would love to export my streaks to a spreadsheet.", territory: "USA", response: "Thanks! CSV export is on our list for the next release."),
            Review(daysAgo: 4, rating: 5, title: "Calm and simple", body: "No guilt trips, no clutter. Just my habits.", territory: "DEU"),
            Review(daysAgo: 5, rating: 5, title: "最高のアプリ", body: "シンプルで使いやすい。毎日続けられています。", territory: "JPN"),
            Review(daysAgo: 9, rating: 4, title: "Nice reminders", body: "Reminders are spot on, though I'd like more themes.", territory: "USA"),
            Review(daysAgo: 10, rating: 5, title: "Best habit tracker", body: "Tried five others. This is the one that stuck.", territory: "CAN"),
            Review(daysAgo: 11, rating: 3, title: "Good but basic", body: "Does the job. Missing a monthly overview.", territory: "GBR"),
            Review(daysAgo: 12, rating: 4, title: "Solid", body: "Clean design and the streak counter keeps me honest.", territory: "AUS"),
            Review(daysAgo: 20, rating: 5, title: "Changed my mornings", body: "I drink more water and read every day now.", territory: "USA"),
            Review(daysAgo: 27, rating: 4, title: "Very good", body: "Wish the iPad layout used the extra space.", territory: "DEU"),
            Review(daysAgo: 35, rating: 3, title: "Okay", body: "Fine for simple habits, not for complex routines.", territory: "IDN"),
            Review(daysAgo: 48, rating: 5, title: "Perfect", body: "Exactly as simple as it should be.", territory: "USA"),
            Review(daysAgo: 63, rating: 4, title: "Good app", body: "Nice, but sync between iPhone and iPad is slow.", territory: "GBR"),
            Review(daysAgo: 80, rating: 4, title: "Promising", body: "Great start, looking forward to more features.", territory: "USA")
        ],
        // Lumen Photo: 4.1 moved the tools around and people noticed.
        "6400000002": [
            Review(daysAgo: 1, rating: 2, title: "Where did the curves tool go?", body: "The 4.1 redesign hid the tools I use every day. Took me ages to find curves.", territory: "USA"),
            Review(daysAgo: 2, rating: 3, title: "New editor is confusing", body: "Looks nicer but everything takes an extra tap now.", territory: "GBR"),
            Review(daysAgo: 3, rating: 4, title: "Still great results", body: "Once you learn the new layout the filters are as good as ever.", territory: "JPN"),
            Review(daysAgo: 4, rating: 2, title: "Export got slower", body: "Exporting a full-resolution photo takes twice as long since the update.", territory: "FRA", response: "Sorry about that. We've found the slowdown and a fix is in review."),
            Review(daysAgo: 6, rating: 4, title: "Good editor", body: "Love the presets. The new layout is growing on me.", territory: "BRA"),
            Review(daysAgo: 9, rating: 5, title: "Best photo editor", body: "Pro-level tools without the subscription headache.", territory: "USA"),
            Review(daysAgo: 10, rating: 4, title: "Very capable", body: "Curves and HSL are excellent. Would like RAW batch edits.", territory: "JPN"),
            Review(daysAgo: 12, rating: 5, title: "Gorgeous film looks", body: "The film presets are the best I've used on a phone.", territory: "FRA"),
            Review(daysAgo: 13, rating: 4, title: "Great", body: "Fast and powerful. Wish it had a watermark option.", territory: "GBR"),
            Review(daysAgo: 25, rating: 5, title: "Amazing", body: "Replaced my desktop editor for most shots.", territory: "USA"),
            Review(daysAgo: 40, rating: 4, title: "Solid editor", body: "Excellent tools, a little pricey.", territory: "DEU"),
            Review(daysAgo: 58, rating: 5, title: "Love it", body: "Beautiful results every time.", territory: "BRA"),
            Review(daysAgo: 75, rating: 4, title: "Good", body: "Does everything I need.", territory: "USA")
        ],
        // Pocket Ledger: 3.2 broke sync, in several languages.
        "6400000003": [
            Review(daysAgo: 1, rating: 1, title: "Crashes every time it syncs", body: "Since 3.2 the app closes as soon as it starts syncing with iCloud.", territory: "USA", response: "We're sorry. 3.2.1 fixes the sync crash and is rolling out now."),
            Review(daysAgo: 1, rating: 1, title: "Se cierra al sincronizar", body: "Desde la actualización la app se cierra cada vez que sincroniza.", territory: "ESP"),
            Review(daysAgo: 2, rating: 2, title: "Absturz beim Synchronisieren", body: "Seit Version 3.2 stürzt die App beim Abgleich mit dem iPad ab.", territory: "DEU"),
            Review(daysAgo: 2, rating: 1, title: "Lost a week of expenses", body: "Sync crashed and my last week of entries is gone.", territory: "GBR"),
            Review(daysAgo: 3, rating: 1, title: "Aplikasi keluar sendiri", body: "Setelah update, aplikasi selalu keluar saat sinkronisasi.", territory: "IDN"),
            Review(daysAgo: 4, rating: 2, title: "同期でクラッシュ", body: "3.2にしてから同期のたびに落ちます。", territory: "JPN"),
            Review(daysAgo: 5, rating: 1, title: "Unusable since update", body: "Crashes on launch when sync is on. Had to turn sync off.", territory: "USA"),
            Review(daysAgo: 6, rating: 4, title: "Good budgeting, buggy sync", body: "Love the budgets but sync has been crashing this week.", territory: "DEU"),
            Review(daysAgo: 10, rating: 5, title: "Best budget app", body: "Clear categories and the monthly report is great.", territory: "DEU"),
            Review(daysAgo: 11, rating: 4, title: "Very useful", body: "Helped me save for a holiday. Wish it had shared budgets.", territory: "IDN"),
            Review(daysAgo: 12, rating: 5, title: "Simple and clear", body: "Exactly the right amount of detail.", territory: "ESP"),
            Review(daysAgo: 13, rating: 4, title: "Nice", body: "Good app, the widgets could show more.", territory: "USA"),
            Review(daysAgo: 30, rating: 5, title: "Love it", body: "Finally understand where my money goes.", territory: "DEU"),
            Review(daysAgo: 52, rating: 4, title: "Great", body: "Easy to log expenses quickly.", territory: "IDN"),
            Review(daysAgo: 70, rating: 5, title: "Perfect", body: "Clean and fast.", territory: "USA")
        ]
    ]
}
